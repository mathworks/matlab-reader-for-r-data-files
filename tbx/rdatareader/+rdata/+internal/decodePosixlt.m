function [value, missing] = decodePosixlt(robj, options)
%decodePosixlt - Establish absolute instants from balanced R civil times
%   [VALUE,MISSING] = decodePosixlt(ROBJ) validates component vectors and
%   resolves only source offsets or unique matching zone/DST candidates.

% Copyright 2026 The MathWorks, Inc.

if nargin < 2
    options = struct();
end
options = rdata.internal.validationOptions(options);
required = ["sec", "min", "hour", "mday", "mon", "year", "wday", "yday", "isdst"];
if robj.Type ~= "VECSXP" || numel(robj.Names) ~= numel(robj.Value) || ...
        numel(unique(robj.Names)) ~= numel(robj.Names) || any(~ismember(required, robj.Names)) || ...
        any(~ismember(robj.Names, [required, "zone", "gmtoff"]))
    error("rdata:InvalidPosixlt", "POSIXlt requires unique named civil-time component vectors.")
end
count = numel(robj.Value{find(robj.Names == "sec", 1)}.Value);
rdata.internal.reserveManagedAllocation(options,1024*count + 4096,"posixlt-scratch")
options.State.recordMaterialization("posixlt")
components = zeros(count, numel(required));
masks = false(count, numel(required));
for k = 1:numel(required)
    component = robj.Value{robj.Names == required(k)};
    if ~ismember(component.Type, ["INTSXP", "REALSXP"]) || ~isreal(component.Value) || ...
            isa(component.Value, "int64") || numel(component.Value) ~= count || ~isempty(component.Dimensions)
        error("rdata:InvalidPosixlt", "POSIXlt components must be balanced undimensioned numeric vectors.")
    end
    components(:, k) = double(component.Value);
    masks(:, k) = component.Missing;
end
missing = all(masks(:, 1:6), 2);
if any(any(masks(:, 1:6), 2) & ~missing)
    error("rdata:InvalidPosixlt", "POSIXlt has partially missing required civil-time components.")
end
present = ~missing;
civil = components(present, :);
if any(~isfinite(civil(:, 1:6)), "all") || any(civil(:, 1) < 0) || ...
        any(civil(:, 2) < 0 | civil(:, 2) > 59 | civil(:, 3) < 0 | civil(:, 3) > 23 | ...
        civil(:, 4) < 1 | civil(:, 4) > 31 | civil(:, 5) < 0 | civil(:, 5) > 11) || ...
        any(fix(civil(:, 2:6)) ~= civil(:, 2:6), "all")
    error("rdata:InvalidPosixlt", "POSIXlt civil fields are nonfinite or outside their supported ranges.")
end
if any(civil(:, 1) >= 60)
    error("rdata:UnsupportedDateTime", "POSIXlt leap-second normalization is not supported.")
end
for k = 7:9
    known = present & ~masks(:, k);
    allowed = [0 6];
    if k == 8
        allowed = [0 365];
    elseif k == 9
        allowed = [-1 1];
    end
    if any(~isfinite(components(known, k)) | fix(components(known, k)) ~= components(known, k) | ...
            components(known, k) < allowed(1) | components(known, k) > allowed(2))
        error("rdata:InvalidPosixlt", "POSIXlt weekday/year-day/DST fields are invalid.")
    end
end
offsets = NaN(count, 1);
offsetIndex = find(robj.Names == "gmtoff");
if ~isempty(offsetIndex)
    offset = robj.Value{offsetIndex};
    if ~ismember(offset.Type, ["INTSXP", "REALSXP"]) || ~isreal(offset.Value) || ...
            isa(offset.Value, "int64") || numel(offset.Value) ~= count
        error("rdata:InvalidPosixlt", "POSIXlt offsets must be a balanced numeric vector.")
    end
    offsets = double(offset.Value);
    offsets(offset.Missing) = NaN;
    if any(present & (~isnan(offsets) & (~isfinite(offsets) | fix(offsets) ~= offsets | abs(offsets) > 86400)))
        error("rdata:InvalidPosixlt", "POSIXlt UTC offsets must be finite integral seconds within one day.")
    end
end
zoneIndex = find(robj.Names == "zone");
if ~isempty(zoneIndex)
    zoneComponent = robj.Value{zoneIndex};
    if zoneComponent.Type ~= "STRSXP" || numel(zoneComponent.Value) ~= count
        error("rdata:InvalidPosixlt", "POSIXlt zone abbreviations must be a balanced text vector.")
    end
end
[zone, declaredZone] = posixltZone(robj, present, offsets);
value = NaT(count, 1, TimeZone=zone);
wall = datetime(civil(:, 6)+1900, civil(:, 5)+1, civil(:, 4), civil(:, 3), civil(:, 2), civil(:, 1), TimeZone="UTC");
if ~all(matchesCivil(wall, civil(:, 1:6)))
    error("rdata:InvalidPosixlt", "POSIXlt calendar fields would require date normalization.")
end
positions = find(present);
for k = 1:numel(positions)
    row = positions(k);
    daylight = components(row, 9);
    if masks(row, 9)
        daylight = -1;
    end
    value(row) = resolveCivil(wall(k), civil(k, 1:6), zone, offsets(row), daylight, declaredZone);
end
end

function [zone, declared] = posixltZone(robj, present, offsets)
object = rdata.internal.getAttribute(robj, "tzone");
zone = "";
if ~isempty(object)
    if object.Type ~= "STRSXP" || any(ismissing(object.Value))
        error("rdata:InvalidTimeZone", "POSIXlt tzone must contain nonmissing text.")
    end
    if ~isempty(object.Value)
        zone = object.Value(1);
    end
end
declared = strlength(zone) > 0;
if ~declared
    if any(present & isnan(offsets))
        error("rdata:UnspecifiedTimeZone", "POSIXlt has no zone identifier or reliable offset for its civil times.")
    end
    % Reliable offsets establish instants; missing display zones use UTC.
    zone = "UTC";
end
try
    datetime(1970, 1, 1, TimeZone=zone);
catch failure
    error("rdata:InvalidTimeZone", "The POSIXlt zone cannot be represented: %s", failure.message)
end
end

function result = resolveCivil(wall, fields, zone, offset, daylight, declaredZone)
if ~isnan(offset)
    result = wall - seconds(offset);
    result.TimeZone = zone;
    if declaredZone && (~matchesCivil(result, fields) || abs(seconds(tzoffset(result))-offset) > 1e-6 || ...
            (daylight >= 0 && isdst(result) ~= logical(daylight)))
        error("rdata:InconsistentTimeZone", "POSIXlt offset/DST fields disagree with the declared zone.")
    end
    return
end
fixed = ismember(zone, ["UTC", "GMT", "Etc/UTC", "Etc/GMT"]) || ...
    startsWith(zone, "Etc/GMT") || ~isempty(regexp(zone, "^[+-][0-9]{2}:[0-9]{2}$", "once"));
regional = ismember(zone, ["Europe/London", "America/New_York", "Australia/Lord_Howe"]) && ...
    year(wall) >= 1970 && year(wall) <= 2100;
if ~fixed && ~regional
    error("rdata:UnsupportedDateTime", "This offsetless regional history requires a reliable source gmtoff.")
end
probes = wall + hours((-48:48).');
probes.TimeZone = zone;
offsets = unique(seconds(tzoffset(probes)));
candidates = wall - seconds(offsets);
candidates.TimeZone = zone;
valid = matchesCivil(candidates, fields);
if ~any(valid)
    error("rdata:NonexistentTime", "The POSIXlt civil time does not exist under the declared zone rules.")
end
if daylight >= 0
    valid = valid & isdst(candidates) == logical(daylight);
end
if nnz(valid) ~= 1
    error("rdata:AmbiguousTime", "POSIXlt does not identify a unique instant from its zone and DST fields.")
end
result = candidates(valid);
end

function valid = matchesCivil(values, fields)
valid = isfinite(values) & year(values) == fields(:, 6)+1900 & month(values) == fields(:, 5)+1 & ...
    day(values) == fields(:, 4) & hour(values) == fields(:, 3) & minute(values) == fields(:, 2) & ...
    abs(second(values)-fields(:, 1)) < 1e-6;
end
