classdef sharedBufferTest < matlab.unittest.TestCase
    %sharedBufferTest - Compare shared and sliced streams with exact metadata

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
        PackageRoot (1,1) string
    end

    properties (TestParameter)
        source = {"integer_vector.rds", "real_vector.rds", "complex_vector.rds", "character_vector.rds", ...
            "bytes_vector.rds", "integer_vector_gzip.rds", "parser_records_native_v3.rds", ...
            "metadata_tree.rds", "numeric_matrix.rds", "parser_records_xdr_v2.rds", ...
            "parser_records_native_v2.rds", "parser_records_gzip_v3.rds"}
        sharedBuffer = {false,true}
        packageSource = {"rds/integer64_nan_bits_xdr_v3.rds", ...
            "sparse/rds/sparse_special_native_v3.rds", "indexed/rds/xts_dst_gzip_v3.rds"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateSyntheticFixtures(currentProject().RootFolder);
            testCase.PackageRoot = rdata.test.generatePackageFixtures(currentProject().RootFolder);
            rdata.test.generateSparseFixtures(currentProject().RootFolder);
            rdata.test.generateIndexedFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Synthetic'})
        function testParsedObjectsAndHeadersAreIdentical(testCase, source)
            file = fullfile(testCase.FixtureRoot, "rds", source);
            options = struct(Limits=rdata.internal.defaultLimits());
            sliced = rdata.internal.parseRFileEnvelope(file, options.Limits);
            legacy = rdata.internal.parseSerializationStream(sliced.PayloadBytes, sliced.FileInfo, options);
            shared = rdata.internal.parseRFile(file, options);

            testCase.verifyEqual(shared.Object, legacy.Object)
            testCase.verifyEqual(shared.FileInfo, legacy.FileInfo)
        end

        function testPackageObjectsRemainExact(testCase,packageSource)
            file = fullfile(testCase.PackageRoot,packageSource);
            options = struct(Limits=rdata.internal.defaultLimits());
            envelope = rdata.internal.parseRFileEnvelope(file, options.Limits);
            legacy = rdata.internal.parseSerializationStream(envelope.PayloadBytes, envelope.FileInfo, options);
            shared = rdata.internal.parseRFile(file, options);

            testCase.verifyEqual(shared.Object, legacy.Object)
        end

        function testSharedEnvelopeDoesNotRetainFullSlices(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "real_vector.rds");
            envelope = rdata.internal.parseRFileEnvelope(file, rdata.internal.defaultLimits(), ...
                rdata.internal.ParseState, true);

            testCase.verifyEmpty(envelope.StreamBytes)
            testCase.verifyEmpty(envelope.PayloadBytes)
            testCase.verifyGreaterThan(numel(envelope.BufferBytes), 0)
            testCase.verifyEqual(envelope.PayloadStart, envelope.FileInfo.PayloadOffset + 1)
        end

        function testWorkspacePayloadParity(testCase)
            file = fullfile(testCase.FixtureRoot,"rdata","metadata_workspace.rda");
            options = struct(Limits=rdata.internal.defaultLimits());
            sliced = rdata.internal.parseRFileEnvelope(file,options.Limits);
            shared = rdata.internal.parseRFileEnvelope(file,options.Limits,rdata.internal.ParseState,true);
            legacy = rdata.internal.parseSerializationStream(sliced.PayloadBytes,sliced.FileInfo,options);
            current = rdata.internal.parseSerializationStream(shared.BufferBytes,shared.FileInfo,options,shared.PayloadStart);
            testCase.verifyEqual(current.Object,legacy.Object)
            testCase.verifyEqual(current.FileInfo,legacy.FileInfo)
        end

        function testTruncationAndSmallLimits(testCase,sharedBuffer)
            file = fullfile(testCase.FixtureRoot,"rds","character_vector.rds");
            limits = rdata.internal.defaultLimits();
            envelope = rdata.internal.parseRFileEnvelope(file,limits,rdata.internal.ParseState,sharedBuffer);
            bytes = envelope.PayloadBytes;
            start = 1;
            buffers = {bytes,envelope.BufferBytes};
            starts = [start,envelope.PayloadStart];
            bytes = buffers{1+sharedBuffer};
            start = starts(1+sharedBuffer);
            testCase.verifyError(@() rdata.internal.parseSerializationStream( ...
                bytes(1:end-1),envelope.FileInfo,struct(Limits=limits),start),"rdata:UnexpectedEndOfFile")
            limits.MaxObjectCount = 1;
            testCase.verifyError(@() rdata.internal.parseSerializationStream( ...
                bytes,envelope.FileInfo,struct(Limits=limits),start),"rdata:ObjectLimitExceeded")
        end
    end
end
