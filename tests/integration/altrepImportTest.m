classdef altrepImportTest < matlab.unittest.TestCase
    %altrepImportTest - Import selected verified base R ALTREP vectors

    % Copyright 2026 The MathWorks, Inc.

    properties
        Folder (1,1) string
    end

    properties (TestParameter)
        format = {"xdr", "native", "gzip"}
        vector = struct( ...
            integers=struct(ID="intseq", Expected=int32((1:5).'), Missing=false(5,1)), ...
            reals=struct(ID="realseq", Expected=(2147483648:2147483652).', Missing=false(5,1)), ...
            wrappedIntegers=struct(ID="wrap_integer", Expected=int32([1;2;3;intmin("int32")]), Missing=[false(3,1);true]), ...
            wrappedReals=struct(ID="wrap_real", Expected=[1;3;NaN;NaN], Missing=[false;false;true;false]))
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            folder=testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.Folder=folder.Folder;
            rscript=rdata.test.findRscript();
            testCase.assertNotEmpty(rscript)
            versionCommand=rdata.test.quoteCommandArgument(rscript)+" --version";
            [versionStatus,versionOutput]=system(versionCommand);
            testCase.assertEqual(versionStatus,0, ...
                "Unable to query Rscript version: " + string(versionOutput))
            isR46=~isempty(regexp(versionOutput,"Rscript \(R\) version 4\.6\.\d+","once"));
            testCase.assumeTrue(isR46, ...
                "ALTREP import tests require R 4.6.x; selected Rscript reports: " + ...
                strtrim(string(versionOutput)))
            script=fullfile(currentProject().RootFolder,"tests","tools","generateAltrepFixtures.R");
            command=rdata.test.quoteCommandArgument(rscript)+" "+ ...
                rdata.test.quoteCommandArgument(script)+" "+rdata.test.quoteCommandArgument(testCase.Folder);
            [status,output]=system(command);
            testCase.assertEqual(status,0,"R fixture generation failed with: " + string(output))
        end
    end

    methods (Test, TestTags = {'Altrep'})
        function testEmittedVectors(testCase, vector, format)
            [value,metadata]=readrds(fullfile(testCase.Folder,vector.ID+"_"+format+".rds"),IntegerType="int32");

            testCase.verifyClass(value,class(vector.Expected))
            testCase.verifyEqual(value,vector.Expected)
            testCase.verifyEqual(metadata.Missing,vector.Missing)
        end

        function testDescendingRealSequence(testCase)
            value=readrds(fullfile(testCase.Folder,"descending_xdr.rds"));

            testCase.verifyEqual(value,(2147483652:-1:2147483648).')
        end

        function testVersionTwoMaterializedControl(testCase)
            value=readrds(fullfile(testCase.Folder,"realseq_v2.rds"));

            testCase.verifyEqual(value,(2147483648:2147483652).')
        end

        function testForeignPackageIsUnsupported(testCase)
            file=sequenceFile(testCase,"compact_intseq","other",13,[3 1 1]);
            value=readrds(file,PreserveUnsupported="opaque");

            testCase.verifyTrue(value.Unsupported)
            testCase.verifyError(@()readrds(file),"rdata:UnsupportedAltrep")
        end

        function testKnownClassStorageMismatch(testCase)
            file=sequenceFile(testCase,"compact_intseq","base",14,[3 1 1]);

            testCase.verifyError(@()readrds(file),"rdata:InvalidAltrepInfo")
        end

        function testFractionalCountRejected(testCase)
            file=sequenceFile(testCase,"compact_realseq","base",14,[3.5 1 1]);

            testCase.verifyError(@()readrds(file),"rdata:InvalidAltrepState")
        end

        function testIntegerRangeDoesNotBecomeReal(testCase)
            file=sequenceFile(testCase,"compact_intseq","base",13,[3 2147483647 1]);

            testCase.verifyError(@()readrds(file),"rdata:InvalidAltrepState")
        end

        function testDeferredStringsRemainUnsupported(testCase)
            file=fullfile(testCase.Folder,"deferred_xdr.rds");

            testCase.verifyError(@()readrds(file),"rdata:UnsupportedAltrep")
        end

        function testWrapperPayloadMismatch(testCase)
            identity=identityBytes("wrap_real","base",14);
            state=[word(2),word(13),word(3),word(1),word(2),word(3), ...
                word(13),word(2),word(0),word(0)];
            file=recordFile(testCase,[word(238),identity,state,word(254)]);

            testCase.verifyError(@()readrds(file),"rdata:InvalidAltrepState")
        end
    end
end

function file=sequenceFile(testCase,name,package,type,values)
bytes=xdrBytes(double(values));
payload=[word(238),identityBytes(name,package,type),word(14),word(numel(values)),bytes,word(254)];
file=recordFile(testCase,payload);
end

function bytes=identityBytes(name,package,type)
bytes=[word(2),symbol(name),word(2),symbol(package),word(2),word(13),word(1),word(type),word(254)];
end

function file=recordFile(testCase,payload)
file=string(tempname(testCase.Folder))+".rds";
fid=fopen(file,"wb");
assert(fid>=0)
cleanup=onCleanup(@()fclose(fid));
fwrite(fid,[uint8('X'),uint8(10),word(3),word(263681),word(197888),word(0),payload],"uint8");
end

function bytes=symbol(name)
bytes=[word(1),word(9),word(strlength(name)),uint8(char(name))];
end

function bytes=word(value)
bytes=xdrBytes(uint32(value));
end

function bytes=xdrBytes(value)
[~,~,endian]=computer;
if endian=='L'
    value=swapbytes(value);
end
bytes=reshape(typecast(value,"uint8"),1,[]);
end
