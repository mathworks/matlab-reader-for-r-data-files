function [value, metadata] = convertRObject(robj, options, classification)
%CONVERTROBJECT Convert a parsed R object to a MATLAB value.

% Copyright 2026 The MathWorks, Inc.

options = conversionOptions(options);
options = rdata.internal.validationOptions(options);
if options.MetadataDepth > options.Limits.MaxRecursionDepth
    error("rdata:RecursionLimitExceeded", "Metadata conversion exceeds the configured nesting limit.")
end
if isfield(options, "State")
    options.State.reserveAllocation(256 + 24*numel(robj.Value), options.Limits)
end
if nargin < 3
    classification = rdata.internal.classifyRObject(robj,options);
end
attributeNameFailure = options.AttributeMode && ismember(classification.ErrorIdentifier, ...
    ["rdata:DuplicateNames", "rdata:InvalidTableVariableName", "rdata:InvalidObjectNames"]);
if strlength(classification.ErrorIdentifier) > 0 && ~attributeNameFailure
    error(classification.ErrorIdentifier, "%s", classification.Message)
end
if classification.ConversionStatus == "storage-only" && ~options.AttributeMode
    if options.UnmappedClassAction == "error"
        error("rdata:UnmappedRClass", "R class behavior is not mapped for %s.", join(classification.UnmappedClasses, ", "))
    end
    if isfield(options, "State")
        options.State.recordUnmappedClass(classification.UnmappedClasses, options.ObjectPath, options.Limits)
    end
end
full = options.MetadataDetail == "full";
frameAdapters = ["dataframe", "datatable", "tsibble"];
wantChildren = full && (nargout > 1 || (ismember(classification.Adapter, frameAdapters) && options.AttachMetadata));
childNodes = cell(0, 1);
adapterMetadata = struct([]);
adapterField = "TimeSeries";
if classification.Adapter == "ts"
    [value, adapterMetadata] = rdata.internal.convertTs(robj, options);
elseif classification.Adapter == "indexed-series"
    [value, adapterMetadata] = rdata.internal.convertIndexedSeries(robj, options);
elseif classification.Adapter == "period"
    rdata.internal.reserveManagedAllocation(options,96*numel(robj.Value) + 256,"datetime-output")
    periods = 12;
    if any(robj.RClass == "yearqtr")
        periods = 4;
    end
    coordinates = double(robj.Value);
    coordinates(robj.Missing) = NaN;
    value = rdata.internal.convertCalendarPeriods(coordinates, periods, options);
    value = applyDimensions(value, robj);
elseif classification.Adapter == "sparse"
    [value, adapterMetadata] = rdata.internal.convertSparseMatrix(robj, options, classification.SparseSpec);
    adapterField = "Sparse";
elseif classification.Adapter == "tsibble-period"
    value = classification.NativeValue;
    value = applyDimensions(value, robj);
elseif classification.Adapter == "integer64"
    dimensions = rdata.internal.validateDimensions(robj.Dimensions, numel(robj.Value), options.Limits);
    value = reshape(robj.Value, dimensions);
elseif classification.Adapter == "unsupported"
    value = convertUnsupported(robj, options, classification);
elseif classification.Adapter == "date"
    rdata.internal.reserveManagedAllocation(options,96*numel(robj.Value) + 256,"datetime-output")
    value = convertDate(robj);
elseif classification.Adapter == "posixct"
    rdata.internal.reserveManagedAllocation(options,96*numel(robj.Value) + 256,"datetime-output")
    value = convertPosixct(robj);
elseif classification.Adapter == "posixlt"
    value = classification.NativeValue;
    if wantChildren
        [~, childNodes] = convertList(robj, options, true);
    end
elseif classification.Adapter == "difftime"
    rdata.internal.reserveManagedAllocation(options,32*numel(robj.Value) + 256,"duration-output")
    value = convertDifftime(robj);
elseif ismember(classification.Adapter, frameAdapters)
    try
        [value, childNodes] = convertDataFrame(robj, options, wantChildren, classification);
    catch failure
        if ~options.AttributeMode || ~ismember(string(failure.identifier), ...
                ["rdata:DuplicateNames", "rdata:InvalidTableVariableName", "rdata:InvalidObjectNames"])
            rethrow(failure)
        end
        [stored, childNodes] = convertList(robj, options, wantChildren);
        value = struct(Unsupported=true, RType=robj.Type, RClass=robj.RClass, Metadata=[], ...
            ReasonCode="rdata:UnrepresentableAttribute", StoredData=stored);
    end
    if ismember(classification.Adapter, ["datatable", "tsibble"])
        adapterMetadata = classification.Descriptor;
        adapterField = classification.DescriptorField;
        if options.AttachMetadata
            value.Properties.UserData.RDataMetadata.(adapterField) = adapterMetadata;
        end
    end
elseif classification.Adapter == "factor"
    value = convertFactor(robj);
else
    switch robj.Type
        case "NILSXP"
            value = [];
        case "LGLSXP"
            value = convertLogical(robj);
        case "INTSXP"
            value = convertInteger(robj, options);
        case {"REALSXP", "CPLXSXP", "RAWSXP", "CHARSXP"}
            value = robj.Value;
        case "STRSXP"
            value = convertString(robj, options);
        case "VECSXP"
            [value, childNodes] = convertList(robj, options, wantChildren);
        otherwise
            value = convertUnsupported(robj, options, classification);
    end
    value = applyDimensions(value, robj);
end
opaque = isstruct(value) && isscalar(value) && isfield(value, "Unsupported") && value.Unsupported;
tabular = istable(value) || istimetable(value);
wantNode = nargout > 1 || opaque || (full && tabular && options.AttachMetadata);
metadata = [];
if wantNode
    if full && opaque && robj.Type == "VECSXP" && isempty(childNodes)
        [~, childNodes] = convertList(robj, options, true);
    end
    if full && isfield(options, "State")
        options.State.reserveAllocation(64*numel(childNodes), options.Limits)
    end
    children = sourceChildren(robj, childNodes);
    details = struct(MATLABType=string(class(value)), Children=children, Opaque=opaque, Classification=classification);
    metadata = rdata.internal.makeMetadata(robj, options.FileInfo, options.ObjectName, options, details);
    if ~isempty(adapterMetadata)
        metadata.(adapterField) = adapterMetadata;
    end
    if opaque && strlength(value.ReasonCode) > 0
        metadata.ReasonCode = value.ReasonCode;
        if full && ~isempty(metadata.Diagnostics)
            metadata.Diagnostics(1).Code = value.ReasonCode;
        end
    end
    if opaque
        value.Metadata = metadata;
    elseif full && tabular && options.AttachMetadata
        value.Properties.UserData.RDataMetadata.ObjectMetadata = metadata;
    end
end
end

function value = convertDate(robj)
daysSinceEpoch = double(robj.Value);
daysSinceEpoch(robj.Missing) = NaN;
value = datetime(1970, 1, 1) + days(daysSinceEpoch);
value(robj.Missing) = NaT;
value = applyDimensions(value(:), robj);
end

function value = convertPosixct(robj)
secondsSinceEpoch = double(robj.Value);
secondsSinceEpoch(robj.Missing) = NaN;
timeZone = getTimeZone(robj);
value = datetime(secondsSinceEpoch, ConvertFrom="posixtime", TimeZone=timeZone);
value(robj.Missing) = NaT;
value = applyDimensions(value(:), robj);
end

function timeZone = getTimeZone(robj)
%getTimeZone - Select the source identifier or deterministic UTC display
timeZone = rdata.internal.posixctTimeZone(robj);
end

function value = convertDifftime(robj)
numericValue = double(robj.Value);
numericValue(robj.Missing) = NaN;
unitsObject = getAttributeValue(robj, "units");
units = "secs";
if ~isempty(unitsObject) && unitsObject.Type == "STRSXP" && numel(unitsObject.Value) > 0
    units = unitsObject.Value(1);
end

switch units
    case "secs"
        value = seconds(numericValue);
    case "mins"
        value = minutes(numericValue);
    case "hours"
        value = hours(numericValue);
    case "days"
        value = days(numericValue);
    case "weeks"
        value = days(7*numericValue);
    otherwise
        error("rdata:UnsupportedRClass", "Unsupported R difftime units '%s'.", units)
end
value(robj.Missing) = seconds(NaN);
value = applyDimensions(value(:), robj);
end

function [value, childNodes] = convertDataFrame(robj, options, wantChildren, classification)
columnObjects = robj.Value;
numColumns = numel(columnObjects);
originalNames = robj.Names;
if numel(originalNames) ~= numColumns
    originalNames = "Var" + string(1:numColumns).';
end

if numel(unique(originalNames)) ~= numColumns
    error("rdata:DuplicateNames", ...
        "Duplicate R column names cannot be represented without losing data. " + ...
        "Give each column a unique name in R before saving.")
end
if any(ismissing(originalNames) | strlength(originalNames) == 0 | ...
        ismember(originalNames, [":", "Properties", "Row", "Variables"]))
    error("rdata:InvalidTableVariableName", ...
        "An R column name is empty, missing, or reserved by MATLAB tables. " + ...
        "Rename the column in R before saving.")
end

numRows = classification.SourceRows;
rdata.internal.reserveManagedAllocation(options,512*numRows + 128*numColumns + 4096,"table-output")
columnMasks = cell(numColumns,1);
value = table(Size=[numRows 0], VariableTypes=strings(1, 0));
childNodes = cell(0, 1);
if wantChildren
    childNodes = cell(numColumns, 1);
end

for k = 1:numColumns
    childOptions = metadataChildOptions(options, originalNames(k), k);
    childOptions.TableColumn = true;
    if k == classification.IndexColumn && ~isempty(classification.IndexClassification)
        columnClassification = classification.IndexClassification;
    else
        columnClassification = rdata.internal.classifyRObject(columnObjects{k},childOptions);
    end
    columnMasks{k} = columnObjects{k}.Missing;
    if columnClassification.Adapter == "posixlt"
        columnMasks{k} = columnClassification.MissingMask;
    end
    if wantChildren
        [columnValue, childNodes{k}] = rdata.internal.convertRObject(columnObjects{k}, childOptions,columnClassification);
    else
        columnValue = rdata.internal.convertRObject(columnObjects{k}, childOptions,columnClassification);
    end
    columnValue = normalizeTableColumn(columnValue, columnObjects{k}, numRows);
    value.(originalNames(k)) = columnValue;
end

if options.AttachMetadata
    if isfield(options, "State")
        options.State.reserveAllocation(256 + 128*numColumns + 64*numRows + ...
            8*sum(cellfun(@(column) numel(column.Missing), columnObjects)), options.Limits)
    end
    rowNames = decodeRowNames(getAttributeValue(robj, "row.names"), numRows);
    value = addprop(value, "RDataVariableMetadata", "table");
    variableMetadata = rdata.internal.makeVariableMetadata(columnObjects, originalNames, value,columnMasks);
    value.Properties.CustomProperties.RDataVariableMetadata = variableMetadata;
    value.Properties.UserData.RDataMetadata = struct( ...
        RClass=robj.RClass, ...
        RowNames=rowNames);
end
end

function columnValue = normalizeTableColumn(columnValue, source, numRows)
if isempty(source.Dimensions) && numel(columnValue) == numRows && ...
        (isnumeric(columnValue) || islogical(columnValue) || isstring(columnValue) || ...
        isdatetime(columnValue) || isduration(columnValue) || iscategorical(columnValue) || iscell(columnValue))
    columnValue = columnValue(:);
end
if size(columnValue, 1) ~= numRows
    error("rdata:InvalidTableColumn", "An R column cannot retain its source row count in the converted table.")
end
end

function rowNames = decodeRowNames(rowNamesObject, tableHeight)
rowNames = strings(0, 1);
if isempty(rowNamesObject)
    return
end

if rowNamesObject.Type == "STRSXP"
    rowNames = rowNamesObject.Value(:);
elseif rowNamesObject.Type == "INTSXP" && numel(rowNamesObject.Value) == 2 && ...
        rowNamesObject.Missing(1) && ~rowNamesObject.Missing(2)
    rowNames = string((1:tableHeight).');
elseif rowNamesObject.Type == "INTSXP"
    rowNames = string(rowNamesObject.Value(:));
end
end

function [value, childNodes] = convertList(robj, options, wantChildren)
elements = robj.Value;
names = robj.Names;
childNodes = cell(0, 1);
named = isNamedList(names, numel(elements)) && ~options.TableColumn;
if options.AttributeMode && named && numel(unique(names)) ~= numel(names)
    named = false;
end
if named
    if wantChildren
        [value, childNodes] = rdata.internal.convertNamedObjects(elements, names, options);
    else
        value = rdata.internal.convertNamedObjects(elements, names, options);
    end
else
    value = cell(numel(elements), 1);
    if wantChildren
        childNodes = cell(numel(elements), 1);
    end
    for k = 1:numel(elements)
        childName = "";
        if k <= numel(names)
            childName = names(k);
        end
        childOptions = metadataChildOptions(options, childName, k);
        childOptions.TableColumn = false;
        if wantChildren
            [value{k}, childNodes{k}] = rdata.internal.convertRObject(elements{k}, childOptions);
        else
            value{k} = rdata.internal.convertRObject(elements{k}, childOptions);
        end
    end
end
end

function tf = isNamedList(names, numElements)
tf = numel(names) == numElements && all(strlength(names) > 0) && ~any(ismissing(names));
end

function value = convertFactor(robj)
levelsObject = getAttributeValue(robj, "levels");
if isempty(levelsObject) || levelsObject.Type ~= "STRSXP"
    error("rdata:UnsupportedRClass", "R factor object does not have a supported levels attribute.")
end

levels = levelsObject.Value(:).';
codes = double(robj.Value(:));
if robj.Type ~= "INTSXP" || any(ismissing(levels)) || numel(unique(levels)) ~= numel(levels) || ...
        any(~robj.Missing & (codes < 1 | codes > numel(levels)))
    error("rdata:InvalidFactor", "R factor codes and levels are inconsistent.")
end
labels = strings(size(codes));
valid = (~robj.Missing) & codes >= 1 & codes <= numel(levels);
labels(valid) = levels(codes(valid));
labels(~valid) = missing;
isOrdered = any(robj.RClass == "ordered");
value = categorical(labels, levels, Ordinal=isOrdered);
value = applyDimensions(value, robj);
end

function value = convertLogical(robj)
value = robj.Value ~= 0;
if ~isempty(robj.Missing)
    value(robj.Missing) = false;
end
end

function value = convertInteger(robj, options)
switch options.IntegerType
    case "double"
        value = double(robj.Value);
        if ~isempty(robj.Missing)
            value(robj.Missing) = NaN;
        end
    case "int32"
        value = robj.Value;
    otherwise
        error("rdata:InvalidOption", "Unsupported IntegerType '%s'.", options.IntegerType)
end
end

function value = convertString(robj, options)
value = robj.Value;
switch options.TextType
    case "string"
        return
    case "cellstr"
        value(ismissing(value)) = "";
        value = cellstr(value);
    otherwise
        error("rdata:InvalidOption", "Unsupported TextType '%s'.", options.TextType)
end
end

function value = applyDimensions(value, robj)
if ~isempty(robj.Dimensions)
    dimensions = robj.Dimensions;
    if isscalar(dimensions)
        dimensions(2) = 1;
    end
    value = reshape(value, dimensions);
end
end

function attributeValue = getAttributeValue(robj, name)
attributeValue = rdata.internal.getAttribute(robj, name);
end

function value = convertUnsupported(robj, options, classification)
switch options.PreserveUnsupported
    case "error"
        error(classification.Diagnostic, "%s", classification.Message)
    case "opaque"
        reason = classification.Diagnostic;
        if isfield(robj, "DiagnosticCode") && strlength(robj.DiagnosticCode) > 0
            reason = robj.DiagnosticCode;
        end
        value = struct( ...
            Unsupported=true, ...
            RType=robj.Type, ...
            RClass=robj.RClass, ...
            Metadata=[], ...
            ReasonCode=reason);
    case "raw"
        value = robj;
    otherwise
        error("rdata:InvalidOption", ...
            "Unsupported PreserveUnsupported value '%s'.", options.PreserveUnsupported)
end
end

function options = conversionOptions(options)
defaults = struct(MetadataDetail="summary", MetadataDepth=0, ObjectPath="$", TableColumn=false, ...
    ObjectName="", FileInfo=struct(), AttributeMode=false, UnmappedClassAction="warn", TsTimeBasis="numeric");
names = fieldnames(defaults);
for k = 1:numel(names)
    if ~isfield(options, names{k})
        options.(names{k}) = defaults.(names{k});
    end
end
end

function options = metadataChildOptions(options, name, index)
options.ObjectName = name;
options.ObjectPath = options.ObjectPath + ".Children(" + index + ")";
options.MetadataDepth = options.MetadataDepth + 1;
end

function children = sourceChildren(robj, nodes)
children = struct(Index=cell(numel(nodes), 1), Name=cell(numel(nodes), 1), Metadata=cell(numel(nodes), 1));
for k = 1:numel(nodes)
    children(k).Index = k;
    children(k).Name = "";
    if k <= numel(robj.Names)
        children(k).Name = robj.Names(k);
    end
    children(k).Metadata = nodes{k};
end
end
