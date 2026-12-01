function rows = validateDataFrameShape(robj, options)
%validateDataFrameShape - Validate known source column heights consistently
%   ROWS = validateDataFrameShape(ROBJ,OPTIONS) checks source row names and
%   physical column shapes. Nested value conversion is not implied.

% Copyright 2026 The MathWorks, Inc.

options = rdata.internal.validationOptions(options);
if ~isfield(options,"ShapeDepth")
    options.ShapeDepth = 0;
end
if options.ShapeDepth > options.Limits.MaxRecursionDepth
    error("rdata:RecursionLimitExceeded", "Source table shape nesting exceeds the configured limit.")
end
options.ShapeDepth = options.ShapeDepth + 1;
rows = rdata.internal.dataFrameHeight(robj,options.Limits,options.State,options.ShapeDepth);
for k = 1:numel(robj.Value)
    columnRows = rdata.internal.sourceColumnHeight(robj.Value{k},options);
    if isfinite(columnRows) && columnRows ~= rows
        error("rdata:InvalidTableColumn", "A source column does not match the declared data-frame row count.")
    end
end
end
