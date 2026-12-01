function count = dataFrameHeight(robj, limits, state, shapeDepth)
%dataFrameHeight - Read a declared data-frame row count consistently
%   COUNT = dataFrameHeight(ROBJ) validates source row names, including
%   compact positive/negative forms, or uses the first source column shape.

% Copyright 2026 The MathWorks, Inc.

if nargin < 2
    limits = rdata.internal.defaultLimits();
end
if nargin < 3
    state = rdata.internal.ParseState;
end
if nargin < 4
    shapeDepth = 0;
end
rows = rdata.internal.getAttribute(robj, "row.names");
if ~isempty(rows)
    state.reserveAllocation(64*numel(rows.Value),limits,"row-name-validation")
end
if isempty(rows) || rows.Type == "NILSXP"
    count = 0;
    if ~isempty(robj.Value)
        first = robj.Value{1};
        count = rdata.internal.sourceColumnHeight(first,struct(Limits=limits,State=state,ShapeDepth=shapeDepth));
        if ~isfinite(count)
            error("rdata:InvalidTableColumn", "The first column cannot establish a source row count.")
        end
    end
elseif rows.Type == "INTSXP" && numel(rows.Value) == 2 && rows.Missing(1) && ~rows.Missing(2)
    count = abs(double(rows.Value(2)));
elseif ismember(rows.Type, ["INTSXP", "STRSXP"]) && ...
        ~any(rows.Missing) && numel(unique(rows.Value)) == numel(rows.Value)
    count = numel(rows.Value);
else
    error("rdata:InvalidRowNames", "Data-frame row names must be valid labels or a compact row-count record.")
end
if count > limits.MaxVectorElements
    error("rdata:VectorTooLarge", "Data-frame row count exceeds the configured row/vector limit.")
end
end
