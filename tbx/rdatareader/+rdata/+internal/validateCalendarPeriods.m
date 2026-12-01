function positions = validateCalendarPeriods(coordinates, periods, options)
%validateCalendarPeriods - Validate exact fractional-year period positions
%   POSITIONS = validateCalendarPeriods(COORDINATES,PERIODS) checks the
%   selected calendar grid before rounding. Missing coordinates stay NaN.
%   POSITIONS = validateCalendarPeriods(COORDINATES,PERIODS,OPTIONS) uses
%   the shared allocation budget before constructing numeric scratch.

% Copyright 2026 The MathWorks, Inc.

if nargin < 3
    options = struct();
end
rdata.internal.reserveManagedAllocation(options, ...
    96*numel(coordinates) + 2048, "period-grid-scratch")
coordinates = double(coordinates);
positions = coordinates*periods;
finite = ~isnan(positions);
if any(~isfinite(positions(finite))) || any(abs(positions(finite)) > flintmax)
    error("rdata:InvalidTimeIndex", "Calendar period coordinates exceed exact supported arithmetic.")
end
tolerance = max(1e-5, 16*eps(abs(positions(finite))));
if any(abs(positions(finite)-round(positions(finite))) > tolerance)
    error("rdata:InvalidTimeIndex", "Fractional-year coordinates do not lie on the declared period grid.")
end
positions = round(positions);
end
