classdef convertAltrepTest < matlab.unittest.TestCase
    %convertAltrepTest - Check actual compact/wrapper storage and diagnostics

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        vector = {"altrep_int_asc", "altrep_int_desc", "altrep_real", "altrep_real_desc", ...
            "altrep_wrap_integer", "altrep_wrap_real"}
        wireFormat = {"xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"}
        invalid = struct(wrongBase=struct(Name="compact_intseq", Code=14, State=[3 1 1], Error="rdata:InvalidAltrepInfo"), ...
            negativeCount=struct(Name="compact_intseq", Code=13, State=[-1 1 1], Error="rdata:InvalidAltrepState"), ...
            fractionalCount=struct(Name="compact_intseq", Code=13, State=[2.5 1 1], Error="rdata:InvalidAltrepState"), ...
            nonfinite=struct(Name="compact_realseq", Code=14, State=[3 Inf 1], Error="rdata:InvalidAltrepState"), ...
            step=struct(Name="compact_realseq", Code=14, State=[3 1 2], Error="rdata:InvalidAltrepState"), ...
            naInteger=struct(Name="compact_intseq", Code=13, State=[3 -2147483648 1], Error="rdata:InvalidAltrepState"), ...
            endpoint=struct(Name="compact_intseq", Code=13, State=[3 2147483647 1], Error="rdata:InvalidAltrepState"), ...
            stateSize=struct(Name="compact_intseq", Code=13, State=[3 1 1 4], Error="rdata:InvalidAltrepState"))
        unsupportedMode = {"error", "opaque", "raw"}
        outerClass = {"Date", "POSIXct", "integer64", "data.frame", "ts"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateAltrepFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Synthetic', 'Altrep'})
        function testValuesAndMissingnessMatchR(testCase, vector, wireFormat)
            [value, metadata] = readrds(fixture(testCase, vector, wireFormat), MetadataDetail="full");
            oracle = readtable(fullfile(testCase.FixtureRoot, "oracle", vector + ".tsv"), ...
                FileType="text", Delimiter="\t", ReadVariableNames=true);

            testCase.verifyEqual(value, oracle.Value, AbsTol=0)
            testCase.verifyEqual(metadata.MissingMask, logical(oracle.Missing))
            testCase.verifyEqual(ordinaryNaNs(metadata, value), logical(oracle.NaNMask))
        end

        function testRealSequenceKeepsRealType(testCase)
            [value, metadata] = readrds(fixture(testCase, "altrep_real"), IntegerType="int32");

            testCase.verifyClass(value, "double")
            testCase.verifyEqual(value, (2147483648:2147483652).', AbsTol=0)
            testCase.verifyEqual(metadata.RType, "REALSXP")
            testCase.verifyEqual(metadata.Altrep.ClassName, "compact_realseq")
            testCase.verifyEqual(metadata.Altrep.Package, "base")
            testCase.verifyEqual(metadata.Altrep.BaseType, "REALSXP")
            testCase.verifyEqual(metadata.Altrep.SourceWireType, "ALTREP_SXP")
        end

        function testIntegerSequenceKeepsIntegerType(testCase)
            [value, metadata] = readrds(fixture(testCase, "altrep_int_desc"), IntegerType="int32");

            testCase.verifyEqual(value, int32((10:-1:1).'))
            testCase.verifyEqual(metadata.RType, "INTSXP")
            testCase.verifyEqual(metadata.Altrep.ClassName, "compact_intseq")
        end

        function testWrappersAreActualEmittedAltrep(testCase)
            [~, integer] = readrds(fixture(testCase, "altrep_wrap_integer"));
            [~, real] = readrds(fixture(testCase, "altrep_wrap_real"));

            testCase.verifyEqual(integer.Altrep.ClassName, "wrap_integer")
            testCase.verifyEqual(real.Altrep.ClassName, "wrap_real")
            testCase.verifyEqual(integer.Altrep.StateType, "LISTSXP")
        end

        function testDeferredStringsStayExplicit(testCase)
            file = fixture(testCase, "altrep_deferred");
            value = readrds(file, PreserveUnsupported="opaque");

            testCase.verifyTrue(value.Unsupported)
            testCase.verifyEqual(value.Metadata.Altrep.ClassName, "deferred_string")
            testCase.verifyEqual(value.Metadata.Altrep.BaseType, "STRSXP")
            testCase.verifyError(@() readrds(file), "rdata:UnsupportedAltrep")
        end

        function testVersionTwoMaterializedWorkaround(testCase)
            value = readrds(fixture(testCase, "altrep_deferred", "xdr_v2"));

            testCase.verifyEqual(value, ["-10"; "0"; missing; "1000000"])
        end

        function testMalformedIdentityAndStateFailEveryMode(testCase, invalid, unsupportedMode)
            file = rawSequence(testCase, invalid.Name, "base", invalid.Code, invalid.State);

            testCase.verifyError(@() readrds(file, PreserveUnsupported=unsupportedMode), invalid.Error)
        end

        function testForeignPackageCannotMatchBaseClassName(testCase)
            file = rawSequence(testCase, "compact_intseq", "foreign", 13, [3 1 1]);
            value = readrds(file, PreserveUnsupported="opaque");

            testCase.verifyTrue(value.Unsupported)
            testCase.verifyEqual(value.Metadata.Altrep.Package, "foreign")
            testCase.verifyError(@() readrds(file), "rdata:UnsupportedAltrep")
        end

        function testRealStateNeverGuessesIntegerStorage(testCase)
            file = rawSequence(testCase, "compact_realseq", "base", 14, [3 1 1]);
            value = readrds(file, IntegerType="int32");

            testCase.verifyClass(value, "double")
            testCase.verifyEqual(value, [1; 2; 3], AbsTol=0)
        end

        function testEmptyPermittedCompactState(testCase)
            file = rawSequence(testCase, "compact_intseq", "base", 13, [0 1 1]);
            value = readrds(file, IntegerType="int32");

            testCase.verifyClass(value, "int32")
            testCase.verifySize(value, [0 1])
        end

        function testCompactExpansionBudget(testCase)
            file = rawSequence(testCase, "compact_realseq", "base", 14, [11 1 1]);

            testCase.verifyError(@() limitedSequence(file), "rdata:VectorTooLarge")
        end

        function testForeignAltrepClassStaysUnsupported(testCase,outerClass)
            file = rawSequence(testCase,"foreign_values","foreign",14,[3 1 1],outerClass);
            value = readrds(file,PreserveUnsupported="opaque");
            raw = readrds(file,PreserveUnsupported="raw");
            info = rdatainfo(file);
            testCase.verifyTrue(value.Unsupported)
            testCase.verifyEqual(value.Metadata.Altrep.Package,"foreign")
            testCase.verifyEqual(value.RClass,outerClass)
            testCase.verifyEqual(raw.Type,"ALTREP_SXP")
            testCase.verifyEqual(info.Objects.ConversionStatus,"unsupported")
            testCase.verifyFalse(info.Objects.Supported)
            testCase.verifyError(@() readrds(file),"rdata:UnsupportedAltrep")
        end

        function testWrappedForeignWithOuterClass(testCase)
            file = rawSequence(testCase,"foreign_values","foreign",14,[3 1 1],"Date",true);
            value = readrds(file,PreserveUnsupported="opaque");
            raw = readrds(file,PreserveUnsupported="raw");
            testCase.verifyTrue(value.Unsupported)
            testCase.verifyEqual(value.Metadata.Altrep.ClassName,"wrap_real")
            testCase.verifyEqual(raw.Value.Value.Car.Altrep.Package,"foreign")
            testCase.verifyEqual(value.RClass,"Date")
            testCase.verifyError(@() readrds(file),"rdata:UnsupportedAltrep")
        end

        function testMalformedKnownWithOuterClass(testCase,unsupportedMode)
            file = rawSequence(testCase,"compact_realseq","base",14,[-1 1 1],"Date");
            testCase.verifyError(@() readrds(file,PreserveUnsupported=unsupportedMode),"rdata:InvalidAltrepState")
        end
    end
end

function file = fixture(testCase, id, wireFormat)
if nargin < 3
    wireFormat = "xdr_v3";
end
file = fullfile(testCase.FixtureRoot, "rds", id + "_" + wireFormat + ".rds");
end

function mask = ordinaryNaNs(metadata, value)
mask = metadata.NaNMask;
if isempty(mask)
    mask = false(size(value));
end
end

function file = rawSequence(testCase, name, package, type, values, classes, wrapped)
if nargin < 6, classes = strings(0,1); end
if nargin < 7, wrapped = false; end
identity = [word(2), symbol(name), word(2), symbol(package), word(2), word(13), word(1), word(type), word(254)];
attributes = word(254);
if ~isempty(classes)
    attributes = [word(1026),symbol("class"),word(16),word(numel(classes))];
    for k = 1:numel(classes)
        attributes = [attributes,word(9),word(strlength(classes(k))),uint8(char(classes(k)))]; %#ok<AGROW>
    end
    attributes = [attributes,word(254)];
end
payload = [word(238), identity, word(14), word(numel(values)), doubleBytes(values), attributes];
if wrapped
    identity = [word(2),symbol("wrap_real"),word(2),symbol("base"),word(2),word(13),word(1),word(14),word(254)];
    payload = [word(238),identity,word(2),payload,word(13),word(2),word(0),word(0),attributes];
end
file = string(tempname) + ".rds";
testCase.addTeardown(@() delete(file));
fileId = fopen(file, "wb");
cleanup = onCleanup(@() fclose(fileId));
fwrite(fileId, [uint8('X'), uint8(10), word(3), word(263681), word(197888), word(0), payload], "uint8");
end

function bytes = symbol(name)
bytes = [word(1), word(9), word(strlength(name)), uint8(char(name))];
end

function bytes = word(value)
value = uint32(value);
bytes = uint8([bitshift(value, -24), bitand(bitshift(value, -16), 255), ...
    bitand(bitshift(value, -8), 255), bitand(value, 255)]);
end

function bytes = doubleBytes(value)
[~, ~, endian] = computer;
if endian == 'L'
    value = swapbytes(double(value));
end
bytes = reshape(typecast(value, "uint8"), 1, []);
end

function limitedSequence(file)
limits = rdata.internal.defaultLimits();
limits.MaxVectorElements = 10;
rdata.internal.parseRFile(file, struct(Limits=limits));
end
