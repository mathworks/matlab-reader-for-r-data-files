function metadata = makeMetadata(robj, fileInfo, objectName, options, details)
%makeMetadata - Build a source metadata node from converted children
%   METADATA = makeMetadata(ROBJ,FILEINFO,NAME,OPTIONS) records source
%   fields. Full detail converts attribute values and retains child nodes.

% Copyright 2026 The MathWorks, Inc.

if nargin < 4
    options = struct();
end
if nargin < 5
    details = struct();
end
if isfield(details, "Classification") && details.Classification.Adapter == "posixlt"
    robj.Missing = details.Classification.MissingMask;
end
if isfield(options, "State")
    maskFields = ["Missing", "NaNMask", "RealMissingMask", "ImagMissingMask", "RealNaNMask", "ImagNaNMask"];
    maskCount = 0;
    for k = 1:numel(maskFields)
        maskCount = maskCount + numel(getFieldOrDefault(robj, maskFields(k), []));
    end
    options.State.reserveAllocation(16384 + 8*maskCount + 64*numel(robj.Attributes), options.Limits)
    options.State.recordMetadataNode()
end
missingMask = robj.Missing;
maskDimensions = robj.Dimensions;
if robj.Type == "OBJSXP"
    % Sparse source masks follow stored entries, never the dense shape.
    maskDimensions = [];
end
if robj.Type == "VECSXP"
    missingMask = [];
end
if isfield(details, "Classification") && details.Classification.Adapter == "posixlt"
    robj.Missing = details.Classification.MissingMask;
    missingMask = robj.Missing;
end
metadata = struct( ...
    Filename=getFieldOrDefault(fileInfo, "Filename", ""), ...
    FileType=getFieldOrDefault(fileInfo, "FileType", ""), ...
    Compression=getFieldOrDefault(fileInfo, "Compression", ""), ...
    SerializationFormat=getFieldOrDefault(fileInfo, "SerializationFormat", ""), ...
    SerializationVersion=getFieldOrDefault(fileInfo, "SerializationVersion", NaN), ...
    WriterVersion=getFieldOrDefault(fileInfo, "WriterVersion", ""), ...
    MinReaderVersion=getFieldOrDefault(fileInfo, "MinReaderVersion", ""), ...
    NativeEncoding=getFieldOrDefault(fileInfo, "NativeEncoding", ""), ...
    ObjectName=string(objectName), ...
    RType=robj.Type, ...
    RClass=robj.RClass, ...
    Names=robj.Names, ...
    Dimensions=robj.Dimensions, ...
    Encoding=robj.Encoding, ...
    RawBytes={robj.RawBytes}, ...
    Missing=robj.Missing, ...
    MissingMask=shapeMask(missingMask, maskDimensions), ...
    NaNMask=shapeMask(getFieldOrDefault(robj, "NaNMask", []), maskDimensions), ...
    RealMissingMask=shapeMask(getFieldOrDefault(robj, "RealMissingMask", []), maskDimensions), ...
    ImagMissingMask=shapeMask(getFieldOrDefault(robj, "ImagMissingMask", []), maskDimensions), ...
    RealNaNMask=shapeMask(getFieldOrDefault(robj, "RealNaNMask", []), maskDimensions), ...
    ImagNaNMask=shapeMask(getFieldOrDefault(robj, "ImagNaNMask", []), maskDimensions), ...
    MATLABType="", ...
    IsReference=robj.IsReference, ...
    ReferenceIndex=robj.ReferenceIndex, ...
    ParsingStatus=getFieldOrDefault(robj, "ParsingStatus", "data"), ...
    ReasonCode=getFieldOrDefault(robj, "DiagnosticCode", ""), ...
    Altrep=getFieldOrDefault(robj, "Altrep", struct([])), ...
    Attributes=attributeSummary(robj.Attributes));
if isfield(details, "MATLABType")
    metadata.MATLABType = details.MATLABType;
end
metadata.ConversionStatus = conversionStatus(robj, details, options);
metadata.TimeSeries = struct([]);
metadata.Sparse = struct([]);
metadata.DataTable = struct([]);
metadata.Tsibble = struct([]);
if ~isfield(options, "MetadataDetail") || options.MetadataDetail ~= "full"
    return
end
if isfield(options, "State")
    options.State.reserveAllocation(128*numel(robj.Attributes) + 64*numel(robj.Value), options.Limits)
end
metadata.DimNames = dimensionNames(robj);
metadata.DimNameLabels = dimensionNameLabels(robj);
metadata.Children = struct(Index=cell(0, 1), Name=cell(0, 1), Metadata=cell(0, 1));
if isfield(details, "Children")
    metadata.Children = details.Children;
end
metadata.Diagnostics = struct(Code=cell(0, 1), Message=cell(0, 1), Path=cell(0, 1));
if metadata.ConversionStatus ~= "native"
    code = "rdata:StorageOnlyConversion";
    if metadata.ConversionStatus == "opaque"
        code = metadata.ReasonCode;
    end
    metadata.Diagnostics = struct(Code=code, Message="Source behavior is not reconstructed.", ...
        Path=optionValue(options, "ObjectPath", "$"));
end
if metadata.ConversionStatus == "native" && isfield(details, "Classification") && ...
        strlength(details.Classification.Diagnostic) > 0
    metadata.Diagnostics = struct(Code=details.Classification.Diagnostic, ...
        Message=details.Classification.Message, Path=optionValue(options, "ObjectPath", "$"));
end
metadata.AttributeValues = attributeValues(robj, fileInfo, options);
end

function mask = shapeMask(mask, dimensions)
if ~isempty(dimensions) && (islogical(mask) || ~isempty(mask))
    if isscalar(dimensions)
        dimensions(2) = 1;
    end
    mask = reshape(mask, dimensions);
end
end

function value = getFieldOrDefault(s, fieldName, defaultValue)
if isstruct(s) && isfield(s, fieldName)
    value = s.(fieldName);
else
    value = defaultValue;
end
end

function summary = attributeSummary(attributes)
names = strings(numel(attributes), 1);
types = strings(numel(attributes), 1);
for k = 1:numel(attributes)
    names(k) = attributes(k).Name;
    types(k) = attributes(k).Value.Type;
end
summary = table(names, types, VariableNames=["Name", "RType"]);
end

function status = conversionStatus(robj, details, options)
if isfield(details, "Classification")
    classification = details.Classification;
else
    classification = rdata.internal.classifyRObject(robj,options);
end
if ~classification.Supported && classification.ConversionStatus ~= "storage-only" || ...
        getFieldOrDefault(details, "Opaque", false)
    status = "opaque";
else
    status = classification.ConversionStatus;
end
end

function names = dimensionNames(robj)
names = cell(numel(robj.Dimensions), 1);
if isempty(robj.Dimensions)
    return
end
labels = rdata.internal.getAttribute(robj, "dimnames");
if isempty(labels)
    labels = rdata.internal.getAttribute(robj, "Dimnames");
end
if isempty(labels) || labels.Type == "NILSXP"
    return
end
for k = 1:numel(labels.Value)
    axis = labels.Value{k};
    if axis.Type == "STRSXP"
        names{k} = axis.Value(:);
    end
end
end

function names = dimensionNameLabels(robj)
labels = rdata.internal.getAttribute(robj, "dimnames");
if isempty(labels)
    labels = rdata.internal.getAttribute(robj, "Dimnames");
end
names = strings(0, 1);
if ~isempty(labels)
    names = labels.Names;
end
end

function attributes = attributeValues(robj, fileInfo, options)
attributes = struct(Name=cell(numel(robj.Attributes), 1), Value=cell(numel(robj.Attributes), 1), ...
    Metadata=cell(numel(robj.Attributes), 1));
for k = 1:numel(robj.Attributes)
    entry = robj.Attributes(k);
    attributeOptions = options;
    attributeOptions.PreserveUnsupported = "opaque";
    attributeOptions.AttributeMode = true;
    attributeOptions.FileInfo = fileInfo;
    attributeOptions.ObjectName = entry.Name;
    attributeOptions.ObjectPath = optionValue(options, "ObjectPath", "$") + ".Attributes(" + k + ")";
    attributeOptions.MetadataDepth = optionValue(options, "MetadataDepth", 0) + 1;
    [value, node] = rdata.internal.convertRObject(entry.Value, attributeOptions);
    attributes(k).Name = entry.Name;
    attributes(k).Value = value;
    attributes(k).Metadata = node;
end
end

function value = optionValue(options, name, fallback)
if isfield(options, name)
    value = options.(name);
else
    value = fallback;
end
end
