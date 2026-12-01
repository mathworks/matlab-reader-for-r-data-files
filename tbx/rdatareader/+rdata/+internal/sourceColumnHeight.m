function count = sourceColumnHeight(column, options)
%sourceColumnHeight - Read a source column's physical observation count
%   COUNT = sourceColumnHeight(COLUMN,OPTIONS) preserves array first axes
%   and POSIXlt logical lengths without constructing native column values.

% Copyright 2026 The MathWorks, Inc.

if nargin < 2
    options = struct();
end
options = rdata.internal.validationOptions(options);
if column.Type == "VECSXP" && any(column.RClass == "POSIXlt")
    index = find(column.Names == "sec");
    if ~isscalar(index)
        error("rdata:InvalidTableColumn", "A POSIXlt column has no unique logical length.")
    end
    count = numel(column.Value{index}.Value);
    for k = 1:numel(column.Value)
        if numel(column.Value{k}.Value) ~= count
            error("rdata:InvalidTableColumn", "A POSIXlt column has inconsistent component lengths.")
        end
    end
elseif column.Type == "VECSXP" && any(column.RClass == "data.frame")
    count = rdata.internal.validateDataFrameShape(column,options);
elseif column.Type == "OBJSXP" && any(column.RClass == "dgCMatrix")
    dimensions = rdata.internal.getAttribute(column,"Dim");
    if isempty(dimensions) || numel(dimensions.Value) ~= 2 || any(dimensions.Missing) || any(dimensions.Value < 0)
        error("rdata:InvalidTableColumn", "A sparse column has no valid source row dimension.")
    end
    count = double(dimensions.Value(1));
elseif ~isempty(column.Dimensions)
    count = column.Dimensions(1);
elseif isfield(column,"ParsingStatus") && column.ParsingStatus == "diagnostic"
    % Unknown nested materialization does not establish a bad top-level shape.
    count = NaN;
else
    count = numel(column.Value);
end
end
