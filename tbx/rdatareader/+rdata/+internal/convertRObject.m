function value = convertRObject(robj, options)
%CONVERTROBJECT Convert a parsed R object to a MATLAB value.

% Copyright 2026 The MathWorks, Inc.

if any(robj.RClass == "integer64")
    if robj.Type ~= "REALSXP" || ~isa(robj.Value, "int64") || ...
            nnz(robj.RClass == "integer64") ~= 1 || ...
            any(~ismember(robj.RClass, ["integer64", "AsIs"]))
        error("rdata:InvalidClassPayload", ...
            "R integer64 requires bit-encoded REALSXP storage and compatible classes.")
    end
    value = applyDimensions(robj.Value, robj);
    return
end

if isDateObject(robj)
    value = convertDate(robj);
    return
end

if isPosixctObject(robj)
    value = convertPosixct(robj);
    return
end

if isDifftimeObject(robj)
    value = convertDifftime(robj);
    return
end

if isPosixltObject(robj)
    value = convertPosixlt(robj, options);
    return
end

if isDataFrame(robj)
    value = convertDataFrame(robj, options);
    return
end

if isFactor(robj)
    value = convertFactor(robj);
    return
end

switch robj.Type
    case "NILSXP"
        value = [];
    case "LGLSXP"
        value = convertLogical(robj);
    case "INTSXP"
        value = convertInteger(robj, options);
    case "REALSXP"
        value = robj.Value;
    case "CPLXSXP"
        value = robj.Value;
    case "RAWSXP"
        value = robj.Value;
    case "STRSXP"
        value = convertString(robj, options);
    case "VECSXP"
        value = convertList(robj, options);
    case "CHARSXP"
        value = robj.Value;
    otherwise
        value = convertUnsupported(robj, options);
end

value = applyDimensions(value, robj);
end

function tf = isFactor(robj)
tf = any(robj.RClass == "factor");
end

function tf = isDateObject(robj)
tf = any(robj.RClass == "Date");
end

function tf = isPosixctObject(robj)
tf = any(robj.RClass == "POSIXct");
end

function tf = isDifftimeObject(robj)
tf = any(robj.RClass == "difftime");
end

function tf = isPosixltObject(robj)
tf = any(robj.RClass == "POSIXlt");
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
timeZoneObject = getAttributeValue(robj, "tzone");
timeZone = "UTC";
if ~isempty(timeZoneObject) && timeZoneObject.Type == "STRSXP" && numel(timeZoneObject.Value) > 0
    candidates = timeZoneObject.Value(strlength(timeZoneObject.Value) > 0);
    if ~isempty(candidates)
        timeZone = candidates(1);
    end
end
end

function value = convertPosixlt(robj, options)
componentNames = ["sec", "min", "hour", "mday", "mon", "year", ...
    "wday", "yday", "isdst", "zone", "gmtoff"];
numComponents = numel(robj.Value);
if robj.Type ~= "VECSXP" || numComponents < 9 || numComponents > 11 || ...
        ~isequal(robj.Names(:).', componentNames(1:numComponents))
    error("rdata:InvalidPosixlt", "R POSIXlt requires its ordered civil-time components.")
end

numTimes = numel(robj.Value{1}.Value);
components = NaN(numTimes, 9);
for k = 1:9
    components(:, k) = posixltComponent(robj.Value{k}, numTimes);
end
if numComponents >= 10
    zoneComponent = robj.Value{10};
    if zoneComponent.Type ~= "STRSXP" || numel(zoneComponent.Value) ~= numTimes || ...
            ~isempty(zoneComponent.Dimensions)
        error("rdata:InvalidPosixlt", "R POSIXlt zone abbreviations must be a balanced text vector.")
    end
end
missing = all(isnan(components(:, 1:6)), 2);
present = ~missing;
civil = components(present, 1:6);
if any(~isfinite(civil), "all") || any(fix(civil(:, 2:6)) ~= civil(:, 2:6), "all")
    error("rdata:InvalidPosixlt", "R POSIXlt has incomplete or invalid civil-time components.")
end
if any(civil(:, 1) >= 61)
    error("rdata:InvalidPosixlt", "R POSIXlt seconds must be less than 61.")
end

leap = civil(:, 1) >= 60;
% Establish leap-second instants from the preceding second, without losing
% their identity in a POSIX-time conversion to the following midnight.
wallSeconds = civil(:, 1) - double(leap);
wall = datetime(civil(:, 6)+1900, civil(:, 5)+1, civil(:, 4), ...
    civil(:, 3), civil(:, 2), wallSeconds, TimeZone="UTC");
% MATLAB normalizes calendar fields; accept only already balanced R values.
if any([minute(wall), hour(wall), day(wall), month(wall)-1, year(wall)-1900] ~= civil(:, 2:6), "all") || ...
        any(abs(second(wall)-wallSeconds) > 1e-6)
    error("rdata:InvalidPosixlt", "Balance POSIXlt calendar components in R before saving.")
end

timeZoneObject = getAttributeValue(robj, "tzone");
timeZone = "UTC";
declaredZone = false;
if ~isempty(timeZoneObject)
    if timeZoneObject.Type ~= "STRSXP" || any(ismissing(timeZoneObject.Value))
        error("rdata:InvalidPosixlt", "R POSIXlt tzone must contain nonmissing text.")
    end
    % Later tzone entries are abbreviations, not the source zone identifier.
    if ~isempty(timeZoneObject.Value) && strlength(timeZoneObject.Value(1)) > 0
        timeZone = timeZoneObject.Value(1);
        declaredZone = true;
    end
end

daylight = components(present, 9);
if any(~isnan(daylight) & (~isfinite(daylight) | fix(daylight) ~= daylight))
    error("rdata:InvalidPosixlt", "R POSIXlt DST flags must be integers or missing.")
end
offsets = NaN(numTimes, 1);
if numComponents == 11
    offsets = posixltComponent(robj.Value{11}, numTimes);
end
knownOffset = present & ~isnan(offsets);
if any(~isfinite(offsets(knownOffset)) | fix(offsets(knownOffset)) ~= offsets(knownOffset))
    error("rdata:InvalidPosixlt", "R POSIXlt gmtoff must contain integral UTC offsets in seconds.")
end
if declaredZone && ismember(timeZone, ["UTC", "GMT", "Etc/UTC", "Etc/GMT"])
    offsets(isnan(offsets)) = 0;
end
needsOffset = isnan(offsets(present));
if declaredZone && any(needsOffset)
    presentOffsets = offsets(present);
    presentOffsets(needsOffset) = resolvePosixltOffsets(wall(needsOffset), daylight(needsOffset), timeZone);
    offsets(present) = presentOffsets;
end
if any(isnan(offsets(present)))
    value = unsupportedPosixlt(robj, options, ...
        "R POSIXlt fields do not identify a unique instant. Save as POSIXct in R before importing.");
    return
end

% gmtoff establishes the instant, including either side of a DST overlap.
utcTimes = wall - seconds(offsets(present));
sourceTimes = datetime(utcTimes, TimeZone=timeZone);
if declaredZone
    knownDaylight = isfinite(daylight) & daylight >= 0;
    actualDaylight = isdst(sourceTimes);
    if any(seconds(tzoffset(sourceTimes)) ~= offsets(present)) || ...
            any(actualDaylight(knownDaylight) ~= (daylight(knownDaylight) > 0))
        error("rdata:InvalidPosixlt", "R POSIXlt offsets or DST flags disagree with the declared time zone.")
    end
end
if any(leap)
    % A datetime array has one time zone. Use leap-aware UTC for the entire
    % array so :60 values and their fractional seconds remain distinct.
    utcTimes.TimeZone = "UTCLeapSeconds";
    utcTimes(leap) = utcTimes(leap) + seconds(1);
    if any(second(utcTimes(leap)) < 60)
        value = unsupportedPosixlt(robj, options, ...
            "R POSIXlt leap seconds are not in the installed MATLAB leap-second table.");
        return
    end
    value = NaT(numTimes, 1, TimeZone="UTCLeapSeconds");
    value(present) = utcTimes;
else
    value = NaT(numTimes, 1, TimeZone=timeZone);
    value(present) = sourceTimes;
end
value = applyDimensions(value, robj);
end

function offsets = resolvePosixltOffsets(wall, daylight, timeZone)
offsets = NaN(numel(wall), 1);
[utcDays, ~, dayIndex] = unique(dateshift(wall, "start", "day"));
secondsPerDay = seconds(days(1));
for k = 1:numel(utcDays)
    % Supported IANA/fixed offsets are within one day. Zone transitions use
    % integral POSIX seconds; this window discovers every candidate offset
    % for the civil day, including short-lived historical regimes.
    probes = datetime(posixtime(utcDays(k)) + (-secondsPerDay:2*secondsPerDay).', ...
        ConvertFrom="posixtime", TimeZone=timeZone);
    candidates = unique(seconds(tzoffset(probes)));
    rows = find(dayIndex == k);
    numMatches = zeros(numel(rows), 1);
    selected = NaN(numel(rows), 1);
    knownDaylight = isfinite(daylight(rows)) & daylight(rows) >= 0;
    for j = 1:numel(candidates)
        times = datetime(wall(rows)-seconds(candidates(j)), TimeZone=timeZone);
        % This offset is an inverse only if MATLAB uses it at that instant.
        valid = seconds(tzoffset(times)) == candidates(j);
        actualDaylight = isdst(times);
        valid(knownDaylight) = valid(knownDaylight) & ...
            actualDaylight(knownDaylight) == (daylight(rows(knownDaylight)) > 0);
        numMatches = numMatches + double(valid);
        selected(valid) = candidates(j);
    end
    selected(numMatches ~= 1) = NaN;
    offsets(rows) = selected;
end
end

function value = posixltComponent(component, numTimes)
if ~ismember(component.Type, ["INTSXP", "REALSXP"]) || ...
        ~ismember(class(component.Value), ["int32", "double"]) || ...
        numel(component.Value) ~= numTimes || ~isempty(component.Dimensions)
    error("rdata:InvalidPosixlt", "R POSIXlt components must be balanced numeric vectors.")
end
value = double(component.Value(:));
value(component.Missing) = NaN;
end

function value = unsupportedPosixlt(robj, options, message)
if options.PreserveUnsupported == "error"
    error("rdata:UnsupportedRClass", "%s", message)
end
value = convertUnsupported(robj, options);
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

function tf = isDataFrame(robj)
tf = robj.Type == "VECSXP" && any(robj.RClass == "data.frame");
end

function value = convertDataFrame(robj, options)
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

value = table();

for k = 1:numColumns
    columnValue = rdata.internal.convertRObject(columnObjects{k}, options);
    columnValue = normalizeTableColumn(columnValue);
    value.(originalNames(k)) = columnValue;
end

rowNames = decodeRowNames(getAttributeValue(robj, "row.names"), height(value));
if options.AttachMetadata
    value = addprop(value, "RDataVariableMetadata", "table");
    variableMetadata = makeVariableMetadata(columnObjects, originalNames);
    value.Properties.CustomProperties.RDataVariableMetadata = variableMetadata;
    value.Properties.UserData.RDataMetadata = struct( ...
        RClass=robj.RClass, ...
        RowNames=rowNames);
end
end

function variableMetadata = makeVariableMetadata(columnObjects, variableNames)
numColumns = numel(columnObjects);
rType = strings(numColumns, 1);
rClass = cell(numColumns, 1);
missingMask = cell(numColumns, 1);
encoding = cell(numColumns, 1);
names = cell(numColumns, 1);
dimensions = cell(numColumns, 1);
levels = cell(numColumns, 1);
isOrdered = false(numColumns, 1);

for k = 1:numColumns
    column = columnObjects{k};
    rType(k) = column.Type;
    rClass{k} = column.RClass;
    missingMask{k} = column.Missing;
    encoding{k} = column.Encoding;
    names{k} = column.Names;
    dimensions{k} = column.Dimensions;
    levelsObject = getAttributeValue(column, "levels");
    if ~isempty(levelsObject) && levelsObject.Type == "STRSXP"
        levels{k} = levelsObject.Value;
    else
        levels{k} = strings(0, 1);
    end
    isOrdered(k) = any(column.RClass == "ordered");
end

variableMetadata = table( ...
    variableNames(:), ...
    rType, ...
    rClass, ...
    missingMask, ...
    encoding, ...
    names, ...
    dimensions, ...
    levels, ...
    isOrdered, ...
    VariableNames=["VariableName", "RType", "RClass", ...
    "MissingMask", "Encoding", "Names", "Dimensions", "Levels", "IsOrdered"]);
end

function columnValue = normalizeTableColumn(columnValue)
if isrow(columnValue) && ~ischar(columnValue)
    columnValue = columnValue.';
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
        rowNamesObject.Missing(1) && rowNamesObject.Value(2) <= 0
    rowNames = string((1:tableHeight).');
elseif rowNamesObject.Type == "INTSXP"
    rowNames = string(rowNamesObject.Value(:));
end
end

function value = convertList(robj, options)
elements = robj.Value;
names = robj.Names;
if isNamedList(names, numel(elements))
    value = rdata.internal.convertNamedObjects(elements, names, options);
else
    value = cell(numel(elements), 1);
    for k = 1:numel(elements)
        value{k} = rdata.internal.convertRObject(elements{k}, options);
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
    value = reshape(value, robj.Dimensions);
end
end

function attributeValue = getAttributeValue(robj, name)
attributeValue = [];
for k = 1:numel(robj.Attributes)
    if robj.Attributes(k).Name == name
        attributeValue = robj.Attributes(k).Value;
        return
    end
end
end

function value = convertUnsupported(robj, options)
switch options.PreserveUnsupported
    case "error"
        if robj.Type == "ALTREP_SXP"
            error("rdata:UnsupportedAltrep", ...
                "R ALTREP object payload is not supported by this reader.")
        end
        error("rdata:UnsupportedRType", ...
            "R object type %s is not supported by this reader.", robj.Type)
    case "opaque"
        value = struct( ...
            Unsupported=true, ...
            RType=robj.Type, ...
            RClass=robj.RClass, ...
            Metadata=rdata.internal.makeMetadata(robj, struct(), ""));
    case "raw"
        value = robj;
    otherwise
        error("rdata:InvalidOption", ...
            "Unsupported PreserveUnsupported value '%s'.", options.PreserveUnsupported)
end
end
