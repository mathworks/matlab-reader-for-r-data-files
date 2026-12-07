classdef posixltImportTest < matlab.unittest.TestCase
    %posixltImportTest - Import R civil times using MATLAB time zone rules

    % Copyright 2026 The MathWorks, Inc.

    properties
        Folder (1,1) string
    end

    properties (TestParameter)
        source = struct(legacy=struct(ID="legacy", Zone="UTC"), ...
            london=struct(ID="london", Zone="Europe/London"), ...
            lordHowe=struct(ID="lord_howe", Zone="Australia/Lord_Howe"), ...
            offsetless=struct(ID="offsetless", Zone="Europe/London"), ...
            offsetlessHalfHour=struct(ID="offsetless_half_hour", Zone="Australia/Lord_Howe"))
        missingVector = struct(empty=struct(ID="empty", Count=0, Zone="UTC"), ...
            allMissing=struct(ID="all_missing", Count=3, Zone="Europe/London"))
        invalid = {"partial", "ragged", "ragged_zone", "calendar", ...
            "bad_offset", "bad_dst", "bad_type", "bad_second"}
        unsupported = {"unspecified", "ambiguous", "gap", "political_overlap", "unlisted_leap"}
        leapSource = {"leap_utc", "leap_paris"}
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

        function importsLeapSecondsInUtc(testCase, leapSource)
            [value, metadata] = readrds(fullfile(testCase.Folder, leapSource + ".rds"));
            expected = datetime([2016;2016;2017], [12;12;1], [31;31;1], ...
                [23;23;0], [59;59;0], [59.9999999;60.9999999;0.25], TimeZone="UTCLeapSeconds");

            testCase.verifyEqual(value.TimeZone, 'UTCLeapSeconds')
            testCase.verifyEqual(seconds(value(1:3)-expected), zeros(3,1), AbsTol=1e-9)
            testCase.verifyEqual(seconds(diff(value(1:3))), [1;0.2500001], AbsTol=1e-9)
            testCase.verifyTrue(isnat(value(4)))
            testCase.verifyEqual(metadata.Missing, [false;false;false;true])
        end

        function importsLeapSecondRowTimes(testCase)
            value = rdata2table(fullfile(testCase.Folder, "leap_frame.rds"), OutputType="timetable");
            expected = readrds(fullfile(testCase.Folder, "leap_utc.rds"));

            testCase.verifyEqual(value.Properties.RowTimes, expected)
            testCase.verifyEqual(value.Price, [10;20;30;40])
            testCase.verifyEqual(value.Properties.CustomProperties.RDataRowTimeMetadata.MissingMask{1}, ...
                [false;false;false;true])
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
