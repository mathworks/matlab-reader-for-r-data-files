classdef convertIndexedSeriesTest < matlab.unittest.TestCase
    %convertIndexedSeriesTest - Check real package indexes and observations

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        series = {"xts_date", "xts_dst", "xts_fractional", "xts_duplicate", ...
            "xts_one_row", "xts_empty", "zoo_month", "zoo_quarter", "zoo_numeric", ...
            "zoo_date", "zoo_posixct", "zoo_empty", "zooreg_numeric"}
        wireFormat = {"xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"}
        invalidCase = struct(length=struct(Id="xts_invalid_length", Error="rdata:InvalidTimeIndex"), ...
            nonfinite=struct(Id="zoo_invalid_index", Error="rdata:InvalidTimeIndex"), ...
            zone=struct(Id="xts_invalid_zone", Error="rdata:InvalidTimeZone"), ...
            period=struct(Id="zoo_invalid_period", Error="rdata:InvalidTimeIndex"), ...
            zoneType=struct(Id="xts_invalid_zone_type", Error="rdata:InvalidTimeIndex"), ...
            tclass=struct(Id="xts_invalid_tclass", Error="rdata:InvalidTimeIndex"), ...
            frequency=struct(Id="zooreg_invalid_frequency", Error="rdata:InvalidTimeSeries"))
        unsupportedCase = struct(customIndex=struct(Id="zoo_custom_index", Error="rdata:UnsupportedTimeIndex"), ...
            textIndex=struct(Id="zoo_text_index", Error="rdata:UnsupportedTimeIndex"), ...
            characters=struct(Id="zoo_characters", Error="rdata:UnsupportedRClass"))
        unsupportedMode = {"error", "opaque", "raw"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateIndexedFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Package', 'TimeSeries'})
        function testIndexesAndValuesMatchR(testCase, series, wireFormat)
            [value, metadata] = readrds(fixture(testCase, series, wireFormat));
            oracle = readtable(fullfile(testCase.FixtureRoot, "oracle", series + ".tsv"), ...
                FileType="text", Delimiter="\t", TextType="string", VariableNamingRule="preserve");
            maskOracle = readtable(fullfile(testCase.FixtureRoot, "oracle", series + "_missing.tsv"), ...
                FileType="text", Delimiter="\t");
            [observations, expected] = comparableValues(value, oracle, logical(maskOracle.Missing));

            testCase.verifyEqual(height(value), height(oracle))
            testCase.verifyEqual(observations, expected, AbsTol=1e-10)
            testCase.verifyEqual(metadata.MissingMask(:), logical(maskOracle.Missing))
            testCase.verifyEqual(comparableIndex(value, oracle.Index), oracle.Index, AbsTol=1e-6)
            testCase.verifyEqual(metadata.ConversionStatus, "native")
        end

        function testLondonDstInstantsRemainDistinct(testCase)
            value = readrds(fixture(testCase, "xts_dst"));
            times = value.Properties.RowTimes;

            testCase.verifyEqual(string(times.TimeZone), "Europe/London")
            testCase.verifyEqual(hour(times), [1; 1])
            testCase.verifyEqual(seconds(times(2)-times(1)), 3600, AbsTol=1e-9)
        end

        function testDuplicateAndUnsortedIndexesAreRetained(testCase)
            value = readrds(fixture(testCase, "xts_unsorted"));

            testCase.verifyEqual(posixtime(value.Properties.RowTimes), ...
                [1729992600; 1729989000; 1729989000], AbsTol=1e-9)
            testCase.verifyEqual(value.Series1, [1; 2; 3], AbsTol=0)
        end

        function testMetadataRetainsIndexUnitsAndOriginalNames(testCase)
            [value, metadata] = readrds(fixture(testCase, "xts_one_row"), MetadataDetail="full");
            descriptor = metadata.TimeSeries;

            testCase.verifyEqual(descriptor.SourceIndex, -86400, AbsTol=0)
            testCase.verifyEqual(descriptor.IndexClass, "Date")
            testCase.verifyEqual(descriptor.PeriodAnchor, "UTC-date")
            testCase.verifyEqual(descriptor.NameMapping.OriginalName, ["Price"; "Price"; "Time"])
            testCase.verifyEqual(width(value), 3)
            testCase.verifyEqual(numel(unique(value.Properties.VariableNames)), 3)
            testCase.verifyEqual(descriptor, value.Properties.UserData.RDataMetadata.TimeSeries)
        end

        function testAbsentZoneUsesUtcWithDiagnostic(testCase)
            [value, metadata] = readrds(fixture(testCase, "xts_missing_zone"));
            info = rdatainfo(fixture(testCase, "xts_missing_zone"));

            testCase.verifyEqual(string(value.Properties.RowTimes.TimeZone), "UTC")
            testCase.verifyEqual(metadata.TimeSeries.Diagnostics.Code, "rdata:AssumedTimeZone")
            testCase.verifyEqual(info.Objects.Diagnostic, "rdata:AssumedTimeZone")
        end

        function testInvalidIndexesFailInEveryMode(testCase, invalidCase, unsupportedMode)
            testCase.verifyError( ...
                @() readrds(fixture(testCase, invalidCase.Id), PreserveUnsupported=unsupportedMode), ...
                invalidCase.Error)
        end

        function testUnsupportedSchemaHasNamedDiagnostic(testCase, unsupportedCase)
            file = fixture(testCase, unsupportedCase.Id);
            value = readrds(file, PreserveUnsupported="opaque");

            testCase.verifyError(@() readrds(file), unsupportedCase.Error)
            testCase.verifyTrue(value.Unsupported)
            testCase.verifyEqual(value.ReasonCode, unsupportedCase.Error)
        end

        function testUnvalidatedHistoricalLayoutIsExplicit(testCase)
            testCase.verifyError(@() readrds(fixture(testCase, "xts_legacy_metadata")), "rdata:UnsupportedTimeIndex")
        end

        function testTableTimetableAndWorkspaceApis(testCase)
            file = fixture(testCase, "xts_dst");
            tableValue = rdata2table(file);
            timetableValue = rdata2table(file, OutputType="timetable");
            workspace = readrdata(fullfile(testCase.FixtureRoot, "rdata", "indexed_workspace.rda"));
            variables = tableValue.Properties.CustomProperties.RDataVariableMetadata;

            testCase.verifyClass(tableValue, "table")
            testCase.verifyEqual(tableValue.Time, timetableValue.Properties.RowTimes)
            testCase.verifyEqual(variables.VariableName, ["Time"; "Series1"])
            testCase.verifyEqual(workspace{"series"}.Properties.RowTimes, timetableValue.Properties.RowTimes)
            testCase.verifyError(@() rdata2table(file, RowTimes="Series1"), "rdata:ConflictingRowTimes")
        end

        function testNumericTimetableRequestFails(testCase)
            testCase.verifyError(@() rdata2table(fixture(testCase, "zoo_numeric"), OutputType="timetable"), ...
                "rdata:NoncalendarTimeIndex")
        end

        function testZooregFrequencyAndGapsArePreserved(testCase)
            [value, metadata] = readrds(fixture(testCase, "zooreg_numeric"), MetadataDetail="full");

            testCase.verifyClass(value, "table")
            testCase.verifyEqual(metadata.TimeSeries.Frequency, 2.5, AbsTol=0)
            testCase.verifyEqual(value.Index, [1.2; 1.6; 2], AbsTol=1e-12)
        end

        function testInspectionAndAttachmentOff(testCase)
            file = fixture(testCase, "xts_date");
            [value, metadata] = readrds(file, AttachMetadata=false, MetadataDetail="full");
            info = rdatainfo(file);

            testCase.verifyEqual(info.Objects.Size, "3x2")
            testCase.verifyTrue(info.Objects.Supported)
            testCase.verifyFalse(isprop(value.Properties.CustomProperties, "RDataVariableMetadata"))
            testCase.verifyEqual(metadata.TimeSeries.SourceIndex, [1704153600; 1704240000; 1704412800], AbsTol=0)
        end

        function testComplexStorageAndMissingness(testCase)
            [value, metadata] = readrds(fixture(testCase, "zoo_complex"), MetadataDetail="full");

            testCase.verifyEqual(value.Series1([1 3]), [1+2i; 3-4i], AbsTol=0)
            testCase.verifyEqual(metadata.MissingMask, [false; true; false])
            testCase.verifyEqual(metadata.RealMissingMask, [false; true; false])
            testCase.verifyEqual(metadata.ImagMissingMask, [false; true; false])
        end

        function testStandaloneYearmonWithMissing(testCase)
            [value, metadata] = readrds(fixture(testCase, "yearmon_missing"));

            testCase.verifyEqual(value, datetime([2023; NaN; 2024], [12; NaN; 3], 1))
            testCase.verifyEqual(metadata.MissingMask, [false; true; false])
        end

        function testIntegerOptionAppliesToDataAndNumericIndex(testCase)
            value = readrds(fixture(testCase, "zoo_integer_index"), IntegerType="int32");

            testCase.verifyEqual(value.Index, int32([1; 2; 4]))
            testCase.verifyEqual(value.Series1, int32([1; 2; 3]))
        end
    end
end

function file = fixture(testCase, id, wireFormat)
if nargin < 3
    wireFormat = "xdr_v3";
end
file = fullfile(testCase.FixtureRoot, "rds", id + "_" + wireFormat + ".rds");
end

function [actual, expected] = comparableValues(value, oracle, mask)
columns = 1:width(value);
if istable(value)
    columns = 2:width(value);
end
actual = double(value{:, columns});
expected = oracle{:, 2:end};
if ~isnumeric(expected)
    expected = double(expected == "TRUE");
end
actual(mask) = NaN;
expected(mask) = NaN;
end

function index = comparableIndex(value, expected)
if istable(value)
    index = value.Index;
elseif isdatetime(expected)
    index = value.Properties.RowTimes;
elseif isstring(expected)
    times = value.Properties.RowTimes;
    times.Format = "yyyy-MM-dd";
    index = string(times);
else
    index = posixtime(value.Properties.RowTimes);
end
end
