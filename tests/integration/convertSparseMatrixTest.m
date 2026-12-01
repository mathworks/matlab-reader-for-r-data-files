classdef convertSparseMatrixTest < matlab.unittest.TestCase
    %convertSparseMatrixTest - Check sparse mathematical values and source CSC

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        matrix = {"sparse_dgc", "sparse_special", "sparse_empty", "sparse_zero_rows", ...
            "sparse_zero_columns", "sparse_zero_size", "sparse_large"}
        wireFormat = {"xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"}
        malformed = {"sparse_bad_p", "sparse_bad_last", "sparse_duplicate_i", "sparse_descending_i", ...
            "sparse_negative_i", "sparse_outside_i", "sparse_missing_i", "sparse_bad_x", "sparse_bad_labels", ...
            "sparse_wrong_p_type", "sparse_bad_first", "sparse_wrong_package"}
        unsupportedMode = {"error", "opaque", "raw"}
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateSparseFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Package', 'Sparse'})
        function testStoredEntriesAndDimensionsMatchR(testCase, matrix, wireFormat)
            [value, metadata] = readrds(fixture(testCase, matrix, wireFormat), MetadataDetail="full");
            entries = oracle(testCase, matrix, "_entries");
            pointers = oracle(testCase, matrix, "_p");
            dimensions = oracle(testCase, matrix, "_dim");
            columns = oracleColumns(pointers.Pointer);
            positions = entries.RowIndex + 1 + (columns-1)*dimensions.Size(1);

            testCase.verifyTrue(issparse(value))
            testCase.verifyEqual(size(value), dimensions.Size.')
            testCase.verifyEqual(full(value(positions)), entries.Value, AbsTol=0)
            testCase.verifyEqual(metadata.Dimensions, dimensions.Size.')
            testCase.verifyEqual(metadata.Sparse.ColumnPointers, pointers.Pointer, AbsTol=0)
            testCase.verifyEqual(metadata.Sparse.RowIndices, entries.RowIndex, AbsTol=0)
            testCase.verifyEqual(metadata.Sparse.MissingMask, logical(entries.Missing))
            testCase.verifyEqual(metadata.Sparse.NaNMask, logical(entries.NaNMask))
            testCase.verifyEqual(metadata.MissingMask, logical(entries.Missing))
            testCase.verifyEqual(metadata.ConversionStatus, "native")
        end

        function testMalformedCscCannotReachSummingConstructor(testCase, malformed, unsupportedMode)
            testCase.verifyError(@() readrds(fixture(testCase, malformed), PreserveUnsupported=unsupportedMode), ...
                "rdata:InvalidSparseMatrix")
        end

        function testLabelsAndExplicitZeroStorage(testCase)
            [~, labels] = readrds(fixture(testCase, "sparse_dgc"), MetadataDetail="full");
            [value, metadata] = readrds(fixture(testCase, "sparse_special"), MetadataDetail="full");

            testCase.verifyEqual(labels.DimNames{1}, ["a"; "b"; "c"; "d"])
            testCase.verifyEqual(labels.DimNames{2}, ["x"; "y"; "z"])
            testCase.verifyEqual(metadata.Sparse.StoredEntryCount, 6)
            testCase.verifyEqual(metadata.Sparse.ExplicitZeroCount, 2)
            testCase.verifyEqual(nnz(value), 4)
            testCase.verifyEqual(metadata.NaNMask, [false; false; false; true; false; false])
        end

        function testLargeDimensionsDoNotProduceDenseMasks(testCase)
            [value, metadata] = readrds(fixture(testCase, "sparse_large"), MetadataDetail="full");
            valueInfo = whos("value");

            testCase.verifySize(value, [10000000 10])
            testCase.verifyEqual(nnz(value), 2)
            testCase.verifySize(metadata.MissingMask, [2 1])
            testCase.verifyLessThan(valueInfo.bytes, 1024^2)
            testCase.verifyEqual(full(value(10000000, 10)), 3, AbsTol=0)
        end

        function testSummaryDoesNotDuplicateStructuralArrays(testCase)
            [~, metadata] = readrds(fixture(testCase, "sparse_dgc"));

            testCase.verifyEqual(metadata.Sparse.Size, [4 3])
            testCase.verifyEqual(metadata.Sparse.StoredEntryCount, 3)
            testCase.verifyFalse(isfield(metadata.Sparse, "ColumnPointers"))
            testCase.verifyEqual(metadata.MissingMask, [false; true; false])
        end

        function testWorkspaceAndInspection(testCase)
            [value, metadata] = readrdata(fullfile(testCase.FixtureRoot, "rdata", "sparse_workspace.rda"));
            info = rdatainfo(fixture(testCase, "sparse_dgc"));

            testCase.verifyTrue(issparse(value{"matrix"}))
            testCase.verifyEqual(info.Objects.Size, "4x3")
            testCase.verifyTrue(info.Objects.Supported)
            testCase.verifyTrue(any(metadata.Objects.Missing))
            testCase.verifyEqual(info.Objects.ConversionStatus, "native")
        end

        function testOtherS4ClassesRemainOpaque(testCase)
            file = fixture(testCase, "sparse_unknown_s4");
            value = readrds(file, PreserveUnsupported="opaque", MetadataDetail="full");

            testCase.verifyTrue(value.Unsupported)
            testCase.verifyEqual(value.RClass, "ReaderFixtureS4")
            testCase.verifyError(@() readrds(fixture(testCase, "sparse_symmetric")), "rdata:UnsupportedRClass")
        end

        function testSparseDimensionBudget(testCase)
            testCase.verifyError(@() parseWithSparseLimit(fixture(testCase, "sparse_large")), "rdata:SparseTooLarge")
        end

        function testSparseScratchBudget(testCase)
            testCase.verifyError(@() convertWithScratchLimit(fixture(testCase, "sparse_dgc")), ...
                "rdata:AllocationLimitExceeded")
        end

        function testCachedFactorsRemainSourceMetadata(testCase)
            [value, metadata] = readrds(fixture(testCase, "sparse_cached"), MetadataDetail="full");

            testCase.verifyTrue(issparse(value))
            testCase.verifyTrue(metadata.Sparse.HasCachedFactors)
            testCase.verifyTrue(any([metadata.AttributeValues.Name] == "factors"))
            testCase.verifyEqual(full(value(1, 1)), 2, AbsTol=0)
        end

        function testNestedS4AndTableColumn(testCase)
            nested = readrds(fixture(testCase, "sparse_nested"));
            value = readrds(fixture(testCase, "sparse_table_column"), MetadataDetail="full");
            columns = value.Properties.CustomProperties.RDataVariableMetadata;

            testCase.verifyEqual(nested{"before"}, 11, AbsTol=0)
            testCase.verifyTrue(issparse(nested{"matrix"}))
            testCase.verifyEqual(nested{"after"}, 22, AbsTol=0)
            testCase.verifyTrue(issparse(value.matrix))
            testCase.verifySize(value.matrix, [4 3])
            testCase.verifyEqual(columns.MissingMask{2}, [false; true; false])
        end
    end
end

function file = fixture(testCase, id, wireFormat)
if nargin < 3
    wireFormat = "xdr_v3";
end
file = fullfile(testCase.FixtureRoot, "rds", id + "_" + wireFormat + ".rds");
end

function value = oracle(testCase, id, suffix)
value = readtable(fullfile(testCase.FixtureRoot, "oracle", id + suffix + ".tsv"), ...
    FileType="text", Delimiter="\t", ReadVariableNames=true, VariableNamingRule="preserve");
end

function columns = oracleColumns(pointers)
columns = zeros(0, 1);
if numel(pointers) > 1
    columns = repelem((1:numel(pointers)-1).', diff(pointers));
end
end

function parseWithSparseLimit(file)
limits = rdata.internal.defaultLimits();
limits.MaxSparseDimension = 1000;
rdata.internal.parseRFile(file, struct(Limits=limits));
end

function convertWithScratchLimit(file)
options = struct(Limits=rdata.internal.defaultLimits());
parsed = rdata.internal.parseRFile(file, options);
options.State = parsed.State;
options.Limits.MaxEstimatedAllocationBytes = parsed.State.EstimatedAllocationBytes + 256;
rdata.internal.convertRObject(parsed.Object, options);
end
