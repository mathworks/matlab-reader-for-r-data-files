function spec = validateSeriesIndex(indexObject, isXts, options)
%validateSeriesIndex - Identify explicit R index units and display zone
%   SPEC = validateSeriesIndex(INDEXOBJECT,isXts) validates modern xts
%   metadata or ordinary zoo index classes without guessing units.
%   SPEC = validateSeriesIndex(INDEXOBJECT,isXts,OPTIONS) charges period
%   grid-validation scratch to the supplied shared allocation budget.

% Copyright 2026 The MathWorks, Inc.

if nargin < 3
    options = struct();
end

classes = indexObject.RClass;
sourceZone = strings(0, 1);
if isXts
    tclass = rdata.internal.getAttribute(indexObject, "tclass");
    if isempty(tclass) || tclass.Type ~= "STRSXP" || isempty(tclass.Value) || ...
            any(ismissing(tclass.Value) | strlength(tclass.Value) == 0)
        error("rdata:InvalidTimeIndex", "Modern xts indexes require explicit tclass metadata.")
    end
    classes = tclass.Value;
end
kind = "numeric";
periods = [];
if any(classes == "Date") && all(classes == "Date")
    kind = "date";
elseif any(classes == "POSIXct") && all(ismember(classes, ["POSIXct", "POSIXt"]))
    kind = "posixct";
elseif ~isXts && isscalar(classes) && ismember(classes, ["yearmon", "yearqtr"])
    kind = "period";
    periods = 12;
    if classes == "yearqtr"
        periods = 4;
    end
    rdata.internal.validateCalendarPeriods(indexObject.Value, periods, options);
elseif isXts || ~isempty(classes)
    error("rdata:UnsupportedTimeIndex", ...
        "The source index class has no validated temporal decoder: %s.", join(classes, ", "))
end
zone = "";
diagnostics = struct(Code=cell(0, 1), Message=cell(0, 1), Path=cell(0, 1));
zoneObject = rdata.internal.getAttribute(indexObject, "tzone");
if ~isempty(zoneObject)
    if zoneObject.Type ~= "STRSXP" || numel(zoneObject.Value) > 1 || any(ismissing(zoneObject.Value))
        error("rdata:InvalidTimeIndex", "Index tzone must be absent or one nonmissing zone string.")
    end
    sourceZone = zoneObject.Value;
end
if kind == "posixct"
    zone = "UTC";
    if isempty(sourceZone) || strlength(sourceZone) == 0
        diagnostics = struct(Code="rdata:AssumedTimeZone", ...
            Message="The source index has no display zone; UTC is the deterministic default.", Path="index");
    else
        zone = sourceZone;
    end
end
if ~isempty(sourceZone) && strlength(sourceZone) > 0
    try
        datetime(1970, 1, 1, TimeZone=sourceZone);
    catch failure
        error("rdata:InvalidTimeZone", "The declared index zone cannot be represented: %s", failure.message)
    end
end
spec = struct(Kind=kind, Classes=classes, SourceZone=sourceZone, TimeZone=zone, ...
    Periods=periods, EpochSeconds=isXts, Diagnostics=diagnostics);
end
