classdef convertPackageTablesTest < matlab.unittest.TestCase
    %convertPackageTablesTest - Check keys, panel indexes, and source shapes

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
        BaseRoot (1,1) string
    end

    properties (TestParameter)
        series = {"datatable_keyed", "datatable_empty", "datatable_unkeyed", "tsibble_panel", ...
            "tsibble_composite", "tsibble_unkeyed", "tsibble_irregular", "tsibble_numeric", ...
            "tsibble_month", "tsibble_quarter", "tsibble_week"}
        wireFormat = {"xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"}
        tsibble = {"tsibble_panel", "tsibble_composite", "tsibble_unkeyed", "tsibble_irregular", ...
            "tsibble_numeric", "tsibble_month", "tsibble_quarter", "tsibble_week"}
        malformed = struct(dtKey=struct(Id="datatable_bad_key", Error="rdata:InvalidDataTable"), ...
            tsIndex=struct(Id="tsibble_bad_index", Error="rdata:InvalidTsibble"), ...
            tsKey=struct(Id="tsibble_bad_key", Error="rdata:InvalidTsibble"), ...
            groups=struct(Id="tsibble_bad_groups", Error="rdata:InvalidTsibble"), ...
            period=struct(Id="tsibble_bad_period", Error="rdata:InvalidTimeIndex"), ...
            order=struct(Id="datatable_bad_order", Error="rdata:InvalidDataTable"), ...
            conflict=struct(Id="tsibble_conflicting_index", Error="rdata:InvalidTsibble"), ...
            interval=struct(Id="tsibble_bad_interval", Error="rdata:InvalidTsibble"), ...
            regularity=struct(Id="tsibble_missing_regularity", Error="rdata:InvalidTsibble"), ...
            fiscal=struct(Id="tsibble_missing_fiscal", Error="rdata:InvalidTimeIndex"), ...
            weekStart=struct(Id="tsibble_invalid_week_start", Error="rdata:InvalidTimeIndex"), ...
            fractional=struct(Id="tsibble_fractional_day", Error="rdata:InvalidTimeIndex"), ...
            infinite=struct(Id="tsibble_infinite_period", Error="rdata:InvalidTimeIndex"), ...
            storage=struct(Id="tsibble_wrong_period_storage", Error="rdata:InvalidClassPayload"))
        unsupportedMode = {"error", "opaque", "raw"}
        oneRow = {"frame_matrix_col", "frame_matrix_first"}
        compactRows = {"frame_compact_negative", "frame_compact_positive"}
        invalidRows = {"frame_duplicate_rows", "frame_missing_rows"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateTablePackageFixtures(currentProject().RootFolder);
            testCase.BaseRoot = rdata.test.generateSyntheticFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Package', 'Tables'})
        function testTuplesAndSourceOrderMatchR(testCase, series, wireFormat)
            [value, metadata] = readrds(fixture(testCase, series, wireFormat), ...
                MetadataDetail="full", UnmappedClassAction="storage");
            oracle = readTextOracle(fullfile(testCase.FixtureRoot, "oracle", series + ".tsv"));
            expected = oracle{:, :};
            expected(ismissing(expected)) = "NaN";
            actual = comparableTable(value);

            testCase.verifyEqual(actual, expected)
            testCase.verifyEqual(metadata.ConversionStatus, "native")
            testCase.verifyEqual(height(value), height(oracle))
            testCase.verifyEqual(value.Properties.VariableNames, oracle.Properties.VariableNames)
        end

        function testDataTableKeysIndexesAndInertPointer(testCase)
            [value, metadata] = readrds(fixture(testCase, "datatable_keyed"), MetadataDetail="full");
            descriptor = metadata.DataTable;

            testCase.verifyEqual(descriptor.Key, ["symbol"; "date"])
            testCase.verifyEqual(descriptor.SecondaryIndexes(1).Columns, "id")
            testCase.verifyEqual(descriptor.SecondaryIndexes(1).RowOrder, [2; 1; 3])
            testCase.verifyEqual(descriptor.SelfReference.RType, "EXTPTRSXP")
            testCase.verifyEqual(value.id, [int64(3); int64(2); bitshift(int64(1),53)+int64(1)])
            testCase.verifyEqual(value.Properties.UserData.RDataMetadata.DataTable.Key, descriptor.Key)
            testCase.verifyWarningFree(@() readrds(fixture(testCase, "datatable_keyed")))
        end

        function testUnknownSecondaryLayoutRetainsDiagnostic(testCase)
            [value, metadata] = readrds(fixture(testCase, "datatable_future_index"), MetadataDetail="full");

            testCase.verifyClass(value, "table")
            testCase.verifyEqual(metadata.DataTable.Diagnostics(1).Code, "rdata:UnsupportedIndexMetadata")
            testCase.verifyTrue(any([metadata.AttributeValues.Name] == "index"))
        end

        function testTsibbleAccessorMetadataMatchesR(testCase, tsibble)
            [value, metadata] = readrds(fixture(testCase, tsibble), MetadataDetail="full");
            descriptor = metadata.Tsibble;
            keys = textOracle(testCase, tsibble + "_key.txt");
            index = textOracle(testCase, tsibble + "_index.txt");
            interval = readtable(fullfile(testCase.FixtureRoot, "oracle", tsibble + "_interval.tsv"), ...
                FileType="text", Delimiter="\t", TextType="string");
            indexPosition = find([metadata.Children.Name] == index);

            testCase.verifyEqual(descriptor.KeyVariables, keys)
            testCase.verifyEqual(descriptor.IndexVariable, index)
            testCase.verifyEqual(descriptor.Interval.Name, interval.Name)
            testCase.verifyEqual(descriptor.Interval.Value, interval.Value, AbsTol=0)
            testCase.verifyEqual(descriptor.IsRegular, textOracle(testCase, tsibble + "_regular.txt") == "TRUE")
            testCase.verifyEqual(value.Properties.UserData.RDataMetadata.Tsibble.IndexVariable, index)
            testCase.verifyEqual(descriptor.IndexClass, metadata.Children(indexPosition).Metadata.RClass, ...
                "Index class stays in the source tree.")
        end

        function testPanelTimetableRetainsKeysAndDuplicateDates(testCase)
            value = rdata2table(fixture(testCase, "tsibble_panel"), OutputType="timetable");

            testCase.verifyClass(value, "timetable")
            testCase.verifyEqual(height(value), 4)
            testCase.verifyEqual(numel(unique(value.Properties.RowTimes)), 2)
            testCase.verifyEqual(value.country, ["UK"; "UK"; "US"; "US"])
            testCase.verifyEqual(value.Properties.CustomProperties.RDataRowTimeMetadata.VariableName, "month")
            testCase.verifyError(@() rdata2table(fixture(testCase, "tsibble_panel"), ...
                OutputType="timetable", RowTimes="value"), "rdata:ConflictingRowTimes")
        end

        function testNumericPanelIndexDoesNotBecomeDate(testCase)
            testCase.verifyError(@() rdata2table(fixture(testCase, "tsibble_numeric"), OutputType="timetable"), ...
                "rdata:NoncalendarTimeIndex")
        end

        function testMalformedDeclarationsFailInEveryMode(testCase, malformed, unsupportedMode)
            testCase.verifyError(@() readrds(fixture(testCase, malformed.Id), PreserveUnsupported=unsupportedMode), ...
                malformed.Error)
        end

        function testFiscalAndWeekStartsUseSourceDayCounts(testCase)
            fiscal = readrds(fixture(testCase, "tsibble_quarter_fiscal"));
            sunday = readrds(fixture(testCase, "tsibble_week_sunday"));

            testCase.verifyEqual(fiscal, datetime([2023; 2024], [11; 2], 1))
            testCase.verifyEqual(sunday, datetime([2023; 2024], [12; 1], [24; 7]))
        end

        function testOneRowMatrixColumnKeepsSourceShape(testCase, oneRow)
            value = readrds(fullfile(testCase.BaseRoot, "rds", oneRow + ".rds"));

            testCase.verifyEqual(height(value), 1)
            testCase.verifyEqual(value.m, [2 3], AbsTol=0)
        end

        function testZeroRowMatrixColumnAndRankOneArray(testCase)
            empty = readrds(fullfile(testCase.BaseRoot, "rds", "frame_zero_rows.rds"));
            value = readrds(fullfile(testCase.BaseRoot, "rds", "frame_rank_one.rds"));

            testCase.verifyEqual(height(empty), 0)
            testCase.verifySize(empty.m, [0 2])
            testCase.verifyEqual(value.x, [1; 2; 3], AbsTol=0)
        end

        function testZeroColumnDataFrameKeepsNonzeroRows(testCase)
            value = readrds(fullfile(testCase.BaseRoot, "rds", "frame_zero_columns.rds"));

            testCase.verifySize(value, [3 0])
            testCase.verifyEqual(value.Properties.UserData.RDataMetadata.RowNames, ["a"; "b"; "c"])
        end

        function testZeroWidthMatrixRemainsAColumn(testCase)
            value = readrds(fullfile(testCase.BaseRoot, "rds", "frame_zero_width_col.rds"));

            testCase.verifyEqual(height(value), 3)
            testCase.verifySize(value.m, [3 0])
            testCase.verifyEqual(string(value.Properties.VariableNames), ["id" "m"])
        end

        function testNamedListColumnKeepsOrderedRowsAndMasks(testCase)
            [value, metadata] = readrds(fullfile(testCase.BaseRoot, "rds", "frame_named_list_col.rds"), ...
                MetadataDetail="full");

            testCase.verifyEqual(value.details{1}, [1; 2], AbsTol=0)
            testCase.verifyEqual(value.details{2}, [3; NaN], AbsTol=0)
            testCase.verifyEqual(metadata.Children(2).Metadata.Names, ["first"; "second"])
        end

        function testMismatchedColumnHeightIsRejected(testCase)
            testCase.verifyError(@() readrds(fullfile(testCase.BaseRoot, "rds", "frame_bad_heights.rds")), ...
                "rdata:InvalidTableColumn")
        end

        function testWorkspaceInspectionAndDetachedMetadata(testCase)
            [value, metadata] = readrdata(fullfile(testCase.FixtureRoot, "rdata", "table_package_workspace.rda"), ...
                AttachMetadata=false, MetadataDetail="full");
            info = rdatainfo(fixture(testCase, "tsibble_panel"));

            testCase.verifyEqual(metadata.Objects.Tsibble.IndexVariable, "month")
            testCase.verifyClass(value{"panel"}, "table")
            testCase.verifyTrue(info.Objects.Supported)
            testCase.verifyEqual(info.Objects.ConversionStatus, "native")
        end

        function testCompactRowNamesPreserveNonzeroEmptyFrames(testCase, compactRows)
            file = fullfile(testCase.BaseRoot, "rds", compactRows + ".rds");
            value = readrds(file);
            info = rdatainfo(file);

            testCase.verifySize(value, [3 0])
            testCase.verifyEqual(value.Properties.UserData.RDataMetadata.RowNames, ["1"; "2"; "3"])
            testCase.verifyEqual(info.Objects.Size, "3x0")
        end

        function testInvalidRowNamesFailClosed(testCase, invalidRows)
            testCase.verifyError(@() readrds(fullfile(testCase.BaseRoot, "rds", invalidRows + ".rds")), ...
                "rdata:InvalidRowNames")
        end

        function testDeclaredRowLimitBeforeRowAllocation(testCase)
            testCase.verifyError(@() readrds(fullfile(testCase.BaseRoot, "rds", "frame_row_limit.rds")), ...
                "rdata:VectorTooLarge")
        end

        function testAbsentRowNamesUseSourceColumns(testCase)
            value = readrds(fullfile(testCase.BaseRoot, "rds", "frame_no_rows.rds"));
            empty = readrds(fullfile(testCase.BaseRoot, "rds", "frame_no_rows_empty.rds"));

            testCase.verifyEqual(value.Var1, [11; 22; 33], AbsTol=0)
            testCase.verifySize(empty, [0 0])
        end
    end
end

function file = fixture(testCase, id, wireFormat)
if nargin < 3
    wireFormat = "xdr_v3";
end
file = fullfile(testCase.FixtureRoot, "rds", id + "_" + wireFormat + ".rds");
end

function text = textOracle(testCase, name)
text = strip(string(fileread(fullfile(testCase.FixtureRoot, "oracle", name))));
if strlength(text) == 0
    text = strings(0, 1);
else
    text = splitlines(text);
end
end

function actual = comparableTable(value)
actual = strings(height(value), width(value));
for k = 1:width(value)
    column = value{:, k};
    if isdatetime(column)
        column.Format = "yyyy-MM-dd";
    end
    actual(:, k) = string(column);
end
actual(ismissing(actual)) = "NaN";
end

function value = readTextOracle(file)
opts = detectImportOptions(file, FileType="text", Delimiter="\t", VariableNamingRule="preserve");
opts = setvartype(opts, opts.VariableNames, "string");
value = readtable(file, opts);
end
