function variableMetadata = makeVariableMetadata(columnObjects, variableNames, value, columnMasks)
%makeVariableMetadata - Record source columns and actual converted types
% Copyright 2026 The MathWorks, Inc.
numColumns = numel(columnObjects);
rType = strings(numColumns, 1);
rClass = cell(numColumns, 1);
missingMask = cell(numColumns, 1);
encoding = cell(numColumns, 1);
names = cell(numColumns, 1);
dimensions = cell(numColumns, 1);
levels = cell(numColumns, 1);
isOrdered = false(numColumns, 1);
matlabType = strings(numColumns, 1);

for k = 1:numColumns
    column = columnObjects{k};
    rType(k) = column.Type;
    rClass{k} = column.RClass;
    missingMask{k} = column.Missing;
    if nargin >= 4
        missingMask{k} = columnMasks{k};
    elseif any(column.RClass == "POSIXlt")
        [~,missingMask{k}] = rdata.internal.decodePosixlt(column);
    end
    encoding{k} = column.Encoding;
    names{k} = column.Names;
    dimensions{k} = column.Dimensions;
    levelsObject = rdata.internal.getAttribute(column, "levels");
    if ~isempty(levelsObject) && levelsObject.Type == "STRSXP"
        levels{k} = levelsObject.Value;
    else
        levels{k} = strings(0, 1);
    end
    isOrdered(k) = any(column.RClass == "ordered");
    matlabType(k) = string(class(value.(variableNames(k))));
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
    isOrdered, matlabType, ...
    VariableNames=["VariableName", "RType", "RClass", ...
    "MissingMask", "Encoding", "Names", "Dimensions", "Levels", "IsOrdered", "MATLABType"]);
end
