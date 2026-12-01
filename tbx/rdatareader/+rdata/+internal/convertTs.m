function [value, descriptor] = convertTs(robj, options)
%convertTs - Preserve R time coordinates and optional calendar conventions
%   [VALUE,DESCRIPTOR] = convertTs(ROBJ,OPTIONS) returns indexed data.
%   Numeric time coordinates are the default; calendar mode is explicit.

% Copyright 2026 The MathWorks, Inc.

spec = rdata.internal.validateTs(robj);
if isfield(options, "State")
    options.State.reserveAllocation(32*spec.Rows + 256*spec.Columns, options.Limits)
end
baseObject = robj;
baseObject.RClass = robj.RClass(~ismember(robj.RClass, ["ts", "mts", "matrix", "array"]));
baseOptions = options;
baseOptions.AttachMetadata = false;
data = rdata.internal.convertRObject(baseObject, baseOptions);
data = reshape(data, spec.Rows, spec.Columns);
sourceIndex = spec.Tsp(1) + (0:spec.Rows - 1).'/spec.Frequency;
index = sourceIndex;
anchor = "none";
if options.TsTimeBasis == "calendar"
    frequency = spec.Frequency;
    if ~ismember(frequency, [1 4 12])
        error("rdata:UnsupportedTimeBasis", "Calendar ts requires annual, quarterly, or monthly frequency.")
    end
    position = spec.Tsp(1)*frequency;
    if ~isfinite(position) || abs(position) > flintmax - spec.Rows
        error("rdata:UnsupportedTimeBasis", "Calendar period coordinates exceed exact supported arithmetic.")
    end
    tolerance = max(1e-5, 16*eps(abs(position)));
    if abs(position - round(position)) > tolerance
        error("rdata:UnsupportedTimeBasis", "R ts start does not lie on the selected calendar grid.")
    end
    position = round(position);
    calendarYear = floor(position/frequency);
    calendarMonth = mod(position, frequency)*(12/frequency) + 1;
    try
        index = datetime(calendarYear, calendarMonth, 1) + calmonths((0:spec.Rows - 1).'*(12/frequency));
    catch failure
        error("rdata:UnsupportedTimeBasis", "Calendar coordinates cannot be represented: %s", failure.message)
    end
    if any(~isfinite(index)) || day(index(1)) ~= 1 || month(index(1)) ~= calendarMonth || year(index(1)) ~= calendarYear
        error("rdata:UnsupportedTimeBasis", "Calendar coordinates do not preserve the requested period start.")
    end
    anchor = "period-start";
end
labels = strings(0, 1);
dimnames = rdata.internal.getAttribute(robj, "dimnames");
if ~isempty(dimnames) && dimnames.Type == "VECSXP" && numel(dimnames.Value) >= 2 && ...
        dimnames.Value{2}.Type == "STRSXP"
    labels = dimnames.Value{2}.Value;
end
descriptor = struct(SourceClass=robj.RClass, SourceIndex=sourceIndex, IndexClass="ts_numeric", ...
    Tsp=spec.Tsp, Frequency=spec.Frequency, TimeBasis=options.TsTimeBasis, ...
    PeriodAnchor=anchor, TimeZone="", ColumnLabels=labels);
[value, descriptor] = rdata.internal.buildIndexedSeries(data, index, robj, descriptor, options);
end
