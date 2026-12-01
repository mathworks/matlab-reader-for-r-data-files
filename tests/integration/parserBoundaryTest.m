classdef parserBoundaryTest < matlab.unittest.TestCase
    %parserBoundaryTest - Test inert records and serialization boundaries

    % Copyright 2026 The MathWorks, Inc.

    properties
        FixtureRoot (1,1) string
    end

    properties (TestParameter)
        wireFormat = {"xdr_v2", "xdr_v3", "native_v2", "native_v3", ...
            "gzip_v2", "gzip_v3"}
        unsupportedMode = {"error", "opaque", "raw"}
        rejectedType = struct(unknown=200, bytecode=21, persistentHook=247, ...
            classReference=246, genericReference=245)
        badReference = struct(zero=0, negative=-1, absent=99)
        malformedRecord = struct( ...
            lockFlag=struct(Payload=[4, 2], Error="rdata:InvalidSexpType"), ...
            namespaceFlag=struct(Payload=[249, 1], Error="rdata:InvalidSexpType"), ...
            namespaceEmpty=struct(Payload=[249, 0, 0], Error="rdata:InvalidSexpType"), ...
            namespaceLength=struct(Payload=[249, 0, 100, 9], Error="rdata:UnexpectedEndOfFile"), ...
            environmentShape=struct(Payload=[4, 0, 242, 13, 1, 0, 254, 254], Error="rdata:InvalidSexpType"), ...
            emptyPrimitive=struct(Payload=[8, 0], Error="rdata:InvalidSexpType"), ...
            negativePrimitive=struct(Payload=[8, double(intmax('uint32'))], Error="rdata:InvalidLength"), ...
            closureFlag=struct(Payload=3, Error="rdata:InvalidSexpType"), ...
            incompleteSymbol=struct(Payload=[1, 511], Error="rdata:InvalidReference"))
        referenceBudget = struct( ...
            slots=struct(Field="MaxReferenceCount", Error="rdata:ReferenceLimitExceeded"), ...
            uses=struct(Field="MaxReferenceUses", Error="rdata:ReferenceUseLimitExceeded"))
    end

    methods (TestClassSetup)
        function prepareFixtures(testCase)
            testCase.FixtureRoot = rdata.test.generateSyntheticFixtures(currentProject().RootFolder);
        end
    end

    methods (Test, TestTags = {'Synthetic'})
        function testInertRecordsPreserveSiblings(testCase, wireFormat)
            file = fullfile(testCase.FixtureRoot, "rds", "parser_records_" + wireFormat + ".rds");
            value = readrds(file, PreserveUnsupported="opaque");

            testCase.verifyEqual(value{"before"}, 11)
            testCase.verifyEqual(value{"after"}, 22)
            closure = value{"closure"};
            testCase.verifyEqual(closure.RType, "CLOSXP")
            testCase.verifyTrue(closure.Unsupported)
            testCase.verifyTrue(ismember("label", closure.Metadata.Attributes.Name))
            pointer = value{"pointer"};
            alias = value{"pointer_again"};
            testCase.verifyEqual(pointer.RType, "EXTPTRSXP")
            testCase.verifyEqual(alias.Metadata.ReferenceIndex, pointer.Metadata.ReferenceIndex)
            testCase.verifyTrue(alias.Metadata.IsReference)
            testCase.verifyEqual(value{"namespace"}.RType, "NAMESPACESXP")
            testCase.verifyEqual(value{"package"}.RType, "PACKAGESXP")
            testCase.verifyEqual(value{"builtin"}.RType, "BUILTINSXP")
            testCase.verifyEqual(value{"special"}.RType, "SPECIALSXP")
            testCase.verifyEqual(value{"s4"}.RType, "OBJSXP")
        end

        function testCyclesRemainInert(testCase, wireFormat)
            file = fullfile(testCase.FixtureRoot, "rds", "parser_records_" + wireFormat + ".rds");
            value = readrds(file, PreserveUnsupported="raw");
            env = value{"env"};
            self = environmentBinding(env, "self");
            amount = environmentBinding(env, "amount");
            pending = environmentBinding(env, "pending");

            testCase.verifyEqual(env.Type, "ENVSXP")
            testCase.verifyTrue(self.IsReference)
            testCase.verifyEqual(self.ReferenceIndex, env.ReferenceIndex)
            testCase.verifyEqual(amount.Value, int32(42))
            testCase.verifyEqual(pending.Type, "PROMSXP")
            testCase.verifyEqual(value{"env_again"}.ReferenceIndex, env.ReferenceIndex)
            testCase.verifyEqual(value{"after"}, 22)
        end

        function testAttributedWorkspaceClosure(testCase)
            file = fullfile(testCase.FixtureRoot, "rdata", "parser_workspace.rda");
            value = readrdata(file, PreserveUnsupported="raw");
            closure = value{"closure"};

            testCase.verifyEqual(value{"before"}, 11)
            testCase.verifyEqual(value{"after"}, 22)
            testCase.verifyEqual(closure.Attributes(1).Name, "label")
            testCase.verifyEqual(closure.Attributes(1).Value.Value, "attributed closure")
        end

        function testInspectionConsumesDiagnosticRecords(testCase, wireFormat)
            file = fullfile(testCase.FixtureRoot, "rds", "parser_records_" + wireFormat + ".rds");
            info = rdatainfo(file);

            testCase.verifyEqual(info.FileType, "RDS")
            testCase.verifyEqual(info.Objects.RType, "VECSXP")
        end

        function testUnimplementedLayoutFailsInEveryMode(testCase, rejectedType, unsupportedMode)
            file = writeRecordFile(testCase, [word(19), word(2), ...
                word(rejectedType), word(13), word(1), word(99)]);

            testCase.verifyError(@() readrds(file, PreserveUnsupported=unsupportedMode), ...
                "rdata:UnsupportedSerializationType")
            testCase.verifyError(@() rdatainfo(file), "rdata:UnsupportedSerializationType")
        end

        function testInvalidReference(testCase, badReference)
            file = writeRecordFile(testCase, [word(255), word(typecast(int32(badReference), "uint32"))]);

            testCase.verifyError(@() readrds(file, PreserveUnsupported="opaque"), ...
                "rdata:InvalidReference")
        end

        function testTruncatedExternalPointer(testCase, unsupportedMode)
            file = writeRecordFile(testCase, [word(22), word(254)]);

            testCase.verifyError(@() readrds(file, PreserveUnsupported=unsupportedMode), ...
                "rdata:UnexpectedEndOfFile")
        end

        function testTruncatedEnvironment(testCase, unsupportedMode)
            file = writeRecordFile(testCase, [word(4), word(0), word(242)]);

            testCase.verifyError(@() readrds(file, PreserveUnsupported=unsupportedMode), ...
                "rdata:UnexpectedEndOfFile")
        end

        function testWeakReferenceRegistration(testCase)
            file = writeRecordFile(testCase, [word(19), word(2), word(23), word(511)]);
            value = readrds(file, PreserveUnsupported="opaque");

            testCase.verifyEqual(value{1}.RType, "WEAKREFSXP")
            testCase.verifyEqual(value{2}.Metadata.ReferenceIndex, value{1}.Metadata.ReferenceIndex)
        end

        function testSymbolRegistrationAfterPointer(testCase)
            file = writeRecordFile(testCase, [word(19), word(3), word(22), ...
                word(254), word(254), word(1), word(9), word(1), uint8('x'), word(767)]);
            value = readrds(file, PreserveUnsupported="raw");

            testCase.verifyEqual(value{2}.Value, "x")
            testCase.verifyEqual(value{3}.Value, "x")
            testCase.verifyEqual(value{3}.ReferenceIndex, 2)
        end

        function testInvalidSymbolPayload(testCase)
            file = writeRecordFile(testCase, [word(1), word(254)]);

            testCase.verifyError(@() readrds(file, PreserveUnsupported="opaque"), ...
                "rdata:InvalidSexpType")
        end

        function testMalformedRecord(testCase, malformedRecord)
            file = writeRecordFile(testCase, words(malformedRecord.Payload));

            testCase.verifyError(@() readrds(file, PreserveUnsupported="opaque"), malformedRecord.Error)
        end

        function testReferenceBudget(testCase, referenceBudget)
            file = writeRecordFile(testCase, [word(19), word(2), word(22), ...
                word(254), word(254), word(511)]);
            options = struct(Limits=rdata.internal.defaultLimits());
            options.Limits.(referenceBudget.Field) = 0;

            testCase.verifyError(@() rdata.internal.parseRFile(file, options), referenceBudget.Error)
        end

        function testExternalPointerSelfReference(testCase)
            file = writeRecordFile(testCase, [word(22), word(511), word(254)]);
            pointer = readrds(file, PreserveUnsupported="raw");

            testCase.verifyTrue(pointer.Value.Protected.IsReference)
            testCase.verifyEqual(pointer.Value.Protected.ReferenceIndex, pointer.ReferenceIndex)
        end

        function testCharacterAttributesConsumeCompleteRecord(testCase)
            file = writeRecordFile(testCase, [word(19), word(2), ...
                word(521), word(1), uint8('x'), word(254), word(13), word(1), word(22)]);
            value = readrds(file);

            testCase.verifyEqual(value{1}, "x")
            testCase.verifyEqual(value{2}, 22)
        end

        function testUnsupportedErrorReportsOriginalOffset(testCase)
            file = writeRecordFile(testCase, [word(19), word(1), word(200)]);
            failure = capturedFailure(@() readrds(file));

            testCase.verifyEqual(string(failure.identifier), "rdata:UnsupportedSerializationType")
            testCase.verifyTrue(contains(failure.message, "byte 27"))
            testCase.verifyTrue(contains(failure.message, "serialization version 3"))
        end

        function testPairlistDepthLimit(testCase)
            file = writeRecordFile(testCase, pairlistBytes(10));
            options = struct(Limits=rdata.internal.defaultLimits());
            options.Limits.MaxRecursionDepth = 8;

            testCase.verifyError(@() rdata.internal.parseRFile(file, options), ...
                "rdata:RecursionLimitExceeded")
        end

        function testPairlistWithinDepthLimit(testCase)
            file = writeRecordFile(testCase, pairlistBytes(7));
            options = struct(Limits=rdata.internal.defaultLimits());
            options.Limits.MaxRecursionDepth = 8;
            parsed = rdata.internal.parseRFile(file, options);

            testCase.verifyEqual(parsed.Object.Type, "LISTSXP")
        end

        function testInvalidReferenceRegistrationType(testCase)
            state = rdata.internal.ParseState;
            limits = rdata.internal.defaultLimits();

            testCase.verifyError(@() state.reserveReference("REALSXP", limits), "rdata:InvalidReference")
        end

        function testReferenceCompletionType(testCase)
            state = rdata.internal.ParseState;
            index = state.reserveReference("SYMSXP", rdata.internal.defaultLimits());

            testCase.verifyError(@() state.completeReference(index, struct(Type="ENVSXP")), ...
                "rdata:InvalidReference")
        end

        function testReferenceCannotCompleteTwice(testCase)
            state = rdata.internal.ParseState;
            index = state.reserveReference("SYMSXP", rdata.internal.defaultLimits());
            symbol = struct(Type="SYMSXP", Value="x");
            state.completeReference(index, symbol);

            testCase.verifyError(@() state.completeReference(index, symbol), "rdata:InvalidReference")
        end

        function testLegacyReferenceBudget(testCase)
            state = rdata.internal.ParseState;
            limits = rmfield(rdata.internal.defaultLimits(), ["MaxReferenceCount", "MaxReferenceUses"]);
            limits.MaxObjectCount = 0;

            testCase.verifyError(@() state.reserveReference("SYMSXP", limits), ...
                "rdata:ReferenceLimitExceeded")
        end

        function testPrimitiveNameBytes(testCase)
            file = writeRecordFile(testCase, [word(8), word(1), uint8(255)]);

            testCase.verifyError(@() readrds(file, PreserveUnsupported="opaque"), "rdata:InvalidSexpType")
        end

        function testPrimitiveStringBudget(testCase)
            file = writeRecordFile(testCase, [word(8), word(1), uint8('x')]);
            options = struct(Limits=rdata.internal.defaultLimits());
            options.Limits.MaxStringBytes = 0;

            testCase.verifyError(@() rdata.internal.parseRFile(file, options), "rdata:StringTooLarge")
        end
    end
end

function value = environmentBinding(env, name)
node = env.Value.Frame;
while node.Type == "LISTSXP"
    if node.Value.Tag.Value == name
        value = node.Value.Car;
        return
    end
    node = node.Value.Cdr;
end
error("rdata:TestBindingMissing", "Missing fixture binding '%s'.", name)
end

function file = writeRecordFile(testCase, payload)
file = string(tempname) + ".rds";
testCase.addTeardown(@() delete(file));
fileId = fopen(file, "wb");
assert(fileId >= 0, "Unable to create the temporary fixture.")
cleanup = onCleanup(@() fclose(fileId));
fwrite(fileId, [uint8('X'), uint8(10), word(3), word(263680), ...
    word(197888), word(0), payload], "uint8");
end

function bytes = word(value)
value = uint32(value);
bytes = uint8([bitshift(value, -24), bitand(bitshift(value, -16), 255), ...
    bitand(bitshift(value, -8), 255), bitand(value, 255)]);
end

function bytes = words(values)
bytes = zeros(1, 4*numel(values), "uint8");
for k = 1:numel(values)
    bytes(4*k - 3:4*k) = word(values(k));
end
end

function bytes = pairlistBytes(numNodes)
bytes = zeros(1, 16*numNodes + 4, "uint8");
for k = 1:numNodes
    bytes(16*k - 15:16*k) = [word(2), word(13), word(1), word(k)];
end
bytes(end - 3:end) = word(254);
end

function failure = capturedFailure(action)
try
    action();
catch failure
    return
end
error("rdata:TestExpectedFailure", "Fixture unexpectedly parsed successfully.")
end
