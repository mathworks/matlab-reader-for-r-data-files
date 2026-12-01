function robj = parseSexp(reader, context)
%PARSESEXP Parse one serialized R object into an internal representation.

% Copyright 2026 The MathWorks, Inc.

import rdata.internal.RType

limits = context.Options.Limits;
if context.Depth > limits.MaxRecursionDepth
    error("rdata:RecursionLimitExceeded", ...
        "R serialization nesting exceeds the configured recursion limit.")
end

recordPosition = reader.Position;
infoWord = reader.readUInt32();
info = decodeInfoWord(infoWord);
info.BytePosition = recordPosition + context.StreamOffset;
context.State.incrementObjectCount(limits);
childContext = context;
childContext.Depth = context.Depth + 1;

switch info.Type
    case {RType.NILSXP, RType.NILVALUE_SXP}
        robj = newRObject("NILSXP", [], info, emptyAttributes());
    case {RType.EMPTYENV_SXP, RType.BASEENV_SXP, RType.BASENAMESPACE_SXP, ...
            RType.GLOBALENV_SXP, RType.MISSINGARG_SXP, RType.UNBOUNDVALUE_SXP}
        robj = makeUnsupportedObject(RType(info.Type), info, emptyAttributes(), []);
    case RType.SYMSXP
        robj = parseSymbol(reader, info, childContext);
    case RType.LISTSXP
        robj = parsePairlist(reader, info, childContext, "LISTSXP");
    case {RType.LANGSXP, RType.DOTSXP, RType.PROMSXP}
        robj = parsePairlist(reader, info, childContext, RType(info.Type));
    case RType.CHARSXP
        robj = parseCharSexp(reader, info, childContext);
    case {RType.LGLSXP, RType.INTSXP}
        robj = parseIntegerVector(reader, info, childContext);
    case RType.REALSXP
        robj = parseRealVector(reader, info, childContext);
    case RType.CPLXSXP
        robj = parseComplexVector(reader, info, childContext);
    case RType.STRSXP
        robj = parseStringVector(reader, info, childContext);
    case RType.VECSXP
        robj = parseVectorList(reader, info, childContext);
    case RType.RAWSXP
        robj = parseRawVector(reader, info, childContext);
    case RType.ALTREP_SXP
        robj = parseAltrep(reader, info, childContext);
    case RType.REFSXP
        robj = parseReference(reader, info, context);
    case RType.CLOSXP
        robj = parseClosure(reader, info, childContext);
    case RType.EXPRSXP
        robj = parseExpressionVector(reader, info, childContext);
    case RType.ENVSXP
        robj = parseEnvironment(reader, info, childContext);
    case {RType.PACKAGESXP, RType.NAMESPACESXP}
        robj = parseNamedEnvironment(reader, info, childContext);
    case RType.EXTPTRSXP
        robj = parseExternalPointer(reader, info, childContext);
    case RType.WEAKREFSXP
        index = context.State.reserveReference("WEAKREFSXP", limits);
        robj = makeUnsupportedObject("WEAKREFSXP", info, ...
            parseAttributes(reader, info, childContext), []);
        robj.ReferenceIndex = index;
        context.State.completeReference(index, robj)
    case {RType.SPECIALSXP, RType.BUILTINSXP}
        robj = parsePrimitive(reader, info, childContext);
    case RType.OBJSXP
        robj = makeUnsupportedObject("OBJSXP", info, ...
            parseAttributes(reader, info, childContext), []);
        if any(robj.RClass == "dgCMatrix")
            names = string({robj.Attributes.Name});
            dimIndex = find(names == "Dim");
            valueIndex = find(names == "x");
            if isscalar(dimIndex) && isscalar(valueIndex)
                robj.Dimensions = rdata.internal.validateSparseSize(robj.Attributes(dimIndex).Value.Value, ...
                    numel(robj.Attributes(valueIndex).Value.Value), limits);
                robj.Missing = robj.Attributes(valueIndex).Value.Missing;
                robj.NaNMask = robj.Attributes(valueIndex).Value.NaNMask;
            end
            robj.ParsingStatus = "data";
            robj.DiagnosticCode = "";
        end
    otherwise
        rejectLayout(info, context.FileInfo.SerializationVersion)
end
end

function robj = parseSymbol(reader, info, context)
index = context.State.reserveReference("SYMSXP", context.Options.Limits);
printName = rdata.internal.parseSexp(reader, context);
if printName.Type ~= "CHARSXP" || ismissing(printName.Value) || strlength(printName.Value) == 0
    error("rdata:InvalidSexpType", "R symbol print-name must be a nonmissing character record.")
end
robj = newRObject("SYMSXP", printName.Value, info, emptyAttributes());
robj.ReferenceIndex = index;
context.State.completeReference(index, robj)
end

function robj = parseReference(reader, info, context)
index = double(bitshift(info.Raw, -8));
if index == 0
    index = double(reader.readInt32());
end
[robj, type] = context.State.getReference(index, context.Options.Limits);
if isempty(robj)
    robj = makeUnsupportedObject(type, info, emptyAttributes(), struct(ReferenceId=index));
    robj.DiagnosticCode = "rdata:InertReference";
end
robj.IsReference = true;
robj.ReferenceIndex = index;
end

function robj = parseAltrep(reader, info, context)
classInfo = rdata.internal.parseSexp(reader, context);
state = rdata.internal.parseSexp(reader, context);
attributesObject = rdata.internal.parseSexp(reader, context);
[identity, adapter] = rdata.internal.altrepIdentity(classInfo, state.Type, context.FileInfo.SerializationVersion);
attributes = attributesFromObject(attributesObject);
if ismember(adapter, ["compact_intseq", "compact_realseq"])
    [value, type] = rdata.internal.materializeCompactSequence(state, identity, context.Options.Limits, context.State);
    robj = newRObject(type, value, info, attributes);
    robj.Missing = false(size(value));
    if type == "REALSXP"
        robj.NaNMask = false(size(value));
    end
    identity.StateSummary = state.Value;
    robj = rdata.internal.applyKnownAttributes(robj, context.Options.Limits);
elseif ismember(adapter, ["wrap_integer", "wrap_real"])
    robj = materializeWrapper(state, identity, info, attributes, context);
    identity.StateSummary = state.Value.Cdr.Value;
else
    robj = makeUnsupportedObject("ALTREP_SXP", info, attributes, ...
        struct(ClassInfo=classInfo, State=state, AttributesObject=attributesObject));
end
robj.Altrep = identity;
end

function attributes = attributesFromObject(attributesObject)
if attributesObject.Type == "NILSXP"
    attributes = emptyAttributes();
else
    attributes = rdata.internal.attributesToEntries(attributesObject);
end
end

function robj = materializeWrapper(state, identity, info, attributes, context)
if state.Type ~= "LISTSXP" || state.Value.Tag.Type ~= "NILSXP" || ...
        state.Value.Cdr.Type ~= "INTSXP" || numel(state.Value.Cdr.Value) ~= 2
    error("rdata:InvalidAltrepState", "The base wrapper state must contain a vector and two integer cache flags.")
end
wrapped = state.Value.Car;
cache = state.Value.Cdr.Value;
if ~ismember(cache(1), [intmin("int32") -2 -1 0 1 2]) || ...
        ~ismember(cache(2), [0 1]) || state.Value.Cdr.Missing(2)
    error("rdata:InvalidAltrepState", "The base wrapper cache flags are not recognized.")
end
classes = strings(0, 1);
classIndex = find(string({attributes.Name}) == "class");
if isscalar(classIndex) && attributes(classIndex).Value.Type == "STRSXP"
    classes = attributes(classIndex).Value.Value;
end
if wrapped.Type == "ALTREP_SXP" || ...
        (any(classes == "integer64") && ~isa(wrapped.Value, "int64"))
    robj = makeUnsupportedObject("ALTREP_SXP", info, attributes, state);
    return
end
if wrapped.Type ~= identity.BaseType
    error("rdata:InvalidAltrepState", "The base wrapper payload does not match its registered storage type.")
end
robj = wrapped;
robj.Info = info;
robj.Attributes = attributes;
robj.RClass = strings(0, 1);
robj.Names = strings(0, 1);
robj.Dimensions = [];
robj = rdata.internal.applyKnownAttributes(robj, context.Options.Limits);
end

function robj = parseClosure(reader, info, context)
if ~info.HasTag
    error("rdata:InvalidSexpType", "R closure record is missing its environment tag flag.")
end
attributes = parseAttributes(reader, info, context);
environment = rdata.internal.parseSexp(reader, context);
formals = rdata.internal.parseSexp(reader, context);
body = rdata.internal.parseSexp(reader, context);
value = struct(Environment=environment, Formals=formals, Body=body);
robj = makeUnsupportedObject("CLOSXP", info, attributes, value);
end

function [attributes, value, lengthValue] = parseVector(reader, info, context)
lengthValue = rdata.internal.readRLength(reader, context.Options.Limits);
reader.requireElements(lengthValue, 4);
context.State.reserveAllocation(8*lengthValue, context.Options.Limits)
value = cell(lengthValue, 1);
for k = 1:lengthValue
    value{k} = rdata.internal.parseSexp(reader, context);
end
attributes = parseAttributes(reader, info, context);
end

function robj = parseExpressionVector(reader, info, context)
[attributes, value] = parseVector(reader, info, context);
robj = makeUnsupportedObject("EXPRSXP", info, attributes, value);
end

function robj = parseVectorList(reader, info, context)
[attributes, value, lengthValue] = parseVector(reader, info, context);
robj = newRObject("VECSXP", value, info, attributes);
robj.Missing = false(lengthValue, 1);
robj = rdata.internal.applyKnownAttributes(robj, context.Options.Limits);
end

function robj = parseExternalPointer(reader, info, context)
%parseExternalPointer - Consume pointer fields without restoring an address
index = context.State.reserveReference("EXTPTRSXP", context.Options.Limits);
protected = rdata.internal.parseSexp(reader, context);
tag = rdata.internal.parseSexp(reader, context);
attributes = parseAttributes(reader, info, context);
robj = makeUnsupportedObject("EXTPTRSXP", info, attributes, ...
    struct(Protected=protected, Tag=tag));
robj.ReferenceIndex = index;
context.State.completeReference(index, robj)
end

function robj = parseEnvironment(reader, info, context)
%parseEnvironment - Parse an inert environment with cycle-safe references
locked = reader.readInt32();
if locked ~= 0 && locked ~= 1
    error("rdata:InvalidSexpType", "R environment lock flag must be zero or one.")
end
index = context.State.reserveReference("ENVSXP", context.Options.Limits);
enclosure = rdata.internal.parseSexp(reader, context);
frame = rdata.internal.parseSexp(reader, context);
hashTable = rdata.internal.parseSexp(reader, context);
attributesObject = rdata.internal.parseSexp(reader, context);
environmentTypes = ["ENVSXP", "NILSXP", "BASEENV_SXP", "EMPTYENV_SXP", ...
    "GLOBALENV_SXP", "BASENAMESPACE_SXP", "NAMESPACESXP", "PACKAGESXP"];
if ~ismember(enclosure.Type, environmentTypes) || ...
        ~ismember(frame.Type, ["NILSXP", "LISTSXP"]) || ...
        ~ismember(hashTable.Type, ["NILSXP", "VECSXP"])
    error("rdata:InvalidSexpType", "R environment has an invalid enclosure, frame, or hash table.")
end
value = struct(Locked=logical(locked), Enclosure=enclosure, Frame=frame, HashTable=hashTable);
robj = makeUnsupportedObject("ENVSXP", info, attributesFromObject(attributesObject), value);
robj.ReferenceIndex = index;
context.State.completeReference(index, robj)
end

function robj = parseNamedEnvironment(reader, info, context)
%parseNamedEnvironment - Read package or namespace names without loading
type = string(rdata.internal.RType(info.Type));
index = context.State.reserveReference(type, context.Options.Limits);
if reader.readInt32() ~= 0
    error("rdata:InvalidSexpType", "R package/namespace name record has an invalid reserved word.")
end
numNames = rdata.internal.readRLength(reader, context.Options.Limits);
reader.requireElements(numNames, 4);
context.State.reserveAllocation(32*numNames, context.Options.Limits)
names = strings(numNames, 1);
for k = 1:numNames
    name = rdata.internal.parseSexp(reader, context);
    if name.Type ~= "CHARSXP" || ismissing(name.Value) || strlength(name.Value) == 0
        error("rdata:InvalidSexpType", "R package/namespace name must be a nonmissing character record.")
    end
    names(k) = name.Value;
end
if numNames == 0
    error("rdata:InvalidSexpType", "R package/namespace name record is empty.")
end
robj = makeUnsupportedObject(type, info, emptyAttributes(), names);
robj.ReferenceIndex = index;
context.State.completeReference(index, robj)
end

function robj = parsePrimitive(reader, info, context)
%parsePrimitive - Read an inert builtin or special function name
numBytes = double(reader.readInt32());
if numBytes < 0
    error("rdata:InvalidLength", "R primitive name length is negative.")
end
if numBytes > context.Options.Limits.MaxStringBytes
    error("rdata:StringTooLarge", "R primitive name exceeds the configured string limit.")
end
reader.requireElements(numBytes, 1);
context.State.reserveAllocation(2*numBytes, context.Options.Limits)
bytes = reader.readBytes(numBytes);
if isempty(bytes) || any(bytes < 32 | bytes > 126)
    error("rdata:InvalidSexpType", "R primitive name must be nonempty ASCII text.")
end
name = string(native2unicode(bytes, "US-ASCII"));
robj = makeUnsupportedObject(rdata.internal.RType(info.Type), info, ...
    parseAttributes(reader, info, context), name);
end

function robj = parsePairlist(reader, info, context, type)
attributes = parseAttributes(reader, info, context);
if info.HasTag
    tag = rdata.internal.parseSexp(reader, context);
else
    tag = newRObject("NILSXP", [], info, emptyAttributes());
end

car = rdata.internal.parseSexp(reader, context);
cdr = rdata.internal.parseSexp(reader, context);
value = struct(Tag=tag, Car=car, Cdr=cdr);
robj = newRObject(type, value, info, attributes);
robj = rdata.internal.applyKnownAttributes(robj, context.Options.Limits);
if type ~= "LISTSXP"
    robj.ParsingStatus = "diagnostic";
    robj.DiagnosticCode = "rdata:UnsupportedRType";
end
end

function robj = parseCharSexp(reader, info, context)
[value, isMissing, encoding, bytes, attributes] = parseCharFields(reader, info, context);
robj = newRObject("CHARSXP", value, info, attributes);
robj.Missing = isMissing;
robj.Encoding = encoding;
robj.RawBytes = {bytes};
end

function [value, isMissing, encoding, bytes, attributes] = parseCharFields(reader, info, context)
limits = context.Options.Limits;
lengthValue = double(reader.readInt32());
if lengthValue == -1
    % CHARSXP length -1 is R's NA_STRING sentinel, not an empty string.
    value = string(missing);
    isMissing = true;
    encoding = "";
    bytes = uint8.empty(1, 0);
elseif lengthValue < -1
    error("rdata:InvalidLength", "R CHARSXP contains an invalid negative length.")
else
    if lengthValue > limits.MaxStringBytes
        error("rdata:StringTooLarge", ...
            "R character element length %g exceeds the configured importer limit.", lengthValue)
    end
    reader.requireElements(lengthValue, 1);
    context.State.reserveAllocation(4*lengthValue, limits)
    bytes = reader.readBytes(lengthValue);
    [value, encoding] = rdata.internal.decodeChar(bytes, info.Gp, context.FileInfo.NativeEncoding);
    isMissing = false;
end

attributes = parseAttributes(reader, info, context);
end

function robj = parseIntegerVector(reader, info, context)
import rdata.internal.RType

lengthValue = rdata.internal.readRLength(reader, context.Options.Limits);
reader.requireElements(lengthValue, 4);
context.State.reserveAllocation(5*lengthValue, context.Options.Limits)
value = reader.readInt32Array(lengthValue);
if info.Type == RType.LGLSXP && any(value ~= 0 & value ~= 1 & value ~= intmin("int32"))
    error("rdata:InvalidLogicalValue", "R logical storage must contain zero, one, or the NA sentinel.")
end
attributes = parseAttributes(reader, info, context);
robj = newRObject(RType(info.Type), value, info, attributes);
robj.Missing = value == intmin("int32");
robj = rdata.internal.applyKnownAttributes(robj, context.Options.Limits);

end

function robj = parseRealVector(reader, info, context)
lengthValue = rdata.internal.readRLength(reader, context.Options.Limits);
reader.requireElements(lengthValue, 8);
context.State.reserveAllocation(18*lengthValue, context.Options.Limits)
words = reader.readUInt64Array(lengthValue);
attributes = parseAttributes(reader, info, context);
validateNumericClass(attributes)
classEntry = find(string({attributes.Name}) == "class");
if ~isempty(classEntry) && any(attributes(classEntry).Value.Value == "integer64")
    value = reshape(typecast(words, "int64"), [], 1);
    robj = newRObject("REALSXP", value, info, attributes);
    robj.Missing = robj.Value == intmin("int64");
else
    value = reshape(typecast(words, "double"), [], 1);
    robj = newRObject("REALSXP", value, info, attributes);
    [robj.Missing, robj.NaNMask] = realMasks(words);
end
robj = rdata.internal.applyKnownAttributes(robj, context.Options.Limits);
end

function robj = parseComplexVector(reader, info, context)
lengthValue = rdata.internal.readRLength(reader, context.Options.Limits);
reader.requireElements(lengthValue, 16);
context.State.reserveAllocation(40*lengthValue, context.Options.Limits)
words = reader.readUInt64Array(2*lengthValue);
parts = reshape(typecast(words, "double"), [], 1);
parts = reshape(parts, 2, []);
[missingParts, nanParts] = realMasks(words);
missingParts = reshape(missingParts, 2, []);
nanParts = reshape(nanParts, 2, []);
missing = any(missingParts, 1).';
attributes = parseAttributes(reader, info, context);
robj = newRObject("CPLXSXP", complex(parts(1, :).', parts(2, :).'), info, attributes);
robj.Missing = missing;
robj.NaNMask = any(nanParts, 1).';
robj.RealMissingMask = missingParts(1, :).';
robj.ImagMissingMask = missingParts(2, :).';
robj.RealNaNMask = nanParts(1, :).';
robj.ImagNaNMask = nanParts(2, :).';
robj = rdata.internal.applyKnownAttributes(robj, context.Options.Limits);
end

function robj = parseStringVector(reader, info, context)
lengthValue = rdata.internal.readRLength(reader, context.Options.Limits);
reader.requireElements(lengthValue, 4);
context.State.reserveAllocation(56*lengthValue, context.Options.Limits)
value = strings(lengthValue, 1);
missing = false(lengthValue, 1);
encoding = strings(lengthValue, 1);
rawBytes = cell(lengthValue, 1);
for k = 1:lengthValue
    [value(k), missing(k), encoding(k), rawBytes{k}] = parseStringElement(reader, context, k);
end
attributes = parseAttributes(reader, info, context);
robj = newRObject("STRSXP", value, info, attributes);
robj.Missing = missing;
robj.Encoding = encoding;
robj.RawBytes = rawBytes;
robj = rdata.internal.applyKnownAttributes(robj, context.Options.Limits);
end

function [value, missing, encoding, bytes] = parseStringElement(reader, context, index)
position = reader.Position;
info = decodeInfoWord(reader.readUInt32());
if info.Type ~= uint32(rdata.internal.RType.CHARSXP)
    % Let the complete general parser retain unknown-layout/error behavior.
    reader.Position = position;
    rdata.internal.parseSexp(reader, context);
    error("rdata:InvalidSexpType", "R STRSXP element is not a CHARSXP at position %d.", index)
end
if context.Depth > context.Options.Limits.MaxRecursionDepth
    error("rdata:RecursionLimitExceeded", "R serialization nesting exceeds the configured recursion limit.")
end
info.BytePosition = position + context.StreamOffset;
context.State.incrementObjectCount(context.Options.Limits)
context.Depth = context.Depth + 1;
[value, missing, encoding, bytes] = parseCharFields(reader, info, context);
end

function robj = parseRawVector(reader, info, context)
lengthValue = rdata.internal.readRLength(reader, context.Options.Limits);
reader.requireElements(lengthValue, 1);
context.State.reserveAllocation(lengthValue, context.Options.Limits)
value = reader.readBytes(lengthValue).';
attributes = parseAttributes(reader, info, context);
robj = newRObject("RAWSXP", value, info, attributes);
robj.Missing = false(size(value));
robj = rdata.internal.applyKnownAttributes(robj, context.Options.Limits);
end

function attributes = parseAttributes(reader, info, context)
if info.HasAttributes
    attributesObject = rdata.internal.parseSexp(reader, context);
    attributes = rdata.internal.attributesToEntries(attributesObject);
else
    attributes = emptyAttributes();
end
end

function [missingMask, nanMask] = realMasks(words)
%realMasks - Classify R NA and other NaNs from original IEEE words
exponentMask = bitshift(uint64(2047), 52);
fractionMask = bitshift(uint64(1), 52) - uint64(1);
isNan = bitand(words, exponentMask) == exponentMask & bitand(words, fractionMask) ~= 0;
missingMask = isNan & bitand(words, uint64(intmax("uint32"))) == uint64(1954);
nanMask = isNan & ~missingMask;
end

function validateNumericClass(attributes)
%validateNumericClass - Reject ambiguous or malformed class attributes
indices = find(string({attributes.Name}) == "class");
if numel(indices) > 1
    error("rdata:InvalidClassPayload", "R numeric data has duplicate class attributes.")
end
if ~isempty(indices)
    entry = attributes(indices).Value;
    if entry.Type ~= "STRSXP" || isempty(entry.Value) || ...
            any(ismissing(entry.Value) | strlength(entry.Value) == 0)
        error("rdata:InvalidClassPayload", "R numeric class attribute must contain nonmissing class names.")
    end
end
end

function robj = newRObject(type, value, info, attributes)
robj = struct( ...
    Type=string(type), ...
    Value={value}, ...
    Attributes={attributes}, ...
    RClass=strings(0, 1), ...
    Names=strings(0, 1), ...
    Dimensions=[], ...
    Encoding=strings(0, 1), ...
    RawBytes={cell(0, 1)}, ...
    Missing=[], ...
    NaNMask=[], ...
    RealMissingMask=[], ...
    ImagMissingMask=[], ...
    RealNaNMask=[], ...
    ImagNaNMask=[], ...
    Info=info, ...
    ParsingStatus="data", ...
    DiagnosticCode="", ...
    IsObject=info.IsObject, ...
    IsReference=false, ...
    ReferenceIndex=[]);
end

function attributes = emptyAttributes()
attributes = struct(Name=cell(0, 1), Value=cell(0, 1));
end

function robj = makeUnsupportedObject(type, info, attributes, value)
robj = newRObject(type, value, info, attributes);
robj = rdata.internal.applyKnownAttributes(robj);
robj.ParsingStatus = "diagnostic";
robj.DiagnosticCode = "rdata:UnsupportedRType";
if robj.Type == "ALTREP_SXP"
    robj.DiagnosticCode = "rdata:UnsupportedAltrep";
end
end

function rejectLayout(info, version)
%rejectLayout - Fail at the original position of an unimplemented layout
types = enumeration("rdata.internal.RType");
if any(uint32(types) == info.Type)
    name = string(rdata.internal.RType(info.Type));
else
    name = "SEXPTYPE_" + info.Type;
end
error("rdata:UnsupportedSerializationType", ...
    "Unsupported R serialization layout %s (type %d) at byte %d, serialization version %d.", ...
    name, info.Type, info.BytePosition, version)
end

function info = decodeInfoWord(infoWord)
%DECODEINFOWORD Decode the serialized R SEXP info word.
%   Low 8 bits hold the SEXPTYPE. The next bits mark object, attributes,
%   and tag presence. Bits 12-27 carry gp flags such as CHARSXP encoding.

% Copyright 2026 The MathWorks, Inc.

infoWord = uint32(infoWord);
info = struct( ...
    Raw=infoWord, ...
    Type=bitand(infoWord, uint32(255)), ...
    IsObject=bitand(infoWord, uint32(256)) ~= 0, ...
    HasAttributes=bitand(infoWord, uint32(512)) ~= 0, ...
    HasTag=bitand(infoWord, uint32(1024)) ~= 0, ...
    Gp=bitand(bitshift(infoWord, -12), uint32(65535)));
end
