function spec = validateTs(robj)
%validateTs - Validate an R ts/mts schema without creating its index
%   SPEC = validateTs(ROBJ) checks storage, shape, and the original tsp
%   triple. SPEC records the source observation/series counts and frequency.

% Copyright 2026 The MathWorks, Inc.

if ~ismember(robj.Type, ["INTSXP", "REALSXP", "LGLSXP", "CPLXSXP"]) || ...
        ~(isnumeric(robj.Value) || islogical(robj.Value)) || numel(robj.Dimensions) > 2
    error("rdata:InvalidTimeSeries", "R ts requires a supported atomic vector or two-dimensional matrix.")
end
if isempty(robj.Dimensions)
    rows = numel(robj.Value);
    columns = 1;
else
    rows = robj.Dimensions(1);
    columns = 1;
    if numel(robj.Dimensions) == 2
        columns = robj.Dimensions(2);
    end
end
tspObject = rdata.internal.getAttribute(robj, "tsp");
if isempty(tspObject) || ~ismember(tspObject.Type, ["INTSXP", "REALSXP"]) || ...
        ~isreal(tspObject.Value) || numel(tspObject.Value) ~= 3 || any(~isfinite(tspObject.Value))
    error("rdata:InvalidTimeSeries", "R ts requires one finite numeric tsp triple.")
end
tsp = double(tspObject.Value(:).');
if rows == 0 || columns == 0 || rows*columns ~= numel(robj.Value) || tsp(3) <= 0
    error("rdata:InvalidTimeSeries", "R ts has empty or inconsistent observations or frequency.")
end
expectedEnd = tsp(1) + (rows - 1)/tsp(3);
tolerance = max(1e-5/tsp(3), 16*eps(max(abs(tsp))));
if abs(expectedEnd - tsp(2)) > tolerance
    error("rdata:InvalidTimeSeries", "R tsp endpoints do not match the stored observation count.")
end
spec = struct(Rows=rows, Columns=columns, Tsp=tsp, Frequency=tsp(3), Tolerance=tolerance);
end
