function value = validateTsibblePeriod(robj, options)
%validateTsibblePeriod - Decode verified tsibble period-start day counts
%   VALUE = validateTsibblePeriod(ROBJ) validates epoch-day storage and
%   yearmonth, fiscal yearquarter, or configured yearweek period anchors.

% Copyright 2026 The MathWorks, Inc.

if nargin < 2
    options = struct();
end
options = rdata.internal.validationOptions(options);
classes = robj.RClass;
period = classes(ismember(classes, ["yearmonth", "yearquarter", "yearweek"]));
if ~ismember(robj.Type, ["REALSXP", "INTSXP"]) || ~isreal(robj.Value) || isa(robj.Value, "int64") || ...
        ~isscalar(period) || any(~ismember(classes, [period; "vctrs_vctr"; "AsIs"]))
    error("rdata:InvalidClassPayload", "Tsibble periods require compatible classes and numeric epoch-day storage.")
end
rdata.internal.reserveManagedAllocation(options,256*numel(robj.Value) + 2048,"period-scratch")
options.State.recordMaterialization("period")
coordinates = double(robj.Value);
coordinates(robj.Missing) = NaN;
present = ~isnan(coordinates);
if any(~isfinite(coordinates(present)) | fix(coordinates(present)) ~= coordinates(present))
    error("rdata:InvalidTimeIndex", "Tsibble periods require integral finite epoch-day coordinates.")
end
value = datetime(1970, 1, 1) + days(coordinates);
dates = value(present);
if any(~isfinite(dates)) || any(hour(dates) ~= 0 | minute(dates) ~= 0 | second(dates) ~= 0)
    error("rdata:InvalidTimeIndex", "The source period days cannot be represented exactly.")
end
switch period
    case "yearmonth"
        valid = day(dates) == 1;
    case "yearquarter"
        start = periodSetting(robj, "fiscal_start", 12);
        valid = day(dates) == 1 & mod(month(dates)-start, 3) == 0;
    case "yearweek"
        start = periodSetting(robj, "week_start", 7);
        valid = mod(weekday(dates)+5, 7) + 1 == start;
    otherwise
        error("rdata:InvalidClassPayload", "The source period class is not recognized.")
end
if any(~valid)
    error("rdata:InvalidTimeIndex", "Epoch days do not match the declared tsibble period starts.")
end
end

function value = periodSetting(robj, name, maximum)
setting = rdata.internal.getAttribute(robj, name);
if isempty(setting) || ~ismember(setting.Type, ["INTSXP", "REALSXP"]) || ...
        ~isscalar(setting.Value) || ~isreal(setting.Value) || isa(setting.Value, "int64") || ...
        any(setting.Missing) || ~isfinite(setting.Value) || ...
        fix(setting.Value) ~= setting.Value || setting.Value < 1 || setting.Value > maximum
    error("rdata:InvalidTimeIndex", "The source period setting %s is invalid or absent.", name)
end
value = double(setting.Value);
end
