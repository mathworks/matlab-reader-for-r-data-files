function [descriptor, field, indexClassification] = describePackageTable(robj, detail, options)
%describePackageTable - Decode verified package key/index metadata inertly
%   [DESCRIPTOR,FIELD] = describePackageTable(ROBJ,DETAIL) validates
%   data.table or tsibble attributes without building an observation table.

% Copyright 2026 The MathWorks, Inc.

if nargin < 2
    detail = "summary";
end
if nargin < 3
    options = struct();
end
options = rdata.internal.validationOptions(options);
indexClassification = struct([]);
if any(robj.RClass == "data.table")
    field = "DataTable";
    descriptor = describeDataTable(robj, detail, options);
else
    field = "Tsibble";
    [descriptor,indexClassification] = describeTsibble(robj, detail, options);
end
end

function descriptor = describeDataTable(robj, detail, options)
key = strings(0, 1);
keyObject = rdata.internal.getAttribute(robj, "sorted");
if ~isempty(keyObject) && keyObject.Type ~= "NILSXP"
    key = columnNames(keyObject, robj.Names, "rdata:InvalidDataTable");
end
pointer = rdata.internal.getAttribute(robj, ".internal.selfref");
inert = struct(RType="", ReferenceIndex=[], Inert=true, ReasonCode="");
if ~isempty(pointer)
    inert.RType = pointer.Type;
    inert.ReferenceIndex = pointer.ReferenceIndex;
    inert.ReasonCode = pointer.DiagnosticCode;
end
indexes = struct(Name=cell(0, 1), Columns=cell(0, 1), RowOrder=cell(0, 1), SourceIndexBase=cell(0, 1));
diagnostics = emptyDiagnostics();
indexObject = rdata.internal.getAttribute(robj, "index");
if ~isempty(indexObject) && indexObject.Type ~= "NILSXP"
    if indexObject.Type ~= "INTSXP" || ~isempty(indexObject.Value)
        diagnostics = indexDiagnostic();
    else
        attributes = indexObject.Attributes;
        rows = rdata.internal.dataFrameHeight(robj,options.Limits,options.State);
        rdata.internal.reserveManagedAllocation(options, ...
            64*rows*numel(attributes) + 128*numel(attributes) + 4096,"datatable-indexes")
        indexes = repmat(struct(Name="", Columns=strings(0, 1), RowOrder=[], SourceIndexBase=1), numel(attributes), 1);
        for k = 1:numel(attributes)
            entry = attributes(k);
            columns = split(extractAfter(entry.Name, 2), "__");
            if ~startsWith(entry.Name, "__") || any(~ismember(columns, robj.Names)) || ...
                    numel(unique(columns)) ~= numel(columns)
                diagnostics = indexDiagnostic();
                indexes = indexes(1:k-1);
                break
            end
            order = entry.Value;
            if order.Type ~= "INTSXP" || any(order.Missing) || ...
                    (~isempty(order.Value) && (numel(order.Value) ~= rows || ...
                    any(order.Value < 1 | order.Value > rows) || numel(unique(order.Value)) ~= rows))
                error("rdata:InvalidDataTable", "A declared secondary index is not a valid source row permutation.")
            end
            indexes(k).Name = entry.Name;
            indexes(k).Columns = columns;
            if detail == "full"
                indexes(k).RowOrder = double(order.Value);
            end
        end
    end
end
descriptor = struct(Key=key, SecondaryIndexes=indexes, SelfReference=inert, Diagnostics=diagnostics);
end

function [descriptor,indexClassification] = describeTsibble(robj, detail, options)
index = rdata.internal.getAttribute(robj, "index");
indexName = columnNames(index, robj.Names, "rdata:InvalidTsibble");
if ~isscalar(indexName)
    error("rdata:InvalidTsibble", "Tsibble must declare one index column.")
end
secondIndex = rdata.internal.getAttribute(robj, "index2");
if ~isempty(secondIndex) && ~isequal(columnNames(secondIndex, robj.Names, "rdata:InvalidTsibble"), indexName)
    error("rdata:InvalidTsibble", "Tsibble index declarations conflict.")
end
key = rdata.internal.getAttribute(robj, "key");
if isempty(key) || key.Type ~= "VECSXP" || ~any(key.RClass == "data.frame") || ...
        numel(key.Names) ~= numel(key.Value) || nnz(key.Names == ".rows") ~= 1
    error("rdata:InvalidTsibble", "Tsibble key must be a source key table with grouped row positions.")
end
keyNames = key.Names(key.Names ~= ".rows");
keyNames = keyNames(:);
if any(~ismember(keyNames, robj.Names)) || numel(unique(keyNames)) ~= numel(keyNames)
    error("rdata:InvalidTsibble", "Tsibble key columns must exist and be unique.")
end
groups = key.Value{key.Names == ".rows"};
if groups.Type ~= "VECSXP"
    error("rdata:InvalidTsibble", "Tsibble group rows must be a source list.")
end
rows = rdata.internal.dataFrameHeight(robj,options.Limits,options.State);
rdata.internal.reserveManagedAllocation(options, ...
    96*rows + 128*numel(groups.Value) + 4096,"tsibble-groups")
groupCount = sum(cellfun(@(group) numel(group.Value), groups.Value));
if groupCount ~= rows
    error("rdata:InvalidTsibble", "Tsibble grouped row positions do not cover its declared row count.")
end
groupRows = cell(numel(groups.Value), 1);
seen = false(rows, 1);
for k = 1:numel(groups.Value)
    group = groups.Value{k};
    if group.Type ~= "INTSXP" || any(group.Missing) || any(group.Value < 1 | group.Value > rows) || ...
            numel(unique(group.Value)) ~= numel(group.Value) || any(seen(group.Value))
        error("rdata:InvalidTsibble", "Tsibble grouped row positions are invalid or overlap.")
    end
    seen(group.Value) = true;
    if detail == "full"
        groupRows{k} = double(group.Value);
    end
end
if ~all(seen) || rdata.internal.dataFrameHeight(key,options.Limits,options.State) ~= numel(groups.Value)
    error("rdata:InvalidTsibble", "Tsibble grouped row positions must cover the source observations.")
end
indexObject = robj.Value{robj.Names == indexName};
indexClasses = indexObject.RClass;
knownClasses = ["AsIs", "Date", "POSIXct", "POSIXt", "yearmonth", "yearquarter", "yearweek", "vctrs_vctr"];
if any(~ismember(indexClasses, knownClasses)) || ~ismember(indexObject.Type, ["INTSXP", "REALSXP"])
    error("rdata:UnsupportedTimeIndex", "The tsibble index class/storage requires a separate adapter.")
end
if any(indexObject.Missing) || any(~isfinite(indexObject.Value)) || numel(indexObject.Value) ~= rows || ...
        numel(indexObject.Dimensions) > 1
    error("rdata:InvalidTsibble", "Tsibble index values must match the source rows without missing coordinates.")
end
indexClassification = rdata.internal.classifyRObject(indexObject,options);
if strlength(indexClassification.ErrorIdentifier) > 0
    error(indexClassification.ErrorIdentifier, "%s", indexClassification.Message)
end
interval = rdata.internal.getAttribute(robj, "interval");
names = ["year"; "quarter"; "month"; "week"; "day"; "hour"; "minute"; "second"; ...
    "millisecond"; "microsecond"; "nanosecond"; "unit"];
if isempty(interval) || interval.Type ~= "VECSXP" || ~isequal(interval.Names, names)
    error("rdata:InvalidTsibble", "Tsibble interval does not match the verified source record.")
end
values = zeros(numel(names), 1);
for k = 1:numel(names)
    component = interval.Value{k};
    if ~ismember(component.Type, ["INTSXP", "REALSXP"]) || ~isscalar(component.Value) || ...
            any(component.Missing) || ~isreal(component.Value) || isa(component.Value, "int64") || ...
            ~isfinite(component.Value) || component.Value < 0
        error("rdata:InvalidTsibble", "Tsibble interval components must be finite nonnegative scalars.")
    end
    values(k) = double(component.Value);
end
regular = rdata.internal.getAttribute(interval, ".regular");
if isempty(regular) || regular.Type ~= "LGLSXP" || ~isscalar(regular.Value) || any(regular.Missing)
    error("rdata:InvalidTsibble", "Tsibble interval must declare regularity.")
end
diagnostics = struct(Code="rdata:InformationalGrouping", ...
    Message="Keys and grouped row positions are source metadata; " + ...
        "package grouping/cache behavior is not reconstructed.", Path="key");
descriptor = struct(IndexVariable=indexName, KeyVariables=keyNames, IndexClass=indexClasses, ...
    Interval=table(names, values, VariableNames=["Name", "Value"]), IsRegular=logical(regular.Value), ...
    SourceClass=robj.RClass, GroupRows={groupRows}, Diagnostics=diagnostics);
end

function names = columnNames(object, available, id)
if isempty(object) || object.Type ~= "STRSXP" || any(ismissing(object.Value)) || ...
        any(~ismember(object.Value, available)) || numel(unique(object.Value)) ~= numel(object.Value)
    error(id, "Declared key/index names must refer to unique source columns.")
end
names = object.Value(:);
end

function value = emptyDiagnostics()
value = struct(Code=cell(0, 1), Message=cell(0, 1), Path=cell(0, 1));
end

function value = indexDiagnostic()
value = struct(Code="rdata:UnsupportedIndexMetadata", ...
    Message="Secondary index layout is not interpreted; original attributes remain available.", Path="index");
end
