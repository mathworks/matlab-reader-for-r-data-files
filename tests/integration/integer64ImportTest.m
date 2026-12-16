classdef integer64ImportTest < matlab.unittest.TestCase
    %integer64ImportTest - Import exact bit64 values from R-generated files

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        wireFormat = {"xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"}
        integerType = {"double", "int32"}
        workspaceFormat = {"xdr_v3", "native_v3", "gzip_v3"}
        badCase = {"bad_storage", "bad_class"}
        preserve = {"error", "opaque", "raw"}
    end

    methods (TestClassSetup)
        function generateFixtures(testCase)
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.FixtureRoot = folder.Folder;
            rscript = rdata.test.findRscript();
            testCase.assertNotEmpty(rscript, "Rscript is needed for development fixtures.")
            script = fullfile(currentProject().RootFolder, "tests", "tools", "generateInteger64Fixtures.R");
            command = rdata.test.quoteCommandArgument(rscript) + " " + ...
                rdata.test.quoteCommandArgument(script) + " " + ...
                rdata.test.quoteCommandArgument(testCase.FixtureRoot);
            [status, output] = system(command);
            testCase.assertEqual(status, 0, output)
        end
    end

    methods (Test, TestTags = {'Integer64'})
        function testExactValuesAndMissing(testCase, wireFormat)
            [value, metadata] = readrds(fixture(testCase, "vector", wireFormat));

            testCase.verifyClass(value, "int64")
            testCase.verifyEqual(value, expectedValues())
            testCase.verifyEqual(metadata.Missing, [false(9,1); true])
            testCase.verifyEqual(metadata.Names, "id" + (1:10).')
            testCase.verifyEqual(metadata.RClass, "integer64")
        end

        function testMatrixDimensions(testCase)
            [value, metadata] = readrds(fixture(testCase, "matrix", "xdr_v3"));

            testCase.verifyClass(value, "int64")
            testCase.verifyEqual(value, reshape(expectedValues(), 2, 5))
            testCase.verifyEqual(metadata.Dimensions, [2 5])
        end

        function testTableColumn(testCase, integerType)
            value = rdata2table(fixture(testCase, "frame", "xdr_v3"), IntegerType=integerType);

            testCase.verifyClass(value.ids, "int64")
            testCase.verifyEqual(value.ids, expectedValues())
            testCase.verifyClass(value.count, integerType)
            metadata = value.Properties.CustomProperties.RDataVariableMetadata;
            testCase.verifyEqual(metadata.MissingMask{metadata.VariableName == "ids"}, [false(9,1); true])
        end

        function testWorkspace(testCase, workspaceFormat)
            file = fullfile(testCase.FixtureRoot, "workspace_" + workspaceFormat + ".rda");
            value = readrdata(file);

            testCase.verifyEqual(value{"ids"}, expectedValues())
            testCase.verifyEqual(value{"mat"}, reshape(expectedValues(), 2, 5))
            testCase.verifyEqual(value{"frame"}.ids, expectedValues())
        end

        function testEmptyVector(testCase)
            value = readrds(fixture(testCase, "empty", "xdr_v3"));

            testCase.verifyClass(value, "int64")
            testCase.verifyEmpty(value)
        end

        function testAsIsWrapper(testCase)
            value = readrds(fixture(testCase, "asis", "xdr_v3"));

            testCase.verifyEqual(value, expectedValues())
        end

        function testMalformedStorageOrClass(testCase, badCase, preserve)
            file = fixture(testCase, badCase, "xdr_v3");

            testCase.verifyError(@() readrds(file, PreserveUnsupported=preserve), "rdata:InvalidClassPayload")
        end
    end
end

function file = fixture(testCase, name, format)
file = fullfile(testCase.FixtureRoot, name + "_" + format + ".rds");
end

function value = expectedValues()
two53 = bitshift(int64(1), 53);
value = [-intmax("int64"); -two53-1; int64(-1); int64(0); int64(1); ...
    two53-1; two53; two53+1; intmax("int64"); intmin("int64")];
end
