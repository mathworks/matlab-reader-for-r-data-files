classdef classDispatchTest < matlab.unittest.TestCase
    %classDispatchTest - Check semantic classification and class policy

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        invalidClass = {"date", "frame", "integer64", "posixct", "posixlt", "difftime", "factor", "sparse"}
        unsafePolicy = {"warn", "error", "storage"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateSyntheticFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Synthetic'})
        function testExplicitStorageKeepsDataAndMetadata(testCase)
            [value, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "class_custom_numeric.rds"), ...
                UnmappedClassAction="storage", MetadataDetail="full");

            testCase.verifyEqual(value, [1; 2], AbsTol=0)
            testCase.verifyEqual(metadata.ConversionStatus, "storage-only")
            testCase.verifyEqual(metadata.RClass, "my_measure")
        end

        function testDefaultWarnsForStoredClasses(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "class_custom_numeric.rds");

            testCase.verifyWarning(@() readrds(file), "rdata:UnmappedRClass")
        end

        function testWarningAggregatesClassesAndPaths(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "class_custom_mix.rds");
            message = captureWarning(@() readrds(file));

            testCase.verifyTrue(contains(message, "my_measure"))
            testCase.verifyTrue(contains(message, "my_model"))
            testCase.verifyTrue(contains(message, "Children(1)"))
            testCase.verifyTrue(contains(message, "Children(3)"))
        end

        function testStrictPolicyRejectsUnknownClass(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "class_custom_model.rds");

            testCase.verifyError(@() readrds(file, UnmappedClassAction="error"), "rdata:UnmappedRClass")
        end

        function testStoredModelComponentsRemainUsable(testCase)
            [value, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "class_custom_model.rds"), ...
                UnmappedClassAction="storage", MetadataDetail="full");

            testCase.verifyEqual(value{"coef"}, [1; 2], AbsTol=0)
            testCase.verifyEqual(metadata.ConversionStatus, "storage-only")
        end

        function testInspectionAgreesForStorageOnly(testCase)
            info = rdatainfo(fullfile(testCase.FixtureRoot, "rds", "class_custom_numeric.rds"));

            testCase.verifyTrue(info.Objects.Supported)
            testCase.verifyEqual(info.Objects.ConversionStatus, "storage-only")
            testCase.verifyTrue(contains(join(info.Warnings), "my_measure"))
        end

        function testMalformedRecognizedClassIsInvalid(testCase, invalidClass)
            file = fullfile(testCase.FixtureRoot, "rds", "class_invalid_" + invalidClass + ".rds");
            info = rdatainfo(file);

            testCase.verifyFalse(info.Objects.Supported)
            testCase.verifyEqual(info.Objects.ConversionStatus, "invalid")
            testCase.verifyEqual(info.Objects.Diagnostic, "rdata:InvalidClassPayload")
            testCase.verifyError(@() readrds(file, PreserveUnsupported="opaque"), "rdata:InvalidClassPayload")
        end

        function testIndexedClassCannotBecomePlainArray(testCase, unsafePolicy)
            file = fullfile(testCase.FixtureRoot, "rds", "class_indexed_unknown.rds");

            testCase.verifyError(@() readrds(file, UnmappedClassAction=unsafePolicy), "rdata:UnsupportedRClass")
        end

        function testIndexedOpaqueRetainsClass(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "class_indexed_unknown.rds");
            value = readrds(file, PreserveUnsupported="opaque");
            info = rdatainfo(file);

            testCase.verifyTrue(value.Unsupported)
            testCase.verifyEqual(value.RClass, "chron")
            testCase.verifyFalse(info.Objects.Supported)
            testCase.verifyEqual(info.Objects.ConversionStatus, "unsupported")
        end

        function testSupportedInheritanceStaysWarningFree(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "tibble_like.rds");

            testCase.verifyWarningFree(@() readrds(file))
        end

        function testWorkspacePolicy(testCase)
            [value, metadata] = readrdata(fullfile(testCase.FixtureRoot, "rdata", "class_workspace.rda"), ...
                UnmappedClassAction="storage");

            testCase.verifyEqual(value{"numeric"}, [1; 2], AbsTol=0)
            testCase.verifyEqual([metadata.Objects.ConversionStatus], ["storage-only" "storage-only"])
        end

        function testWarningOnlyOncePerImportState(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "class_custom_mix.rds");
            options = struct(Limits=rdata.internal.defaultLimits(), TextType="string", IntegerType="double", ...
                PreserveUnsupported="error", AttachMetadata=false, UnmappedClassAction="warn");
            parsed = rdata.internal.parseRFile(file, options);
            options.State = parsed.State;
            value = rdata.internal.convertRObject(parsed.Object, options);

            testCase.verifyEqual(value{"first"}, [1; 2], AbsTol=0)
            testCase.verifyEqual(numel(parsed.State.UnmappedPaths), 3)
            testCase.verifyWarning(@() rdata.internal.emitClassWarnings(options), "rdata:UnmappedRClass")
            testCase.verifyWarningFree(@() rdata.internal.emitClassWarnings(options))
        end
    end
end

function message = captureWarning(action)
lastwarn("");
action();
[message, ~] = lastwarn;
message = string(message);
end
