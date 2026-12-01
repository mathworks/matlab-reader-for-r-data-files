classdef convertInteger64Test < matlab.unittest.TestCase
    %convertInteger64Test - Test exact integers and source missingness

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        wireFormat = {"xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"}
        integerType = {"double", "int32"}
        unsupportedMode = {"error", "opaque", "raw"}
        invalidDimensions = struct(negative=[-1 2], missing=[NaN 2], fractional=[1.5 2], ...
            oversized=[100000001 1], mismatch=[2 2], zeroMismatch=[0 2])
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generatePackageFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Package', 'Integer64'})
        function testExactIntegers(testCase, wireFormat, integerType)
            file = fullfile(testCase.FixtureRoot, "rds", "integer64_exact_" + wireFormat + ".rds");
            [value, metadata] = readrds(file, IntegerType=integerType);
            oracle = integerOracle(fullfile(testCase.FixtureRoot, "oracle", "integer64_exact.tsv"));

            testCase.verifyClass(value, "int64")
            testCase.verifyEqual(value, exactIntegers())
            testCase.verifyEqual(string(value(1:6)), oracle.Value(1:6))
            testCase.verifyEqual(metadata.Missing, logical(oracle.Missing))
            testCase.verifyEqual(metadata.RType, "REALSXP")
            testCase.verifyEqual(metadata.MATLABType, "int64")
            testCase.verifyTrue(ismember("integer64", metadata.RClass))
        end

        function testNaNLikeIntegerBits(testCase, wireFormat)
            file = fullfile(testCase.FixtureRoot, "rds", "integer64_nan_bits_" + wireFormat + ".rds");
            [value, metadata] = readrds(file);
            expected = [bitshift(int64(2047), 52) + int64(1954); int64(-1); intmin("int64")];
            oracle = integerOracle(fullfile(testCase.FixtureRoot, "oracle", "integer64_nan_bits.tsv"));

            testCase.verifyEqual(value, expected)
            testCase.verifyEqual(string(value(1:2)), oracle.Value(1:2))
            testCase.verifyEqual(metadata.Missing, logical(oracle.Missing))
            testCase.verifyEmpty(metadata.NaNMask)
        end

        function testTableMasks(testCase, wireFormat)
            file = fullfile(testCase.FixtureRoot, "rds", "integer64_table_" + wireFormat + ".rds");
            value = readrds(file);
            column = value.Properties.CustomProperties.RDataVariableMetadata;
            row = column.VariableName == "id";

            testCase.verifyEqual(value.id, exactIntegers())
            testCase.verifyEqual(column.MissingMask{row}, [false(6, 1); true])
            testCase.verifyEqual(column.RType(row), "REALSXP")
            testCase.verifyEqual(column.MATLABType(row), "int64")
        end

        function testNestedMasks(testCase, wireFormat)
            file = fullfile(testCase.FixtureRoot, "rds", "integer64_nested_" + wireFormat + ".rds");
            [value, metadata] = readrds(file);
            options = struct(Limits=rdata.internal.defaultLimits());
            parsed = rdata.internal.parseRFile(file, options);
            nestedTable = value{"table"};
            column = nestedTable.Properties.CustomProperties.RDataVariableMetadata;

            testCase.verifyEqual(value{"ids"}, exactIntegers())
            testCase.verifyEqual(parsed.Object.Value{1}.Missing, [false(6, 1); true])
            testCase.verifyEqual(column.MissingMask{1}, [false(6, 1); true])
            testCase.verifyEmpty(metadata.MissingMask)
        end

        function testMatrixShapeAndNames(testCase, wireFormat)
            file = fullfile(testCase.FixtureRoot, "rds", "integer64_matrix_" + wireFormat + ".rds");
            [value, metadata] = readrds(file);

            testCase.verifyEqual(value, reshape([exactIntegers(); int64(12)], 2, 4))
            testCase.verifyEqual(metadata.Dimensions, [2 4])
            testCase.verifyEqual(metadata.Names, "entry" + string((1:8).'))
            testCase.verifyEqual(metadata.MissingMask, reshape([false(6, 1); true; false], 2, 4))
        end

        function testEmptyInteger64(testCase, wireFormat)
            file = fullfile(testCase.FixtureRoot, "rds", "integer64_empty_" + wireFormat + ".rds");
            [value, metadata] = readrds(file);

            testCase.verifyClass(value, "int64")
            testCase.verifySize(value, [0 1])
            testCase.verifyEmpty(metadata.Missing)
        end

        function testMalformedStorage(testCase, unsupportedMode)
            file = fullfile(testCase.FixtureRoot, "rds", "integer64_wrong_storage_xdr_v3.rds");

            testCase.verifyError(@() readrds(file, PreserveUnsupported=unsupportedMode), ...
                "rdata:InvalidClassPayload")
        end

        function testWorkspaceMasks(testCase)
            [value, metadata] = readrdata(fullfile(testCase.FixtureRoot, "rdata", "integer64_workspace.rda"));
            row = [metadata.Objects.ObjectName] == "ids";

            testCase.verifyEqual(value{"ids"}, exactIntegers())
            testCase.verifyEqual(metadata.Objects(row).Missing, [false(6, 1); true])
            testCase.verifyEqual(metadata.Objects(row).MATLABType, "int64")
        end

        function testRealMissingAndNaN(testCase, wireFormat)
            [value, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", ...
                "real_na_nan_" + wireFormat + ".rds"));
            oracle = readtable(fullfile(testCase.FixtureRoot, "oracle", "real_na_nan.tsv"), ...
                FileType="text", Delimiter="\t", ReadVariableNames=true);

            testCase.verifyEqual(metadata.Missing, logical(oracle.Missing))
            testCase.verifyEqual(metadata.NaNMask, logical(oracle.NaN))
            testCase.verifyEqual(typecast(value(5), "uint64"), bitshift(uint64(1), 63))
        end

        function testComplexComponentMasks(testCase, wireFormat)
            [~, metadata] = readrds(fullfile(testCase.FixtureRoot, "rds", ...
                "complex_na_parts_" + wireFormat + ".rds"));
            oracle = readtable(fullfile(testCase.FixtureRoot, "oracle", "complex_na_parts.tsv"), ...
                FileType="text", Delimiter="\t", ReadVariableNames=true);

            testCase.verifyEqual(metadata.RealMissingMask, logical(oracle.RealMissing))
            testCase.verifyEqual(metadata.ImagMissingMask, logical(oracle.ImagMissing))
            testCase.verifyEqual(metadata.RealNaNMask, logical(oracle.RealNaN))
            testCase.verifyEqual(metadata.ImagNaNMask, logical(oracle.ImagNaN))
            testCase.verifyEqual(metadata.Missing, logical(oracle.RealMissing | oracle.ImagMissing))
        end

        function testQuietAndSignedNaPayloads(testCase)
            exponent = bitshift(uint64(2047), 52);
            quiet = bitshift(uint64(1), 51);
            sign = bitshift(uint64(1), 63);
            payload = [exponent + uint64(1954), exponent + quiet + uint64(1954), ...
                sign + exponent + quiet + uint64(1954), exponent + quiet + uint64(1955), ...
                exponent, sign + exponent, sign];
            file = writeBitFixture(testCase, 14, payload, uint8.empty(1, 0));
            [~, metadata] = readrds(file);

            testCase.verifyEqual(metadata.Missing, [true(3, 1); false(4, 1)])
            testCase.verifyEqual(metadata.NaNMask, [false(3, 1); true; false(3, 1)])
        end

        function testMalformedInteger64Dimensions(testCase, unsupportedMode)
            attributes = classAttribute("integer64", dimensionAttribute([2 2]));
            file = writeBitFixture(testCase, 782, uint64([0 1]), attributes);

            testCase.verifyError(@() readrds(file, PreserveUnsupported=unsupportedMode), ...
                "rdata:InvalidDimensions")
        end

        function testDuplicateNumericClass(testCase, unsupportedMode)
            attributes = classAttribute("integer64", classAttribute("custom", word(254)));
            file = writeBitFixture(testCase, 782, uint64([0 1]), attributes);

            testCase.verifyError(@() readrds(file, PreserveUnsupported=unsupportedMode), ...
                "rdata:InvalidClassPayload")
        end

        function testWrongDimensionStorage(testCase)
            dimRecord = [word(1026), symbol("dim"), word(14), word(2), ...
                bitBytes(typecast([1 2], "uint64")), word(254)];
            attributes = classAttribute("integer64", dimRecord);
            file = writeBitFixture(testCase, 782, uint64([0 1]), attributes);

            testCase.verifyError(@() readrds(file), "rdata:InvalidDimensions")
        end

        function testCharacterClassRequired(testCase)
            attributes = [word(1026), symbol("class"), word(13), word(1), word(1), word(254)];
            file = writeBitFixture(testCase, 782, uint64([0 1]), attributes);

            testCase.verifyError(@() readrds(file), "rdata:InvalidClassPayload")
        end

        function testTabularApi(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "integer64_table_xdr_v3.rds");
            value = rdata2table(file, IntegerType="int32");

            testCase.verifyEqual(value.id, exactIntegers())
        end

        function testMetadataAttachmentCanBeDisabled(testCase)
            file = fullfile(testCase.FixtureRoot, "rds", "integer64_table_xdr_v3.rds");
            [value, metadata] = readrds(file, AttachMetadata=false);

            testCase.verifyEqual(value.id, exactIntegers())
            testCase.verifyFalse(isprop(value.Properties.CustomProperties, "RDataVariableMetadata"))
            testCase.verifyEqual(metadata.MATLABType, "table")
        end

        function testUnknownInteger64AltrepStaysOpaque(testCase)
            classInfo = [word(2), symbol("foreign_integer64"), word(2), symbol("foreign"), ...
                word(2), word(13), word(1), word(14), word(254)];
            state = [word(14), word(1), bitBytes(uint64(1))];
            file = writeRawFixture(testCase, [word(238), classInfo, state, classAttribute("integer64", word(254))]);
            value = readrds(file, PreserveUnsupported="opaque");

            testCase.verifyTrue(value.Unsupported)
            testCase.verifyEqual(value.RType, "ALTREP_SXP")
            testCase.verifyEqual(value.RClass, "integer64")
            testCase.verifyError(@() readrds(file), "rdata:UnsupportedAltrep")
        end

        function testDimensionGuard(testCase, invalidDimensions)
            limits = rdata.internal.defaultLimits();

            testCase.verifyError(@() rdata.internal.validateDimensions(invalidDimensions, 2, limits), ...
                "rdata:InvalidDimensions")
        end

        function testOneDimensionalShape(testCase)
            shape = rdata.internal.validateDimensions(2, 2, rdata.internal.defaultLimits());

            testCase.verifyEqual(shape, [2 1])
        end

        function testZeroSizedInteger64Matrix(testCase)
            file = writeBitFixture(testCase, 782, uint64.empty(0, 1), ...
                classAttribute("integer64", dimensionAttribute([0 3])));
            [value, metadata] = readrds(file);

            testCase.verifyClass(value, "int64")
            testCase.verifySize(value, [0 3])
            testCase.verifySize(metadata.MissingMask, [0 3])
        end
    end
end

function value = exactIntegers()
value = [int64(0); int64(1); int64(-1); bitshift(int64(1), 53) + int64(1); ...
    intmax("int64"); -intmax("int64"); intmin("int64")];
end

function oracle = integerOracle(file)
options = detectImportOptions(file, FileType="text", Delimiter="\t");
options = setvartype(options, "Value", "string");
oracle = readtable(file, options);
end

function file = writeBitFixture(testCase, info, payload, attributes)
file = writeRawFixture(testCase, [word(info), word(numel(payload)), bitBytes(payload), attributes]);
end

function file = writeRawFixture(testCase, payload)
file = string(tempname) + ".rds";
testCase.addTeardown(@() delete(file));
fileId = fopen(file, "wb");
assert(fileId >= 0, "Unable to create the temporary bit fixture.")
cleanup = onCleanup(@() fclose(fileId));
fwrite(fileId, [uint8('X'), uint8(10), word(3), word(263680), word(197888), word(0), payload], "uint8");
end

function bytes = classAttribute(name, tail)
bytes = [word(1026), symbol("class"), word(16), word(1), ...
    word(9), word(strlength(name)), uint8(char(name)), tail];
end

function bytes = dimensionAttribute(dimensions)
bytes = [word(1026), symbol("dim"), word(13), word(numel(dimensions)), ...
    word(dimensions(1)), word(dimensions(2)), word(254)];
end

function bytes = symbol(name)
bytes = [word(1), word(9), word(strlength(name)), uint8(char(name))];
end

function bytes = bitBytes(values)
bytes = reshape(typecast(values(:).', "uint8"), 8, []);
[~, ~, endian] = computer;
if endian == "L"
    bytes = flipud(bytes);
end
bytes = reshape(bytes, 1, []);
end

function bytes = word(value)
value = uint32(value);
bytes = uint8([bitshift(value, -24), bitand(bitshift(value, -16), 255), ...
    bitand(bitshift(value, -8), 255), bitand(value, 255)]);
end
