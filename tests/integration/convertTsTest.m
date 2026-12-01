classdef convertTsTest < matlab.unittest.TestCase
    %convertTsTest - Check preserved R time coordinates and calendar policy

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        series = {"ts_quarterly", "ts_monthly", "ts_annual", "ts_noncalendar", ...
            "ts_integer", "ts_one_column", "ts_one_row", "ts_long"}
        invalidSeries = {"ts_invalid_tsp", "ts_invalid_frequency", "ts_empty"}
        versionSuffix = {"", "_v2"}
        calendarSeries = {"ts_quarterly", "ts_monthly", "ts_annual", "ts_long", "ts_one_column", "ts_one_row"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateSyntheticFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Synthetic'})
        function testNumericIndexMatchesR(testCase, series, versionSuffix)
            file = fullfile(testCase.FixtureRoot, "rds", series + versionSuffix + ".rds");
            value = readrds(file);
            oracle = readtable(fullfile(testCase.FixtureRoot, series + "_oracle.tsv"), ...
                FileType="text", Delimiter="\t", ReadVariableNames=true, VariableNamingRule="preserve");

            testCase.verifyClass(value, "table")
            testCase.verifyEqual(value.Index, oracle{:, 1}, AbsTol=1e-10)
            testCase.verifyEqual(double(value{:, 2:end}), oracle{:, 2:end}, AbsTol=1e-10)
            testCase.verifyEqual(height(value), height(oracle))
        end

        function testQuarterlyCalendarStarts(testCase)
            value = readrds(fullfile(testCase.FixtureRoot, "rds", "ts_quarterly.rds"), TsTimeBasis="calendar");

            testCase.verifyClass(value, "timetable")
            testCase.verifyEqual(value.Properties.RowTimes, datetime([2023; 2024; 2024; 2024], [10; 1; 4; 7], 1))
            testCase.verifyEqual(value{:, 1}, [1; NaN; 3; 4], AbsTol=0)
        end

        function testMonthlyCalendarAndNames(testCase)
            value = readrds(fullfile(testCase.FixtureRoot, "rds", "ts_monthly.rds"), TsTimeBasis="calendar");

            testCase.verifyEqual(value.Properties.VariableNames, {'GDP', 'CPI'})
            testCase.verifyEqual(value.Properties.RowTimes, datetime([2023; 2024; 2024], [12; 1; 2], 1))
            testCase.verifyEqual(value.CPI, [2; NaN; 3], AbsTol=0)
        end

        function testNoncalendarFrequencyRejectedExplicitly(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "ts_noncalendar.rds");

            testCase.verifyError(@() readrds(file, TsTimeBasis="calendar"), "rdata:UnsupportedTimeBasis")
        end

        function testInvalidTspCannotFallThrough(testCase, invalidSeries)
            file = fullfile(testCase.FixtureRoot, "rds", invalidSeries + ".rds");

            testCase.verifyError(@() readrds(file, PreserveUnsupported="opaque"), "rdata:InvalidTimeSeries")
        end

        function testIntegerStorageAndMasks(testCase)
            [value, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "ts_integer.rds"), ...
                IntegerType="int32", MetadataDetail="full");
            column = value.Properties.CustomProperties.RDataVariableMetadata;

            testCase.verifyClass(value.Series1, "int32")
            testCase.verifyEqual(column.MissingMask{column.VariableName == "Series1"}, [false; false; true])
            testCase.verifyEqual(metadata.TimeSeries.TimeBasis, "numeric")
            testCase.verifyEqual(metadata.TimeSeries.Frequency, 12)
        end

        function testCalendarTableApiAndSelector(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "ts_monthly.rds");
            value = rdata2table(file, TsTimeBasis="calendar");
            timetableValue = rdata2table(file, TsTimeBasis="calendar", OutputType="timetable");

            testCase.verifyClass(value, "table")
            testCase.verifyEqual(value.Time, timetableValue.Properties.RowTimes)
            testCase.verifyError(@() rdata2table(file, TsTimeBasis="calendar", RowTimes="CPI"), ...
                "rdata:ConflictingRowTimes")
        end

        function testNumericTimetableRequiresTemporalIndex(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "ts_quarterly.rds");

            testCase.verifyError(@() rdata2table(file, OutputType="timetable"), "rdata:NoncalendarTimeIndex")
        end

        function testWorkspaceAndInspection(testCase)
            value = readrdata(fullfile(testCase.FixtureRoot, "rdata", "ts_workspace.rda"), TsTimeBasis="calendar");
            info = rdatainfo(fullfile(testCase.FixtureRoot, "rds", "ts_monthly.rds"));

            testCase.verifyClass(value{"series"}, "timetable")
            testCase.verifyTrue(info.Objects.Supported)
            testCase.verifyEqual(info.Objects.Size, "3x2")
            testCase.verifyEqual(info.Objects.ConversionStatus, "native")
        end

        function testCalendarMatchesIndependentRPeriods(testCase, calendarSeries)
            file = fullfile(testCase.FixtureRoot, "rds", calendarSeries + ".rds");
            value = readrds(file, TsTimeBasis="calendar");
            text = strip(string(fileread(fullfile(testCase.FixtureRoot, calendarSeries + "_calendar.txt"))));
            expected = datetime(splitlines(text), InputFormat="yyyy-MM-dd");

            testCase.verifyEqual(value.Properties.RowTimes, expected)
            testCase.verifyEqual(string(value.Properties.RowTimes.TimeZone), "")
        end

        function testOffGridCalendarRejected(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "ts_off_grid.rds");

            testCase.verifyError(@() readrds(file, TsTimeBasis="calendar"), "rdata:UnsupportedTimeBasis")
        end

        function testHugeCalendarCoordinateRejected(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "ts_huge_calendar.rds");

            testCase.verifyError(@() readrds(file, TsTimeBasis="calendar"), "rdata:UnsupportedTimeBasis")
        end

        function testGeneratedNamesKeepOriginalMapping(testCase)
            [value, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "ts_one_row.rds"), ...
                MetadataDetail="full");
            mapping = metadata.TimeSeries.NameMapping;

            testCase.verifyEqual(height(value), 1)
            testCase.verifyEqual(mapping.OriginalName, ["Price"; "Price"; "Index"])
            testCase.verifyEqual(numel(unique(value.Properties.VariableNames)), width(value))
            testCase.verifyEqual(value{1, 2:end}, [1 2 3], AbsTol=0)
        end

        function testAttachmentOffStillKeepsIndex(testCase)
            value = readrds(fullfile(testCase.FixtureRoot, "rds", "ts_monthly.rds"), ...
                TsTimeBasis="calendar", AttachMetadata=false);

            testCase.verifyClass(value, "timetable")
            testCase.verifyFalse(isprop(value.Properties.CustomProperties, "RDataVariableMetadata"))
        end
    end
end
