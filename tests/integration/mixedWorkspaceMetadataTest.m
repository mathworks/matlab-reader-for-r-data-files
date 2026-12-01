classdef mixedWorkspaceMetadataTest < matlab.unittest.TestCase
    %mixedWorkspaceMetadataTest - Exercise stable schemas across mixed adapters

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        format = {"xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"}
        detail = {"summary", "full"}
        attach = {true, false}
        unsupported = {"opaque", "raw"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateReviewFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Synthetic'})
        function testMixedAdapters(testCase, format, detail, attach)
            file = fullfile(testCase.FixtureRoot,"rdata","mixed_adapters_"+format+".rda");
            [workspace,metadata] = readrdata(file,MetadataDetail=detail,AttachMetadata=attach);

            testCase.verifyEqual(workspace{"scalar"},42)
            testCase.verifyClass(workspace{"series"},"table")
            testCase.verifyTrue(issparse(workspace{"mat"}))
            testCase.verifyEqual([metadata.Objects.ObjectName], ...
                ["scalar","series","mat","frame","datatable","panel"])
            testCase.verifyEmpty(metadata.Objects(1).TimeSeries)
            testCase.verifyNotEmpty(metadata.Objects(2).TimeSeries)
            testCase.verifyNotEmpty(metadata.Objects(3).Sparse)
            testCase.verifyNotEmpty(metadata.Objects(5).DataTable)
            testCase.verifyNotEmpty(metadata.Objects(6).Tsibble)
        end

        function testUnsupportedSchema(testCase, format, detail, attach, unsupported)
            file = fullfile(testCase.FixtureRoot,"rdata","mixed_unsupported_"+format+".rda");
            [workspace,metadata] = readrdata(file,MetadataDetail=detail,AttachMetadata=attach, ...
                PreserveUnsupported=unsupported);

            testCase.verifyClass(workspace{"opaque"},"struct")
            testCase.verifyEqual(metadata.Objects(7).RType,"CLOSXP")
            testCase.verifyNumElements(metadata.Objects,7)
            testCase.verifyEmpty(metadata.Objects(7).TimeSeries)
            testCase.verifyEqual(metadata.Objects(7).ConversionStatus,"opaque")
        end

        function testSummaryHasNoRecursiveFields(testCase)
            file = fullfile(testCase.FixtureRoot,"rdata","mixed_adapters_xdr_v3.rda");
            [~,metadata] = readrdata(file);
            testCase.verifyFalse(isfield(metadata.Objects,"Children"))
            testCase.verifyFalse(isfield(metadata.Objects,"AttributeValues"))
        end

        function testSingleOutputPreserved(testCase, format)
            file = fullfile(testCase.FixtureRoot,"rdata","mixed_adapters_"+format+".rda");
            workspace = readrdata(file);
            testCase.verifyEqual(workspace{"scalar"},42)
            testCase.verifyTrue(issparse(workspace{"mat"}))
        end

        function testRawRecordIsInert(testCase, format)
            file = fullfile(testCase.FixtureRoot,"rdata","mixed_unsupported_"+format+".rda");
            workspace = readrdata(file,PreserveUnsupported="raw");
            testCase.verifyEqual(workspace{"opaque"}.Type,"CLOSXP")
            testCase.verifyEqual(workspace{"opaque"}.ParsingStatus,"diagnostic")
        end
    end
end
