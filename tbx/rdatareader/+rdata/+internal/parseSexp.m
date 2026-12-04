function robj = parseSexp(reader, context)
%PARSESEXP Parse one serialized R object into an internal representation.

% Copyright 2026 The MathWorks, Inc.

import rdata.internal.RType

limits = context.Options.Limits;
if context.Depth > limits.MaxRecursionDepth
    error("rdata:RecursionLimitExceeded", ...
        "R serialization nesting exceeds the configured recursion limit.")
end

infoWord = reader.readUInt32();
info = decodeInfoWord(infoWord);
context.State.incrementObjectCount(limits);
childContext = context;
childContext.Depth = context.Depth + 1;

switch info.Type
    case {RType.NILSXP, RType.NILVALUE_SXP}
        robj = newRObject("NILSXP", [], info, emptyAttributes());
    case {RType.EMPTYENV_SXP, RType.BASEENV_SXP, ...
            RType.GLOBALENV_SXP, RType.MISSINGARG_SXP}
        robj = newRObject(RType(info.Type), [], info, emptyAttributes());
    case RType.SYMSXP
        robj = parseSymbol(reader, info, childContext);
    case RType.LISTSXP
        robj = parsePairlist(reader, info, childContext, "LISTSXP");
    case {RType.LANGSXP, RType.DOTSXP}
        robj = parsePairlist(reader, info, childContext, RType(info.Type));
    case RType.CHARSXP
        robj = parseCharSexp(reader, info, context);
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
    case {RType.ENVSXP, RType.PROMSXP, ...
            RType.SPECIALSXP, RType.BUILTINSXP, ...
            RType.BCODESXP, RType.EXTPTRSXP, ...
            RType.WEAKREFSXP, RType.OBJSXP}
        robj = parseKnownUnsupported(reader, info, childContext);
    otherwise
        robj = makeUnsupportedObject("SEXPTYPE_" + info.Type, info, emptyAttributes(), []);
end
end

function robj = parseSymbol(reader, info, context)
printName = rdata.internal.parseSexp(reader, context);
if printName.Type == "CHARSXP"
    value = printName.Value;
else
    value = "";
end
robj = newRObject("SYMSXP", value, info, emptyAttributes());
context.State.addReference(robj);
end

function robj = parseReference(reader, info, context)
index = double(bitshift(info.Raw, -8));
if index == 0
    index = double(reader.readInt32());
end
robj = context.State.getReference(index);
robj.IsReference = true;
robj.ReferenceIndex = index;
end

function robj = parseAltrep(reader, info, context)
classInfo = rdata.internal.parseSexp(reader, context);
state = rdata.internal.parseSexp(reader, context);
attributesObject = rdata.internal.parseSexp(reader, context);
[adapter, storageType] = baseAltrepType(classInfo, context.FileInfo.SerializationVersion);
attributes = attributesFromObject(attributesObject);
if ismember(adapter, ["compact_intseq", "compact_realseq"])
    robj = materializeCompactSequence(state, storageType, info, attributes, context.Options.Limits);
elseif ismember(adapter, ["wrap_integer", "wrap_real"])
    robj = materializeWrapper(state, storageType, info, attributes);
else
    robj = makeUnsupportedObject("ALTREP_SXP", info, emptyAttributes(), ...
        struct(ClassInfo=classInfo, State=state, AttributesObject=attributesObject));
end
end

function [adapter, storageType] = baseAltrepType(classInfo, version)
import rdata.internal.RType

items = cell(3, 1);
node = classInfo;
for k = 1:numel(items)
    if node.Type ~= "LISTSXP" || node.Value.Tag.Type ~= "NILSXP" || ~isempty(node.Attributes)
        error("rdata:InvalidAltrepInfo", "ALTREP identity must be an untagged three-item pairlist.")
    end
    items{k} = node.Value.Car;
    node = node.Value.Cdr;
end
if node.Type ~= "NILSXP" || version ~= 3
    error("rdata:InvalidAltrepInfo", "ALTREP identity boundary or serialization version is invalid.")
end
for k = 1:2
    if ~ismember(items{k}.Type, ["SYMSXP", "CHARSXP", "STRSXP"]) || ...
            ~isscalar(items{k}.Value) || ismissing(items{k}.Value) || strlength(string(items{k}.Value)) == 0
        error("rdata:InvalidAltrepInfo", "ALTREP class/package names must be nonempty scalars.")
    end
end
storage = items{3};
validStorageCodes = int32([RType.LGLSXP, RType.INTSXP, RType.REALSXP, ...
    RType.CPLXSXP, RType.STRSXP, RType.VECSXP, RType.RAWSXP]);
if storage.Type ~= "INTSXP" || ~isscalar(storage.Value) || any(storage.Missing) || ...
        ~ismember(storage.Value, validStorageCodes)
    error("rdata:InvalidAltrepInfo", "ALTREP storage must be one supported SEXPTYPE code.")
end
adapter = "unsupported";
storageType = "";
names = ["compact_intseq", "compact_realseq", "wrap_integer", "wrap_real"];
expectedTypes = [RType.INTSXP, RType.REALSXP, RType.INTSXP, RType.REALSXP];
expectedCodes = int32(expectedTypes);
className = string(items{1}.Value);
packageName = string(items{2}.Value);
index = find(names == className);
if packageName == "base" && ~isempty(index)
    expectedType = expectedTypes(index);
    if storage.Value ~= expectedCodes(index)
        error("rdata:InvalidAltrepInfo", "ALTREP class and registered storage disagree.")
    end
    adapter = className;
    storageType = string(expectedType);
end
end

function attributes = attributesFromObject(attributesObject)
if attributesObject.Type == "NILSXP"
    attributes = emptyAttributes();
else
    attributes = rdata.internal.attributesToEntries(attributesObject);
end
end

function robj = materializeCompactSequence(state, storageType, info, attributes, limits)
if state.Type ~= "REALSXP" || ~isa(state.Value, "double") || numel(state.Value) ~= 3 || ...
        ~isempty(state.Dimensions) || any(state.Missing) || any(~isfinite(state.Value))
    error("rdata:InvalidAltrepState", "Compact sequence state must be a finite count/start/step triple.")
end
count = state.Value(1);
first = state.Value(2);
step = state.Value(3);
if count < 0 || fix(count) ~= count || ~ismember(step, [-1 1])
    error("rdata:InvalidAltrepState", "Compact sequence count or step is invalid.")
end
if count > limits.MaxVectorElements
    error("rdata:VectorTooLarge", "R compact sequence exceeds the configured vector limit.")
end
last = first + max(0, count - 1)*step;
if ~isfinite(last) || (storageType == "INTSXP" && ...
        (fix(first) ~= first || first <= double(intmin("int32")) || last <= double(intmin("int32")) || ...
        first > double(intmax("int32")) || last > double(intmax("int32"))))
    error("rdata:InvalidAltrepState", "Compact sequence leaves its registered numeric range.")
end
value = first + (0:count - 1).'*step;
if storageType == "INTSXP"
    value = int32(value);
end
robj = newRObject(storageType, value, info, attributes);
robj.Missing = false(size(value));
robj = rdata.internal.applyKnownAttributes(robj);
end

function robj = materializeWrapper(state, storageType, info, attributes)
if state.Type ~= "LISTSXP" || state.Value.Tag.Type ~= "NILSXP" || ...
        state.Value.Cdr.Type ~= "INTSXP" || numel(state.Value.Cdr.Value) ~= 2
    error("rdata:InvalidAltrepState", "Base wrapper state requires a vector and two integer cache flags.")
end
cache = state.Value.Cdr.Value;
if ~ismember(cache(1), [intmin("int32") -2 -1 0 1 2]) || ...
        ~ismember(cache(2), [0 1]) || state.Value.Cdr.Missing(2)
    error("rdata:InvalidAltrepState", "Base wrapper cache flags are not recognized.")
end
wrapped = state.Value.Car;
if wrapped.Type ~= storageType
    error("rdata:InvalidAltrepState", "Base wrapper payload does not match its registered storage.")
end
robj = newRObject(storageType, wrapped.Value, info, attributes);
robj.Missing = wrapped.Missing;
robj = rdata.internal.applyKnownAttributes(robj);
end

function robj = parseClosure(reader, info, context)
environment = rdata.internal.parseSexp(reader, context);
formals = rdata.internal.parseSexp(reader, context);
body = rdata.internal.parseSexp(reader, context);
attributes = parseAttributes(reader, info, context);
value = struct(Environment=environment, Formals=formals, Body=body);
robj = makeUnsupportedObject("CLOSXP", info, attributes, value);
end

function [attributes, value, lengthValue] = parseVector(reader, info, context)
lengthValue = rdata.internal.readRLength(reader, context.Options.Limits);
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
robj = rdata.internal.applyKnownAttributes(robj);
end

function robj = parseKnownUnsupported(reader, info, context)

attributes = parseAttributes(reader, info, context);
robj = makeUnsupportedObject(rdata.internal.RType(info.Type), info, attributes, []);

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
robj = rdata.internal.applyKnownAttributes(robj);
end

function robj = parseCharSexp(reader, info, context)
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
    bytes = reader.readBytes(lengthValue);
    [value, encoding] = rdata.internal.decodeChar(bytes, info.Gp, context.FileInfo.NativeEncoding);
    isMissing = false;
end

robj = newRObject("CHARSXP", value, info, emptyAttributes());
robj.Missing = isMissing;
robj.Encoding = encoding;
robj.RawBytes = {bytes};
end

function robj = parseIntegerVector(reader, info, context)
import rdata.internal.RType

lengthValue = rdata.internal.readRLength(reader, context.Options.Limits);
value = reader.readInt32Array(lengthValue);
attributes = parseAttributes(reader, info, context);
robj = newRObject(RType(info.Type), value, info, attributes);
robj.Missing = value == intmin("int32");
robj = rdata.internal.applyKnownAttributes(robj);

end

function robj = parseRealVector(reader, info, context)
lengthValue = rdata.internal.readRLength(reader, context.Options.Limits);
rawBytes = reshape(reader.readBytes(8*lengthValue), 8, []);
attributes = parseAttributes(reader, info, context);
robj = newRObject("REALSXP", [], info, attributes);
robj = rdata.internal.applyKnownAttributes(robj);
bytes = rawBytes(:);
if any(robj.RClass == "integer64")
    % bit64 stores signed integer bit patterns in the REALSXP payload.
    value = typecast(bytes, "int64");
    if reader.Format == "XDR" && reader.HostEndian == "L"
        value = swapbytes(value);
    end
    robj.Missing = value == intmin("int64");
else
    value = typecast(bytes, "double");
    if reader.Format == "XDR" && reader.HostEndian == "L"
        value = swapbytes(value);
    end
    robj.Missing = isRNaReal(rawBytes, reader.Format, reader.HostEndian);
end
robj.Value = value(:);
end

function robj = parseComplexVector(reader, info, context)
lengthValue = rdata.internal.readRLength(reader, context.Options.Limits);
[parts, rawBytes] = reader.readDoubleArray(2*lengthValue);
parts = reshape(parts, 2, []);
missingParts = reshape(isRNaReal(rawBytes, reader.Format, reader.HostEndian), 2, []);
missing = any(missingParts, 1).';
attributes = parseAttributes(reader, info, context);
robj = newRObject("CPLXSXP", complex(parts(1, :).', parts(2, :).'), info, attributes);
robj.Missing = missing;
robj = rdata.internal.applyKnownAttributes(robj);
end

function robj = parseStringVector(reader, info, context)
lengthValue = rdata.internal.readRLength(reader, context.Options.Limits);
value = strings(lengthValue, 1);
missing = false(lengthValue, 1);
encoding = strings(lengthValue, 1);
rawBytes = cell(lengthValue, 1);
for k = 1:lengthValue
    charObject = rdata.internal.parseSexp(reader, context);
    if charObject.Type ~= "CHARSXP"
        error("rdata:InvalidSexpType", ...
            "R STRSXP element is not a CHARSXP at position %d.", k)
    end
    value(k) = charObject.Value;
    missing(k) = charObject.Missing;
    encoding(k) = charObject.Encoding;
    rawBytes{k} = charObject.RawBytes{1};
end
attributes = parseAttributes(reader, info, context);
robj = newRObject("STRSXP", value, info, attributes);
robj.Missing = missing;
robj.Encoding = encoding;
robj.RawBytes = rawBytes;
robj = rdata.internal.applyKnownAttributes(robj);
end

function robj = parseRawVector(reader, info, context)
lengthValue = rdata.internal.readRLength(reader, context.Options.Limits);
value = reader.readBytes(lengthValue).';
attributes = parseAttributes(reader, info, context);
robj = newRObject("RAWSXP", value, info, attributes);
robj.Missing = false(size(value));
robj = rdata.internal.applyKnownAttributes(robj);
end

function attributes = parseAttributes(reader, info, context)
if info.HasAttributes
    attributesObject = rdata.internal.parseSexp(reader, context);
    attributes = rdata.internal.attributesToEntries(attributesObject);
else
    attributes = emptyAttributes();
end
end

function tf = isRNaReal(rawBytes, format, hostEndian)
naBytes = uint8([127 240 0 0 0 0 7 162]);
if format == "native" && hostEndian == "L"
    naBytes = fliplr(naBytes);
end
tf = all(rawBytes == naBytes(:), 1).';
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
    Info=info, ...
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
