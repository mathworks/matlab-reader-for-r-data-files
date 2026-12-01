classdef managedAllocationTest < matlab.unittest.TestCase
    %managedAllocationTest - Check allocation stages and shared descriptors
    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        mode = {"one", "two", "inspection", "column"}
        edge = {"budget_posixlt_empty", "budget_posixlt_missing"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateReviewFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Synthetic'})
        function testGuardBeforeCivilScratch(testCase,mode)
            [action,state] = limitedAction(testCase.FixtureRoot,mode,"budget_posixlt");
            testCase.verifyError(action,"rdata:AllocationLimitExceeded")
            testCase.verifyEqual(state.LastAllocationStage,"posixlt-scratch")
            testCase.verifyEqual(state.PosixltMaterializations,0)
        end

        function testGuardBeforePeriodScratch(testCase)
            [action,state] = limitedAction(testCase.FixtureRoot,"one","budget_period");
            testCase.verifyError(action,"rdata:AllocationLimitExceeded")
            testCase.verifyEqual(state.LastAllocationStage,"period-scratch")
            testCase.verifyEqual(state.PeriodMaterializations,0)
        end

        function testCivilMaterializedOnce(testCase,mode)
            state = successfulAction(testCase.FixtureRoot,mode,"budget_posixlt");
            testCase.verifyEqual(state.PosixltMaterializations,1)
        end

        function testPeriodMaterializedOnce(testCase)
            state = successfulAction(testCase.FixtureRoot,"two","budget_period");
            testCase.verifyEqual(state.PeriodMaterializations,1)
        end

        function testGroupCoverageGuardBeforeAllocation(testCase)
            [action,state] = limitedAction(testCase.FixtureRoot,"inspection","budget_panel");
            testCase.verifyError(action,"rdata:AllocationLimitExceeded")
            testCase.verifyEqual(state.LastAllocationStage,"tsibble-groups")
        end

        function testPeriodIndexDescriptorReused(testCase)
            state = successfulAction(testCase.FixtureRoot,"two","budget_panel");
            testCase.verifyEqual(state.PeriodMaterializations,1)
        end

        function testEmptyAndMissingCivilValues(testCase,edge)
            [value,metadata] = readrds(fixture(testCase.FixtureRoot,edge));
            testCase.verifyTrue(all(isnat(value)))
            testCase.verifyTrue(all(metadata.MissingMask))
        end
    end
end

function [action,state] = limitedAction(root,mode,id)
[object,options] = prepare(root,mode,id);
state = options.State;
extra = 4000;
if mode == "column"
    extra = 100000;
end
options.Limits.MaxEstimatedAllocationBytes = state.EstimatedAllocationBytes + extra;
action = @() execute(object,options,mode);
end

function state = successfulAction(root,mode,id)
[object,options] = prepare(root,mode,id);
execute(object,options,mode);
state = options.State;
end

function [object,options] = prepare(root,mode,id)
if mode == "column", id = "budget_posixlt_frame"; end
options = struct(Limits=rdata.internal.defaultLimits(),TextType="string",IntegerType="double", ...
    PreserveUnsupported="error",AttachMetadata=true,MetadataDetail="summary");
parsed = rdata.internal.parseRFile(fixture(root,id),options);
object = parsed.Object;
options.State = parsed.State;
end

function execute(object,options,mode)
switch mode
    case "inspection"
        rdata.internal.summarizeRObject(object,options);
    case "two"
        [~,metadata] = rdata.internal.convertRObject(object,options); %#ok<ASGLU>
    otherwise
        rdata.internal.convertRObject(object,options);
end
end

function file = fixture(root,id)
file = fullfile(root,"rds",id+"_xdr_v3.rds");
end
