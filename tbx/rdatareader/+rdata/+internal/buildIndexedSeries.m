function [value, descriptor] = buildIndexedSeries(data, index, robj, descriptor, options)
%buildIndexedSeries - Build ordered series columns with their source index
%   [VALUE,DESCRIPTOR] = buildIndexedSeries(DATA,INDEX,ROBJ,DESC,OPTIONS)
%   returns a table for numeric indexes or a timetable for temporal indexes.

% Copyright 2026 The MathWorks, Inc.

temporal = isdatetime(index) || isduration(index);
indexName = "Index";
if temporal
    indexName = "Time";
end
[names, mapping] = rdata.internal.seriesVariableNames(descriptor.ColumnLabels, size(data, 2), indexName);
descriptor.NameMapping = mapping;
descriptor.IndexVariable = indexName;
if temporal
    value = timetable(RowTimes=index);
else
    value = table(index, VariableNames=indexName);
end
for k = 1:numel(names)
    value.(names(k)) = data(:, k);
end
if ~options.AttachMetadata
    return
end
if isfield(options, "State")
    options.State.reserveAllocation(512*numel(names) + 16*numel(index) + 8*numel(data), options.Limits)
end
sourceMask = reshape(robj.Missing, size(data));
columnObjects = cell(numel(names), 1);
for k = 1:numel(names)
    column = robj;
    column.RClass = robj.RClass(~ismember(robj.RClass, ["ts", "mts", "xts", "zoo", "zooreg"]));
    column.Dimensions = [];
    column.Names = strings(0, 1);
    column.Missing = sourceMask(:, k);
    columnObjects{k} = column;
end
variableMetadata = rdata.internal.makeVariableMetadata(columnObjects, names, value);
indexObject = robj;
indexObject.Type = "REALSXP";
indexObject.RClass = strings(0, 1);
if isfield(descriptor, "IndexRType")
    indexObject.Type = descriptor.IndexRType;
    indexObject.RClass = descriptor.IndexClass;
end
indexObject.Dimensions = [];
indexObject.Names = strings(0, 1);
indexObject.Missing = false(numel(index), 1);
indexTable = table(index, VariableNames=indexName);
indexMeta = rdata.internal.makeVariableMetadata({indexObject}, indexName, indexTable);
if ~temporal
    variableMetadata = [indexMeta; variableMetadata];
else
    value = addprop(value, "RDataRowTimeMetadata", "table");
    value.Properties.CustomProperties.RDataRowTimeMetadata = indexMeta;
end
value = addprop(value, "RDataVariableMetadata", "table");
value.Properties.CustomProperties.RDataVariableMetadata = variableMetadata;
value.Properties.UserData.RDataMetadata = struct(RClass=robj.RClass, RowNames=strings(0, 1), TimeSeries=descriptor);
end
