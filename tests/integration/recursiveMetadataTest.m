classdef recursiveMetadataTest < matlab.unittest.TestCase
    %recursiveMetadataTest - Test source metadata trees and attachment

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateSyntheticFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Synthetic'})
        function testNestedMasksSurviveCollapsedValues(testCase)
            [value, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "metadata_tree.rds"), ...
                TextType="cellstr", MetadataDetail="full");
            outer = value{"outer"};
            child = metadata.Children(1).Metadata;

            testCase.verifyEqual(outer{"flag"}, [false; false])
            testCase.verifyEqual(outer{"text"}, {''; ''})
            testCase.verifyEqual(child.Children(1).Metadata.MissingMask, [false; true])
            testCase.verifyEqual(child.Children(2).Metadata.MissingMask, [false; true])
            testCase.verifyEqual(metadata.Children(2).Name, "empty")
            testCase.verifyEqual(metadata.Children(2).Metadata.RType, "NILSXP")
        end

        function testDimensionLabelsAndAttributeValues(testCase)
            [~, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "metadata_matrix.rds"), ...
                MetadataDetail="full");
            units = metadata.AttributeValues([metadata.AttributeValues.Name] == "units");
            source = metadata.AttributeValues([metadata.AttributeValues.Name] == "source");

            testCase.verifyEqual(metadata.DimNames{1}, ["UK"; "US"])
            testCase.verifyEqual(metadata.DimNames{2}, ["2Y"; "5Y"; "10Y"])
            testCase.verifyEqual(metadata.DimNameLabels, ["region"; "tenor"])
            testCase.verifyEqual(units.Value, "basis points")
            testCase.verifyEqual(source.Value{"revision"}, 2)
            testCase.verifyEqual(source.Metadata.Children(2).Metadata.MATLABType, "double")
            testCase.verifyEqual(metadata.MissingMask, logical([0 0 0; 1 0 0]))
            testCase.verifyEqual(metadata.NaNMask, logical([0 1 0; 0 0 0]))
        end

        function testPartialNamesRemainOrdered(testCase)
            [value, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "metadata_partial_names.rds"), ...
                MetadataDetail="full");

            testCase.verifyClass(value, "cell")
            testCase.verifyEqual([metadata.Children.Index], 1:3)
            testCase.verifyEqual(metadata.Children(1).Name, "x")
            testCase.verifyEqual(metadata.Children(2).Name, "")
            testCase.verifyTrue(ismissing(metadata.Children(3).Name))
            testCase.verifyEqual(metadata.Children(2).Metadata.MissingMask, [false; true])
        end

        function testListColumnMetadata(testCase)
            value = readrds(fullfile(testCase.FixtureRoot, "rds", "metadata_list_column.rds"), ...
                MetadataDetail="full");
            tree = value.Properties.UserData.RDataMetadata.ObjectMetadata;
            details = tree.Children(2).Metadata;

            testCase.verifyEqual(details.Children(1).Metadata.MissingMask, [false; true])
            testCase.verifyEqual(value.details{1}, [false; false])
        end

        function testNestedTableHasOwnTree(testCase)
            value = readrds(fullfile(testCase.FixtureRoot, "rds", "metadata_nested_table.rds"), ...
                MetadataDetail="full");
            nested = value{"table"};
            tree = nested.Properties.UserData.RDataMetadata.ObjectMetadata;

            testCase.verifyEqual(tree.RClass, "data.frame")
            testCase.verifyEqual(tree.Children(2).Metadata.MissingMask, [false; true])
        end

        function testNullRepeatedLabelsAndEmptyAttribute(testCase)
            [~, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "metadata_labels.rds"), ...
                MetadataDetail="full");
            empty = metadata.AttributeValues([metadata.AttributeValues.Name] == "empty_attribute");

            testCase.verifyEmpty(metadata.DimNames{1})
            testCase.verifyEqual(metadata.DimNames{2}, [""; ""])
            testCase.verifyEqual(empty.Metadata.RType, "INTSXP")
            testCase.verifyEmpty(empty.Value)
            testCase.verifyEqual(numel(empty), 1)
        end

        function testUnsupportedAttributeRemainsInert(testCase)
            [value, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "metadata_inert_attribute.rds"), ...
                MetadataDetail="full");
            pointer = metadata.AttributeValues([metadata.AttributeValues.Name] == "pointer");
            duplicate = metadata.AttributeValues([metadata.AttributeValues.Name] == "duplicate_list");
            frame = metadata.AttributeValues([metadata.AttributeValues.Name] == "duplicate_frame");

            testCase.verifyEqual(value(1), 1, AbsTol=0)
            testCase.verifyTrue(pointer.Value.Unsupported)
            testCase.verifyEqual(pointer.Metadata.ConversionStatus, "opaque")
            testCase.verifyEqual(duplicate.Value, {1; 2})
            testCase.verifyEqual([duplicate.Metadata.Children.Name], ["x" "x"])
            testCase.verifyTrue(frame.Value.Unsupported)
            testCase.verifyEqual(frame.Metadata.Children(2).Name, "x")
        end

        function testFullSecondOutputWithAttachmentOff(testCase)
            [value, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "metadata_nested_table.rds"), ...
                MetadataDetail="full", AttachMetadata=false);
            nested = value{"table"};

            testCase.verifyFalse(isprop(nested.Properties.CustomProperties, "RDataVariableMetadata"))
            testCase.verifyEqual(metadata.Children(1).Metadata.Children(2).Metadata.MissingMask, [false; true])
        end

        function testWorkspaceHeterogeneousNodes(testCase)
            [value, metadata] = readrdata(fullfile(testCase.FixtureRoot, "rdata", "metadata_workspace.rda"), ...
                MetadataDetail="full");
            names = [metadata.Objects.ObjectName];
            scalar = metadata.Objects(names == "scalar");

            testCase.verifyEqual(value{"scalar"}, 42)
            testCase.verifyEqual(scalar.MATLABType, "double")
            testCase.verifyTrue(ismember("Children", string(fieldnames(metadata.Objects))))
            testCase.verifyEqual(numel(metadata.Objects), 4)
        end

        function testUnicodeSourceName(testCase)
            [~, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "metadata_unicode.rds"), ...
                MetadataDetail="full");

            testCase.verifyEqual(metadata.Children(1).Name, "bad/" + string(char(163)))
        end

        function testTimetableKeepsSourceAndRowTimeMetadata(testCase)
            value = rdata2table(fullfile(testCase.FixtureRoot, "rds", "timetable_metadata.rds"), ...
                OutputType="timetable", MetadataDetail="full");
            source = value.Properties.UserData.RDataMetadata.ObjectMetadata;

            testCase.verifyEqual(source.Children(1).Name, "Time")
            testCase.verifyEqual(value.Properties.CustomProperties.RDataRowTimeMetadata.VariableName, "Time")
            testCase.verifyEqual(value.Properties.CustomProperties.RDataVariableMetadata.VariableName, "flag")
        end

        function testSummaryDoesNotAddRecursiveTree(testCase)
            [~, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "metadata_tree.rds"));

            testCase.verifyFalse(isfield(metadata, "Children"))
            testCase.verifyFalse(isfield(metadata, "AttributeValues"))
        end

        function testInertReferencesTerminate(testCase)
            [value, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", "parser_records_xdr_v3.rds"), ...
                MetadataDetail="full", PreserveUnsupported="opaque");
            alias = metadata.Children(6).Metadata;

            testCase.verifyTrue(alias.IsReference)
            testCase.verifyEmpty(alias.Children)
            testCase.verifyEqual(alias.Diagnostics.Code, "rdata:InertReference")
            testCase.verifyEqual(value{"after"}, 22)
        end

        function testOneOutputSkipsDetachedTree(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "metadata_matrix.rds");
            options = struct(Limits=rdata.internal.defaultLimits(), TextType="string", IntegerType="double", ...
                PreserveUnsupported="error", AttachMetadata=false, MetadataDetail="full");
            parsed = rdata.internal.parseRFile(file, options);
            options.State = parsed.State;
            value = rdata.internal.convertRObject(parsed.Object, options);

            testCase.verifySize(value, [2 3])
            testCase.verifyEqual(parsed.State.MetadataNodes, 0)
        end

        function testSecondOutputBuildsRequestedTree(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "metadata_matrix.rds");
            options = struct(Limits=rdata.internal.defaultLimits(), TextType="string", IntegerType="double", ...
                PreserveUnsupported="error", AttachMetadata=false, MetadataDetail="full");
            parsed = rdata.internal.parseRFile(file, options);
            options.State = parsed.State;
            [~, metadata] = rdata.internal.convertRObject(parsed.Object, options);

            testCase.verifyGreaterThan(parsed.State.MetadataNodes, 0)
            testCase.verifyEqual(metadata.DimNames{1}, ["UK"; "US"])
        end

        function testMetadataIsSourceSnapshot(testCase)
            value = readrds(fullfile(testCase.FixtureRoot, "rds", "metadata_snapshot.rds"), MetadataDetail="full");
            value.flag(:) = true;
            tree = value.Properties.UserData.RDataMetadata.ObjectMetadata;

            testCase.verifyEqual(tree.Children(2).Metadata.MissingMask, [false; true])
        end

        function testNestedInteger64FullMetadata(testCase)
            root = rdata.test.generatePackageFixtures(currentProject().RootFolder);
            [value, metadata] = readrds(fullfile(root, "rds", "integer64_nested_xdr_v3.rds"), ...
                MetadataDetail="full");
            child = metadata.Children(1).Metadata;

            testCase.verifyClass(value{"ids"}, "int64")
            testCase.verifyEqual(child.MATLABType, "int64")
            testCase.verifyEqual(child.MissingMask, [false(6, 1); true])
            testCase.verifyEmpty(child.NaNMask)
        end

        function testTableFullDetailWithAttachmentOff(testCase)
            value = rdata2table(fullfile(testCase.FixtureRoot, "rds", "metadata_snapshot.rds"), ...
                MetadataDetail="full", AttachMetadata=false);

            testCase.verifyFalse(isfield(value.Properties.UserData, "RDataMetadata"))
        end

        function testFullTreeRespectsBudget(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "metadata_tree.rds");
            options = struct(Limits=rdata.internal.defaultLimits(), TextType="string", IntegerType="double", ...
                PreserveUnsupported="error", AttachMetadata=false, MetadataDetail="full");
            parsed = rdata.internal.parseRFile(file, options);
            options.State = parsed.State;
            options.Limits.MaxEstimatedAllocationBytes = parsed.State.EstimatedAllocationBytes + 1000;

            testCase.verifyError(@() convertWithMetadata(parsed.Object, options), "rdata:AllocationLimitExceeded")
        end

        function testAttributeAbsenceAndNullDiffer(testCase)
            robj = struct(Attributes=struct(Name="present", Value=struct(Type="NILSXP", Value=[])));
            [presentValue, present] = rdata.internal.getAttribute(robj, "present");
            [absentValue, absent] = rdata.internal.getAttribute(robj, "absent");

            testCase.verifyTrue(present)
            testCase.verifyEqual(presentValue.Type, "NILSXP")
            testCase.verifyFalse(absent)
            testCase.verifyEmpty(absentValue)
        end

        function testAttributeTypeAndCardinalityChecked(testCase)
            robj = struct(Attributes=struct(Name="names", Value=struct(Type="STRSXP", Value=["a" "b"])));

            testCase.verifyError(@() rdata.internal.getAttribute(robj, "names", Type="INTSXP"), ...
                "rdata:InvalidAttribute")
            testCase.verifyError(@() rdata.internal.getAttribute(robj, "names", NumElements=1), ...
                "rdata:InvalidAttribute")
        end

        function testDuplicateRequestedAttributeRejected(testCase)
            attributes = struct(Name={"x", "x"}, Value={struct(Type="NILSXP", Value=[]), struct(Type="NILSXP", Value=[])});
            robj = struct(Attributes=attributes);

            testCase.verifyError(@() rdata.internal.getAttribute(robj, "x"), "rdata:InvalidAttribute")
        end
    end
end

function convertWithMetadata(robj, options)
[~, ~] = rdata.internal.convertRObject(robj, options);
end
