classdef parserResourceTest < matlab.unittest.TestCase
    %parserResourceTest - Check resource guards before allocations

    % Copyright 2026 The MathWorks, Inc.

    properties (TestParameter)
        invalidCount = {-1, NaN, Inf, 1.5, 1 + 1i}
        invalidOffset = {0, -1, NaN, Inf, 1.5, 9}
        claimedVector = struct(integer=13, logical=10, real=14, complex=15, ...
            list=19, strings=16, raw=24)
        invalidLimit = {-1, NaN, Inf, 1.5, 1 + 1i}
        logicalCode = {2, -1, 99}
        factorCode = {0, -1, 3}
    end

    methods (Test, TestTags = {'Synthetic'})
        function testInvalidReadCount(testCase, invalidCount)
            reader = rdata.internal.SerializationReader(uint8([1 2 3]), "XDR");

            testCase.verifyError(@() reader.readBytes(invalidCount), "rdata:InvalidLength")
        end

        function testInvalidCursor(testCase, invalidOffset)
            reader = rdata.internal.SerializationReader(uint8([1 2 3]), "XDR");
            reader.Position = invalidOffset;

            testCase.verifyError(@() reader.readBytes(1), "rdata:InvalidOffset")
        end

        function testClaimedLengthCheckedBeforeContainer(testCase, claimedVector)
            file = resourceFile(testCase, [word(claimedVector), word(1000000), word(254)]);
            state = rdata.internal.ParseState;
            options = struct(Limits=rdata.internal.defaultLimits(), State=state);

            testCase.verifyError(@() rdata.internal.parseRFile(file, options), "rdata:UnexpectedEndOfFile")
            testCase.verifyLessThan(state.EstimatedAllocationBytes, 10000)
        end

        function testLongLengthHighWordRejected(testCase)
            reader = rdata.internal.SerializationReader([word(intmax("uint32")), ...
                word(intmax("uint32")), word(1)], "XDR");

            testCase.verifyError(@() rdata.internal.readRLength(reader, rdata.internal.defaultLimits()), ...
                "rdata:VectorTooLarge")
        end

        function testLongLengthExact(testCase)
            reader = rdata.internal.SerializationReader([word(intmax("uint32")), word(0), word(2)], "XDR");
            actual = rdata.internal.readRLength(reader, rdata.internal.defaultLimits());

            testCase.verifyEqual(actual, 2)
        end

        function testAllocationBudgetStopsNestedObjects(testCase)
            payload = [word(19), word(20), repmat([word(13), word(1), word(42)], 1, 20)];
            file = resourceFile(testCase, payload);
            state = rdata.internal.ParseState;
            options = struct(Limits=rdata.internal.defaultLimits(), State=state);
            options.Limits.MaxEstimatedAllocationBytes = 5000;

            testCase.verifyError(@() rdata.internal.parseRFile(file, options), "rdata:AllocationLimitExceeded")
            testCase.verifyLessThanOrEqual(state.EstimatedAllocationBytes, 5000)
        end

        function testInvalidBudget(testCase, invalidLimit)
            options = struct(Limits=rdata.internal.defaultLimits());
            options.Limits.MaxVectorElements = invalidLimit;
            file = resourceFile(testCase, word(254));

            testCase.verifyError(@() rdata.internal.parseRFile(file, options), "rdata:InvalidLimit")
        end

        function testMalformedLogicalCode(testCase, logicalCode)
            file = resourceFile(testCase, [word(10), word(1), word(typecast(int32(logicalCode), "uint32"))]);

            testCase.verifyError(@() readrds(file), "rdata:InvalidLogicalValue")
        end

        function testUncompressedExpandedLimit(testCase)
            file = resourceFile(testCase, word(254));
            limits = rdata.internal.defaultLimits();
            limits.MaxDecompressedBytes = 4;

            testCase.verifyError(@() rdata.internal.parseRFileEnvelope(file, limits), ...
                "rdata:DecompressedDataTooLarge")
        end

        function testFactorCodesRejectCorruption(testCase, factorCode)
            attributes = [word(1026), symbol("class"), stringVector("factor"), ...
                word(1026), symbol("levels"), stringVector(["a" "b"]), word(254)];
            file = resourceFile(testCase, [word(781), word(1), ...
                word(typecast(int32(factorCode), "uint32")), attributes]);

            testCase.verifyError(@() readrds(file), "rdata:InvalidFactor")
        end

        function testOrdinaryArrayDimensionsChecked(testCase)
            attributes = [word(1026), symbol("dim"), word(13), word(2), word(2), word(3), word(254)];
            file = resourceFile(testCase, [word(526), word(4), doubleBytes(1:4), attributes]);

            testCase.verifyError(@() readrds(file), "rdata:InvalidDimensions")
        end

        function testSourceRankRetained(testCase)
            attributes = [word(1026), symbol("dim"), word(13), word(3), ...
                word(1), word(2), word(1), word(254)];
            file = resourceFile(testCase, [word(526), word(2), doubleBytes([1 2]), attributes]);
            [value, metadata] = readrds(file);

            testCase.verifyEqual(value, [1 2], AbsTol=0)
            testCase.verifyEqual(metadata.Dimensions, [1 2 1])
        end

        function testSparseDimensionsDoNotUseDenseProduct(testCase)
            dimensions = [100000000 100000000];
            actual = rdata.internal.validateSparseSize(dimensions, 1, rdata.internal.defaultLimits());

            testCase.verifyEqual(actual, dimensions)
        end

        function testSparseBudget(testCase)
            limits = rdata.internal.defaultLimits();
            limits.MaxSparseStoredElements = 2;

            testCase.verifyError(@() rdata.internal.validateSparseSize([4 3], 3, limits), ...
                "rdata:SparseTooLarge")
        end

        function testSparseMalformedDimensions(testCase)
            testCase.verifyError(@() rdata.internal.validateSparseSize([NaN 3], 1, ...
                rdata.internal.defaultLimits()), "rdata:InvalidDimensions")
        end

        function testSparseMalformedStoredCount(testCase)
            testCase.verifyError(@() rdata.internal.validateSparseSize([4 3], -1, ...
                rdata.internal.defaultLimits()), "rdata:InvalidLength")
        end

        function testMetadataBudgetBeforeConstruction(testCase)
            file = resourceFile(testCase, [word(13), word(1), word(42)]);
            options = struct(Limits=rdata.internal.defaultLimits());
            parsed = rdata.internal.parseRFile(file, options);
            options.State = parsed.State;
            options.Limits.MaxEstimatedAllocationBytes = parsed.State.EstimatedAllocationBytes + 1;

            testCase.verifyError(@() rdata.internal.makeMetadata(parsed.Object, parsed.FileInfo, "", options), ...
                "rdata:AllocationLimitExceeded")
        end

        function testConversionBudgetBeforeConstruction(testCase)
            file = resourceFile(testCase, [word(13), word(1), word(42)]);
            options = struct(Limits=rdata.internal.defaultLimits(), IntegerType="double");
            parsed = rdata.internal.parseRFile(file, options);
            options.State = parsed.State;
            options.Limits.MaxEstimatedAllocationBytes = parsed.State.EstimatedAllocationBytes + 1;

            testCase.verifyError(@() rdata.internal.convertRObject(parsed.Object, options), ...
                "rdata:AllocationLimitExceeded")
        end
    end
end

function file = resourceFile(testCase, payload)
file = string(tempname) + ".rds";
testCase.addTeardown(@() delete(file));
fileId = fopen(file, "wb");
assert(fileId >= 0, "Unable to create the resource fixture.")
cleanup = onCleanup(@() fclose(fileId));
fwrite(fileId, [uint8('X'), uint8(10), word(3), word(263680), word(197888), word(0), payload], "uint8");
end

function bytes = word(value)
value = uint32(value);
bytes = uint8([bitshift(value, -24), bitand(bitshift(value, -16), 255), ...
    bitand(bitshift(value, -8), 255), bitand(value, 255)]);
end

function bytes = symbol(name)
bytes = [word(1), word(9), word(strlength(name)), uint8(char(name))];
end

function bytes = stringVector(values)
parts = cell(1, numel(values));
for k = 1:numel(values)
    parts{k} = [word(9), word(strlength(values(k))), uint8(char(values(k)))];
end
bytes = [word(16), word(numel(values)), parts{:}];
end

function bytes = doubleBytes(values)
bytes = reshape(typecast(double(values), "uint8"), 8, []);
[~, ~, endian] = computer;
if endian == "L"
    bytes = flipud(bytes);
end
bytes = reshape(bytes, 1, []);
end
