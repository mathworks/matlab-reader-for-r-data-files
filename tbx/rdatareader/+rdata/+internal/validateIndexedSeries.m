function spec = validateIndexedSeries(robj, options)
%validateIndexedSeries - Validate stored xts/zoo shapes and index semantics
%   SPEC = validateIndexedSeries(ROBJ) checks the source schema without
%   constructing a table or changing observation/index order.
%   SPEC = validateIndexedSeries(ROBJ,OPTIONS) shares allocation limits
%   with period-index validation.

% Copyright 2026 The MathWorks, Inc.

if nargin < 2
    options = struct();
end

if ismember(robj.Type, ["STRSXP", "VECSXP", "RAWSXP"])
    error("rdata:UnsupportedRClass", "Character, list, and raw series require a separate observation adapter.")
end
if ~ismember(robj.Type, ["INTSXP", "REALSXP", "LGLSXP", "CPLXSXP"]) || ...
        ~(isnumeric(robj.Value) || islogical(robj.Value)) || numel(robj.Dimensions) > 2
    error("rdata:InvalidTimeSeries", "Indexed series require atomic numeric/logical data with at most two dimensions.")
end
rows = numel(robj.Value);
columns = 1;
if ~isempty(robj.Dimensions)
    rows = robj.Dimensions(1);
    if numel(robj.Dimensions) == 2
        columns = robj.Dimensions(2);
    end
end
if rows*columns ~= numel(robj.Value)
    error("rdata:InvalidTimeSeries", "Series dimensions do not match stored observations.")
end
indexObject = rdata.internal.getAttribute(robj, "index");
if ~isempty(indexObject) && ismember(indexObject.Type, ["STRSXP", "CPLXSXP", "VECSXP"])
    error("rdata:UnsupportedTimeIndex", "The source index storage requires a separate index adapter.")
end
if isempty(indexObject) || ~ismember(indexObject.Type, ["INTSXP", "REALSXP"]) || ...
        ~isreal(indexObject.Value) || isa(indexObject.Value, "int64") || ...
        numel(indexObject.Value) ~= rows || any(indexObject.Missing) || ...
        any(~isfinite(indexObject.Value)) || numel(indexObject.Dimensions) > 1
    error("rdata:InvalidTimeIndex", "The index must be a finite nonmissing numeric vector matching the series rows.")
end
isXts = any(robj.RClass == "xts");
indexSpec = rdata.internal.validateSeriesIndex(indexObject, isXts, options);
if isXts && (~isempty(rdata.internal.getAttribute(robj, ".indexCLASS")) || ...
        ~isempty(rdata.internal.getAttribute(robj, ".indexTZ")))
    error("rdata:UnsupportedTimeIndex", ...
        "Legacy xts index metadata requires validation from its source package version.")
end
frequency = [];
frequencyObject = rdata.internal.getAttribute(robj, "frequency");
if ~isempty(frequencyObject)
    if ~ismember(frequencyObject.Type, ["INTSXP", "REALSXP"]) || ~isscalar(frequencyObject.Value) || ...
            ~isreal(frequencyObject.Value) || any(frequencyObject.Missing) || ...
            ~isfinite(frequencyObject.Value) || frequencyObject.Value <= 0
        error("rdata:InvalidTimeSeries", "Series frequency must be one finite positive numeric value.")
    end
    frequency = double(frequencyObject.Value);
elseif any(robj.RClass == "zooreg")
    error("rdata:InvalidTimeSeries", "Zooreg requires its source frequency attribute.")
end
spec = struct(Rows=rows, Columns=columns, IndexObject=indexObject, Index=indexSpec, Frequency=frequency);
end
