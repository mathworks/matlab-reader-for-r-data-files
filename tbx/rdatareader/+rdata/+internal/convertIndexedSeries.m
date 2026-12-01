function [value, descriptor] = convertIndexedSeries(robj, options)
%convertIndexedSeries - Convert xts/zoo without changing indexes or rows
%   [VALUE,DESCRIPTOR] = convertIndexedSeries(ROBJ,OPTIONS) returns one
%   column per series with its source index and interpretation metadata.

% Copyright 2026 The MathWorks, Inc.

spec = rdata.internal.validateIndexedSeries(robj, options);
if isfield(options, "State")
    options.State.reserveAllocation(64*spec.Rows + 256*spec.Columns, options.Limits)
end
sourceIndex = double(spec.IndexObject.Value(:));
index = sourceIndex;
anchor = "none";
switch spec.Index.Kind
    case "date"
        if spec.Index.EpochSeconds
            dates = datetime(sourceIndex, ConvertFrom="posixtime", TimeZone="UTC");
            index = datetime(year(dates), month(dates), day(dates));
            anchor = "UTC-date";
        else
            index = datetime(1970, 1, 1) + days(sourceIndex);
            anchor = "source-date";
        end
    case "posixct"
        index = datetime(sourceIndex, ConvertFrom="posixtime", TimeZone=spec.Index.TimeZone);
        anchor = "absolute-instant";
    case "period"
        index = rdata.internal.convertCalendarPeriods(sourceIndex, spec.Index.Periods, options);
        anchor = "period-start";
    otherwise
        % Ordinary numeric zoo coordinates have no calendar semantics.
        if spec.IndexObject.Type == "INTSXP" && options.IntegerType == "int32"
            index = spec.IndexObject.Value(:);
        end
end
if isdatetime(index) && any(~isfinite(index))
    error("rdata:InvalidTimeIndex", "Datetime cannot represent the source index coordinates.")
end
baseObject = robj;
baseObject.RClass = robj.RClass(~ismember(robj.RClass, ["xts", "zoo", "zooreg", "matrix", "array"]));
baseOptions = options;
baseOptions.AttachMetadata = false;
data = rdata.internal.convertRObject(baseObject, baseOptions);
data = reshape(data, spec.Rows, spec.Columns);
labels = strings(0, 1);
dimnames = rdata.internal.getAttribute(robj, "dimnames");
if ~isempty(dimnames) && dimnames.Type == "VECSXP" && numel(dimnames.Value) == 2 && dimnames.Value{2}.Type == "STRSXP"
    labels = dimnames.Value{2}.Value;
end
basis = "numeric";
units = "numeric-coordinate";
if spec.Index.EpochSeconds || spec.Index.Kind == "posixct"
    units = "epoch-seconds";
elseif spec.Index.Kind == "date"
    units = "epoch-days";
elseif spec.Index.Kind == "period"
    units = "fractional-year";
end
if isdatetime(index)
    basis = "calendar";
end
descriptor = struct(SourceClass=robj.RClass, SourceIndex=sourceIndex, IndexClass=spec.Index.Classes, ...
    IndexRType=spec.IndexObject.Type, SourceIndexUnits=units, ...
    TClass=spec.Index.Classes, TZone=spec.Index.SourceZone, ...
    Tsp=[], Frequency=spec.Frequency, TimeBasis=basis, PeriodAnchor=anchor, ...
    TimeZone=spec.Index.TimeZone, ColumnLabels=labels, Diagnostics=spec.Index.Diagnostics);
[value, descriptor] = rdata.internal.buildIndexedSeries(data, index, robj, descriptor, options);
end
