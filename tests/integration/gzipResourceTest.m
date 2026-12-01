classdef gzipResourceTest < matlab.unittest.TestCase
    %gzipResourceTest - Check bounded gzip expansion and stream validation

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        fixture = [{"empty", "stored", "fixed", "dynamic", "binary", "overlap", "header", "concat", "empty_distance"}, ...
            cellstr("fuzz_" + compose("%03d", 0:49))]
        corrupt = {"bad_crc", "bad_size", "bad_header_crc", "truncated", ...
            "reserved_block", "bad_stored", "reserved_flags", "wrong_method", ...
            "bad_alphabet_count", "oversubscribed", "incomplete", "repeat_without_previous", ...
            "missing_end_code", "repeat_overflow", "reserved_length", "reserved_distance", "missing_history", ...
            "empty_code_alphabet", "empty_distance_match"}
        manyBlocks = struct(Fixed=struct(Name="many_empty_fixed",Count=256), ...
            Stored=struct(Name="many_empty_stored",Count=256), ...
            Concatenated=struct(Name="many_empty_concat",Count=512))
        kernelCase = cellstr(reshape(["random";"overlap"] + "_" + ...
            [31,32,33,32767,32768,32769,65278,65279,65535,65536,65537,131073],1,[]))
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = fullfile(currentProject().RootFolder, "tests", "testdata", "gzip");
            script = fullfile(currentProject().RootFolder, "tests", "tools", "generateGzipFixtures.py");
            command = "python " + rdata.test.quoteCommandArgument(script) + " " + ...
                rdata.test.quoteCommandArgument(testCase.FixtureRoot);
            [status, output] = system(command);
            testCase.assertEqual(status, 0, output)
        end
    end

    methods (Test, TestTags = {'Synthetic'})
        function testKernelBoundariesAgainstPython(testCase,kernelCase)
            file = fullfile(testCase.FixtureRoot,"kernel_"+kernelCase);
            bytes = rdata.internal.readFileBytes(file+".gz");
            expected = rdata.internal.readFileBytes(file+".bin");
            actual = rdata.internal.decompressBytes(bytes,"gzip",rdata.internal.defaultLimits());
            testCase.verifyEqual(actual,expected)
        end

        function testExactAndOneByteOverKernelLimit(testCase,kernelCase)
            file = fullfile(testCase.FixtureRoot,"kernel_"+kernelCase);
            bytes = rdata.internal.readFileBytes(file+".gz");
            expected = rdata.internal.readFileBytes(file+".bin");
            limits = rdata.internal.defaultLimits();
            limits.MaxDecompressedBytes = numel(expected);
            actual = rdata.internal.decompressBytes(bytes,"gzip",limits);
            testCase.verifyEqual(actual,expected)
            limits.MaxDecompressedBytes = numel(expected)-1;
            state = rdata.internal.ParseState();
            testCase.verifyError(@() rdata.internal.decompressBytes(bytes,"gzip",limits,state), ...
                "rdata:DecompressedDataTooLarge")
            testCase.verifyLessThanOrEqual(state.DecompressedBytes,limits.MaxDecompressedBytes)
        end
        function testBlockBudgetStopsTinyOutputWork(testCase,manyBlocks)
            bytes = rdata.internal.readFileBytes(fullfile(testCase.FixtureRoot,manyBlocks.Name+".gz"));
            limits = rdata.internal.defaultLimits();
            limits.MaxGzipBlocks = 3;
            testCase.verifyError(@() rdata.internal.decompressBytes(bytes,"gzip",limits),"rdata:GzipWorkLimitExceeded")
        end

        function testExactBlockBudgetPermitsValidStream(testCase,manyBlocks)
            bytes = rdata.internal.readFileBytes(fullfile(testCase.FixtureRoot,manyBlocks.Name+".gz"));
            limits = rdata.internal.defaultLimits();
            limits.MaxGzipBlocks = manyBlocks.Count;
            actual = rdata.internal.decompressBytes(bytes,"gzip",limits);
            testCase.verifyEmpty(actual)
        end

        function testBlockBudgetSpansMembers(testCase)
            bytes = rdata.internal.readFileBytes(fullfile(testCase.FixtureRoot,"many_empty_concat.gz"));
            limits = rdata.internal.defaultLimits();
            limits.MaxGzipBlocks = 300;
            testCase.verifyError(@() rdata.internal.decompressBytes(bytes,"gzip",limits),"rdata:GzipWorkLimitExceeded")
        end

        function testReferenceStreams(testCase, fixture)
            bytes = rdata.internal.readFileBytes(fullfile(testCase.FixtureRoot, fixture + ".gz"));
            expected = rdata.internal.readFileBytes(fullfile(testCase.FixtureRoot, fixture + ".bin"));
            actual = rdata.internal.decompressBytes(bytes, "gzip", rdata.internal.defaultLimits());

            testCase.verifyEqual(actual, expected)
        end

        function testCorruptStreams(testCase, corrupt)
            bytes = rdata.internal.readFileBytes(fullfile(testCase.FixtureRoot, corrupt + ".gz"));

            testCase.verifyError(@() rdata.internal.decompressBytes(bytes, "gzip", ...
                rdata.internal.defaultLimits()), "rdata:InvalidHeader")
        end

        function testExpansionStopsBeforeLimit(testCase)
            bytes = rdata.internal.readFileBytes(fullfile(testCase.FixtureRoot, "overlap.gz"));
            limits = rdata.internal.defaultLimits();
            limits.MaxDecompressedBytes = 100;
            state = rdata.internal.ParseState;

            testCase.verifyError(@() rdata.internal.decompressBytes(bytes, "gzip", limits, state), ...
                "rdata:DecompressedDataTooLarge")
            testCase.verifyLessThanOrEqual(state.DecompressedBytes, limits.MaxDecompressedBytes)
        end

        function testConcatenatedTotalLimit(testCase)
            bytes = rdata.internal.readFileBytes(fullfile(testCase.FixtureRoot, "concat.gz"));
            limits = rdata.internal.defaultLimits();
            limits.MaxDecompressedBytes = 15;
            state = rdata.internal.ParseState;

            testCase.verifyError(@() rdata.internal.decompressBytes(bytes, "gzip", limits, state), ...
                "rdata:DecompressedDataTooLarge")
            testCase.verifyLessThanOrEqual(state.DecompressedBytes, limits.MaxDecompressedBytes)
        end

        function testEmptyCompressedInput(testCase)
            testCase.verifyError(@() rdata.internal.decompressBytes(uint8.empty(1, 0), "gzip", ...
                rdata.internal.defaultLimits()), "rdata:InvalidHeader")
        end

        function testMemberWorkBudget(testCase)
            bytes = rdata.internal.readFileBytes(fullfile(testCase.FixtureRoot, "concat.gz"));
            limits = rdata.internal.defaultLimits();
            limits.MaxGzipMembers = 1;

            testCase.verifyError(@() rdata.internal.decompressBytes(bytes, "gzip", limits), ...
                "rdata:AllocationLimitExceeded")
        end

        function testHeaderTextBudget(testCase)
            bytes = rdata.internal.readFileBytes(fullfile(testCase.FixtureRoot, "header.gz"));
            limits = rdata.internal.defaultLimits();
            limits.MaxStringBytes = 4;

            testCase.verifyError(@() rdata.internal.decompressBytes(bytes, "gzip", limits), ...
                "rdata:StringTooLarge")
        end
    end
end
