classdef tableSchemaInspectionTest < matlab.unittest.TestCase
    %tableSchemaInspectionTest - Keep source row schemas consistent across APIs
    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        invalid = {"bad_frame", "bad_tibble", "bad_datatable", "bad_panel"}
        format = {"xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateReviewFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Synthetic'})
        function testBadHeightIsInvalidInInspection(testCase,invalid,format)
            file = fullfile(testCase.FixtureRoot,"rds",invalid+"_"+format+".rds");
            info = rdatainfo(file);
            testCase.verifyFalse(info.Objects.Supported)
            testCase.verifyEqual(info.Objects.ConversionStatus,"invalid")
            testCase.verifyEqual(info.Objects.Diagnostic,"rdata:InvalidTableColumn")
            testCase.verifyError(@() readrds(file),"rdata:InvalidTableColumn")
            testCase.verifyError(@() rdata2table(file),"rdata:InvalidTableColumn")
        end

        function testPosixltLogicalHeightWithoutRowNames(testCase,format)
            file = fullfile(testCase.FixtureRoot,"rds","posixlt_frame_no_rows_"+format+".rds");
            info = rdatainfo(file);
            value = readrds(file);
            testCase.verifyTrue(info.Objects.Supported)
            testCase.verifyEqual(info.Objects.Size,"128x1")
            testCase.verifySize(value,[128 1])
        end

        function testInvalidRowNamesAreReported(testCase)
            file = fullfile(testCase.FixtureRoot,"rds","bad_rows_xdr_v3.rds");
            info = rdatainfo(file);
            testCase.verifyFalse(info.Objects.Supported)
            testCase.verifyEqual(info.Objects.Diagnostic,"rdata:InvalidRowNames")
            testCase.verifyError(@() readrds(file),"rdata:InvalidRowNames")
        end

        function testNestedSourceHeightIsPreserved(testCase)
            file = fullfile(testCase.FixtureRoot,"rds","nested_frames_xdr_v3.rds");
            info = rdatainfo(file);
            testCase.verifyTrue(info.Objects.Supported)
            testCase.verifyEqual(info.Objects.Size,"2x1")
            testCase.verifyError(@() limitedShape(file),"rdata:RecursionLimitExceeded")
        end
    end
end

function limitedShape(file)
options = struct(Limits=rdata.internal.defaultLimits());
parsed = rdata.internal.parseRFile(file,options);
options.Limits.MaxRecursionDepth = 1;
options.State = parsed.State;
rdata.internal.validateDataFrameShape(parsed.Object,options);
end
