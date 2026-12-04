classdef posixltImportTest < matlab.unittest.TestCase
    %posixltImportTest - Import balanced R civil times using stored offsets

    % Copyright 2026 The MathWorks, Inc.

    properties
        Folder (1,1) string
    end

    properties (TestParameter)
        source = struct(legacy=struct(ID="legacy", Zone="UTC"), ...
            london=struct(ID="london", Zone="Europe/London"), ...
            lordHowe=struct(ID="lord_howe", Zone="Australia/Lord_Howe"))
        missingVector = struct(empty=struct(ID="empty", Count=0, Zone="UTC"), ...
            allMissing=struct(ID="all_missing", Count=3, Zone="Europe/London"))
        invalid = {"partial", "ragged", "calendar", "bad_offset", "bad_dst", "bad_type"}
        unsupported = {"offsetless", "unspecified", "leap_second"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            folder = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.Folder = folder.Folder;
            rscript = rdata.test.findRscript();
            testCase.assertNotEmpty(rscript)
            script = fullfile(currentProject().RootFolder, "tests", "tools", "generatePosixltFixtures.R");
            command = rdata.test.quoteCommandArgument(rscript) + " " + ...
                rdata.test.quoteCommandArgument(script) + " " + rdata.test.quoteCommandArgument(testCase.Folder);
            [status, output] = system(command);
            testCase.assertEqual(status, 0, "R fixture generation failed with: " + string(output))
        end
    end

    methods (Test, TestTags = {'Posixlt'})
        function importsRInstants(testCase, source)
            id = source.ID;
            [value, metadata] = readrds(fullfile(testCase.Folder, id + ".rds"));
            expected = readmatrix(fullfile(testCase.Folder, id + ".csv"));
            info = rdatainfo(fullfile(testCase.Folder, id + ".rds"));

            testCase.verifyEqual(value.TimeZone, char(source.Zone))
            testCase.verifyEqual(posixtime(value), expected, AbsTol=1e-6)
            testCase.verifyEqual(metadata.Missing, isnan(expected))
            testCase.verifyTrue(info.Objects.Supported)
            testCase.verifyEqual(info.Objects.Size, string(numel(expected)) + "x1")
        end

        function importsUndeclaredZoneInUtc(testCase)
            value = readrds(fullfile(testCase.Folder, "no_zone.rds"));
            expected = readmatrix(fullfile(testCase.Folder, "london.csv"));

            testCase.verifyEqual(value.TimeZone, 'UTC')
            testCase.verifyEqual(posixtime(value), expected, AbsTol=1e-6)
        end

        function importsMissingVector(testCase, missingVector)
            value = readrds(fullfile(testCase.Folder, missingVector.ID + ".rds"));

            testCase.verifySize(value, [missingVector.Count 1])
            testCase.verifyClass(value, "datetime")
            testCase.verifyEqual(value.TimeZone, char(missingVector.Zone))
            testCase.verifyTrue(all(isnat(value)))
        end

        function importsWorkspaceTablesAndNestedLists(testCase)
            fixture = fullfile(testCase.Folder, "workspace.rda");
            workspace = readrdata(fixture);
            value = rdata2table(fullfile(testCase.Folder, "frame.rds"), OutputType="timetable");
            expected = readmatrix(fullfile(testCase.Folder, "london.csv"));
            frame = workspace{"frame"};
            series = workspace{"series"};

            testCase.verifyEqual(posixtime(frame.Time), expected(1:4), AbsTol=1e-6)
            testCase.verifyEqual(series{"Time"}, frame.Time)
            testCase.verifyEqual(value.Properties.RowTimes, frame.Time)
            testCase.verifyEqual(value.Price, [10; 20; 30; 40])
            testCase.verifyEqual(frame.Properties.CustomProperties.RDataVariableMetadata.MissingMask{1}, false(4,1))
        end

        function rejectsInvalidComponents(testCase, invalid)
            fixture = fullfile(testCase.Folder, invalid + ".rds");

            testCase.verifyError(@() readrds(fixture), "rdata:InvalidPosixlt")
        end

        function preservesUnsupportedRepresentations(testCase, unsupported)
            fixture = fullfile(testCase.Folder, unsupported + ".rds");
            value = readrds(fixture, PreserveUnsupported="opaque");

            testCase.verifyTrue(value.Unsupported)
            testCase.verifyError(@() readrds(fixture), "rdata:UnsupportedRClass")
        end
    end
end
