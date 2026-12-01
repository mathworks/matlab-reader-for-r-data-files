classdef headerAndPeriodBudgetTest < matlab.unittest.TestCase
    %headerAndPeriodBudgetTest - Check header and period allocation guards

    % Copyright 2026 The MathWorks, Inc.

    properties
        Folder (1,1) string
        ReviewRoot (1,1) string
        IndexedRoot (1,1) string
    end

    properties (TestParameter)
        format = {"XDR", "native"}
        period = struct(month="yearmon", quarter="yearqtr")
        series = struct(month="zoo_month", quarter="zoo_quarter")
        mode = {"classification", "inspection", "conversion"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            root = currentProject().RootFolder;
            testCase.ReviewRoot = rdata.test.generateReviewFixtures(root);
            testCase.IndexedRoot = rdata.test.generateIndexedFixtures(root);
        end
    end

    methods (TestMethodSetup)
        function prepareFolder(testCase)
            fixture = testCase.applyFixture( ...
                matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.Folder = fixture.Folder;
        end
    end

    methods (Test, TestTags = {'Synthetic', 'Resource'})
        function testEncodingStringLimit(testCase, format)
            file = headerFile(testCase.Folder, "UTF-8", 5, 3, format);
            limits = rdata.internal.defaultLimits();
            limits.MaxStringBytes = 4;

            testCase.verifyError(@() rdata.internal.parseRFileEnvelope( ...
                file, limits, rdata.internal.ParseState, true), ...
                "rdata:StringTooLarge")
        end

        function testEncodingAllocationBeforeDecode(testCase, format)
            file = headerFile(testCase.Folder, "UTF-8", 5, 3, format);
            limits = rdata.internal.defaultLimits();
            limits.MaxEstimatedAllocationBytes = dir(file).bytes;
            state = rdata.internal.ParseState;

            testCase.verifyError(@() rdata.internal.parseRFileEnvelope( ...
                file, limits, state, true), "rdata:AllocationLimitExceeded")
            testCase.verifyEqual(state.LastAllocationStage, "native-encoding-header")
            testCase.verifyLessThanOrEqual(state.EstimatedAllocationBytes, ...
                limits.MaxEstimatedAllocationBytes)
        end

        function testEncodingAtStringLimit(testCase, format)
            file = headerFile(testCase.Folder, "UTF-8", 5, 3, format);
            limits = rdata.internal.defaultLimits();
            limits.MaxStringBytes = 5;

            envelope = rdata.internal.parseRFileEnvelope(file, limits);

            testCase.verifyEqual(envelope.FileInfo.NativeEncoding, "UTF-8")
        end

        function testNegativeEncodingLength(testCase, format)
            file = headerFile(testCase.Folder, "", -1, 3, format);

            testCase.verifyError(@() rdata.internal.parseRFileEnvelope( ...
                file, rdata.internal.defaultLimits()), "rdata:InvalidLength")
        end

        function testTruncatedEncodingBeforeAllocation(testCase, format)
            file = headerFile(testCase.Folder, "", 50, 3, format);
            limits = rdata.internal.defaultLimits();
            limits.MaxEstimatedAllocationBytes = dir(file).bytes;

            testCase.verifyError(@() rdata.internal.parseRFileEnvelope( ...
                file, limits), "rdata:UnexpectedEndOfFile")
        end

        function testVersionTwoNeedsNoEncodingBudget(testCase, format)
            file = headerFile(testCase.Folder, "", 0, 2, format);
            limits = rdata.internal.defaultLimits();
            limits.MaxStringBytes = 0;
            limits.MaxEstimatedAllocationBytes = dir(file).bytes;

            envelope = rdata.internal.parseRFileEnvelope( ...
                file, limits, rdata.internal.ParseState, true);

            testCase.verifyEqual(envelope.FileInfo.NativeEncoding, "")
            testCase.verifyEqual(envelope.FileInfo.SerializationVersion, 2)
        end

        function testEmptyVersionThreeEncoding(testCase, format)
            file = headerFile(testCase.Folder, "", 0, 3, format);
            limits = rdata.internal.defaultLimits();
            limits.MaxStringBytes = 0;

            envelope = rdata.internal.parseRFileEnvelope(file, limits);

            testCase.verifyEqual(envelope.FileInfo.NativeEncoding, "")
        end

        function testPeriodGuardBeforeGridScratch(testCase, period, mode)
            file = fullfile(testCase.ReviewRoot, "rds", ...
                "period_" + period + "_base_xdr_v2.rds");
            [action, state, limit] = limitedPeriodAction(file, mode);

            testCase.verifyError(action, "rdata:AllocationLimitExceeded")
            testCase.verifyEqual(state.LastAllocationStage, "period-grid-scratch")
            testCase.verifyLessThanOrEqual(state.EstimatedAllocationBytes, limit)
        end

        function testIndexedPeriodGuardBeforeGridScratch(testCase, series, mode)
            file = fullfile(testCase.IndexedRoot, "rds", series + "_xdr_v2.rds");
            [action, state, limit] = limitedPeriodAction(file, mode);

            testCase.verifyError(action, "rdata:AllocationLimitExceeded")
            testCase.verifyEqual(state.LastAllocationStage, "period-grid-scratch")
            testCase.verifyLessThanOrEqual(state.EstimatedAllocationBytes, limit)
        end
    end
end

function file = headerFile(folder, encoding, declaredLength, version, format)
marker = 'X';
if format == "native"
    marker = 'B';
end
bytes = [uint8(marker), uint8(10), word(version, format), ...
    word(263680, format), word(197888, format)];
if version == 3
    bytes = [bytes, word(declaredLength, format), uint8(char(encoding))];
end
file = fullfile(folder, "header.rds");
fid = fopen(file, "wb");
assert(fid >= 0)
cleanup = onCleanup(@() fclose(fid));
fwrite(fid, [bytes, word(254, format)], "uint8");
end

function bytes = word(value, format)
bits = typecast(int32(value), "uint32");
bytes = reshape(typecast(bits, "uint8"), 1, []);
[~, ~, endian] = computer;
if format == "XDR" && endian == 'L'
    bytes = fliplr(bytes);
end
end

function [action, state, limit] = limitedPeriodAction(file, mode)
options = struct(Limits=rdata.internal.defaultLimits(), TextType="string", ...
    IntegerType="double", PreserveUnsupported="error", AttachMetadata=false, ...
    MetadataDetail="summary");
parsed = rdata.internal.parseRFile(file, options);
state = parsed.State;
options.State = state;
limit = state.EstimatedAllocationBytes + 256 + 24*numel(parsed.Object.Value);
options.Limits.MaxEstimatedAllocationBytes = limit;
action = @() execute(parsed.Object, options, mode);
end

function execute(object, options, mode)
switch mode
    case "classification"
        rdata.internal.classifyRObject(object, options);
    case "inspection"
        rdata.internal.summarizeRObject(object, options);
    otherwise
        rdata.internal.convertRObject(object, options);
end
end
