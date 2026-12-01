classdef convertPosixltTest < matlab.unittest.TestCase
    %convertPosixltTest - Check supported absolute instants and civil errors

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        timeCase = {"posixlt_utc", "posixlt_dst", "posixlt_old", "posixlt_old_utc", ...
            "posixlt_fraction", "posixlt_fixed", "posixlt_empty", "posixlt_old_new_york", "posixlt_old_lord_howe"}
        wireFormat = {"xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"}
        malformed = struct(ragged=struct(Id="posixlt_ragged", Error="rdata:InvalidPosixlt"), ...
            day=struct(Id="posixlt_bad_day", Error="rdata:InvalidPosixlt"), ...
            partial=struct(Id="posixlt_partial_missing", Error="rdata:InvalidPosixlt"), ...
            zone=struct(Id="posixlt_bad_zone", Error="rdata:InvalidTimeZone"), ...
            ambiguous=struct(Id="posixlt_ambiguous", Error="rdata:AmbiguousTime"), ...
            offset=struct(Id="posixlt_conflicting_offset", Error="rdata:InconsistentTimeZone"), ...
            dst=struct(Id="posixlt_conflicting_dst", Error="rdata:InconsistentTimeZone"), ...
            missingZone=struct(Id="posixlt_unspecified_zone", Error="rdata:UnspecifiedTimeZone"), ...
            nonexistent=struct(Id="posixlt_nonexistent", Error="rdata:NonexistentTime"))
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generatePosixltFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Synthetic', 'DateTime'})
        function testEpochAndMissingnessMatchR(testCase, timeCase, wireFormat)
            [value, metadata] = readrds(fixture(testCase, timeCase, wireFormat), MetadataDetail="full");
            oracle = readtable(fullfile(testCase.FixtureRoot, "oracle", timeCase + ".tsv"), ...
                FileType="text", Delimiter="\t", ReadVariableNames=true);

            testCase.verifyClass(value, "datetime")
            testCase.verifyEqual(posixtime(value), oracle.Epoch, AbsTol=1e-6)
            testCase.verifyEqual(metadata.MissingMask, logical(oracle.Missing))
            testCase.verifyEqual(numel(value), height(oracle))
            testCase.verifyEqual(metadata.ConversionStatus, "native")
        end

        function testInvalidCivilTimesHaveNamedErrors(testCase, malformed)
            testCase.verifyError(@() readrds(fixture(testCase, malformed.Id)), malformed.Error)
        end

        function testLondonRepeatedHourHasTwoInstants(testCase)
            value = readrds(fixture(testCase, "posixlt_dst"));

            testCase.verifyEqual(string(value.TimeZone), "Europe/London")
            testCase.verifyEqual(hour(value), [1; 1])
            testCase.verifyEqual(seconds(value(2)-value(1)), 3600, AbsTol=1e-9)
        end

        function testLeapSecondsStayUnsupportedAndOpaque(testCase)
            file = fixture(testCase, "posixlt_leap_second");
            value = readrds(file, PreserveUnsupported="opaque");

            testCase.verifyError(@() readrds(file), "rdata:UnsupportedDateTime")
            testCase.verifyTrue(value.Unsupported)
            testCase.verifyEqual(value.ReasonCode, "rdata:UnsupportedDateTime")
        end

        function testWorkspaceAndInspectionUsePerDateShape(testCase)
            value = readrdata(fullfile(testCase.FixtureRoot, "rdata", "posixlt_workspace.rda"));
            info = rdatainfo(fixture(testCase, "posixlt_utc"));

            testCase.verifyEqual(numel(value{"times"}), 2)
            testCase.verifyTrue(info.Objects.Supported)
            testCase.verifyEqual(info.Objects.Size, "2x1")
            testCase.verifyEqual(info.Objects.ConversionStatus, "native")
        end

        function testReliableOffsetsWithMissingDisplayZone(testCase)
            [value, metadata] = readrds(fixture(testCase, "posixlt_offset_no_zone"), MetadataDetail="full");

            testCase.verifyEqual(string(value.TimeZone), "UTC")
            testCase.verifyEqual(posixtime(value), [1729989000; 1729992600], AbsTol=1e-9)
            testCase.verifyEqual(metadata.Diagnostics(1).Code, "rdata:AssumedTimeZone")
        end

        function testOldFixedOffsetWithoutGmtoff(testCase)
            value = readrds(fixture(testCase, "posixlt_old_fixed"));

            testCase.verifyEqual(string(value.TimeZone), "+02:00")
            testCase.verifyEqual(posixtime(value), [-43200; 1717243200], AbsTol=1e-6)
        end

        function testUnverifiedOffsetlessHistoryIsUnsupported(testCase)
            testCase.verifyError(@() readrds(fixture(testCase, "posixlt_unverified_offsetless")), ...
                "rdata:UnsupportedDateTime")
        end

        function testTableColumnMaskAndSourceChildren(testCase)
            [value, metadata] = readrds(fixture(testCase, "posixlt_table"), MetadataDetail="full");
            variable = value.Properties.CustomProperties.RDataVariableMetadata;

            testCase.verifyClass(value.time, "datetime")
            testCase.verifyEqual(variable.MissingMask{2}, [false; true])
            testCase.verifyEqual(metadata.Children(2).Metadata.MissingMask, [false; true])
            testCase.verifyEqual(numel(metadata.Children(2).Metadata.Children), 11)
        end

        function testPosixctIgnoresLaterAbbreviationForEmptyIdentifier(testCase)
            [value, metadata] = readrds(fixture(testCase, "posixct_empty_first_zone"), MetadataDetail="full");

            testCase.verifyEqual(string(value.TimeZone), "UTC")
            testCase.verifyEqual(posixtime(value), [0; 3600], AbsTol=1e-9)
            testCase.verifyEqual(metadata.Diagnostics(1).Code, "rdata:AssumedTimeZone")
            testCase.verifyError(@() readrds(fixture(testCase, "posixct_invalid_zone")), "rdata:InvalidTimeZone")
        end
    end
end

function file = fixture(testCase, id, wireFormat)
if nargin < 3
    wireFormat = "xdr_v3";
end
file = fullfile(testCase.FixtureRoot, "rds", id + "_" + wireFormat + ".rds");
end
