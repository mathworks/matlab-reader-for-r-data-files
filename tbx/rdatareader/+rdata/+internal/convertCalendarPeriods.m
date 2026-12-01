function index = convertCalendarPeriods(coordinates, periods, options)
%convertCalendarPeriods - Convert explicit yearmon/yearqtr period starts
%   INDEX = convertCalendarPeriods(COORDINATES,PERIODS) returns unzoned
%   first-day dates using integer year/month arithmetic, retaining gaps.
%   INDEX = convertCalendarPeriods(COORDINATES,PERIODS,OPTIONS) charges
%   grid-validation scratch to the supplied shared allocation budget.

% Copyright 2026 The MathWorks, Inc.

if nargin < 3
    options = struct();
end
positions = rdata.internal.validateCalendarPeriods(coordinates, periods, options);
present = ~isnan(positions);
calendarYear = floor(positions(present)/periods);
calendarMonth = mod(positions(present), periods)*(12/periods) + 1;
index = NaT(size(coordinates));
try
    dates = datetime(calendarYear, calendarMonth, ones(size(calendarYear)));
catch failure
    error("rdata:InvalidTimeIndex", "Calendar periods cannot be represented: %s", failure.message)
end
if any(~isfinite(dates)) || any(year(dates) ~= calendarYear) || ...
        any(month(dates) ~= calendarMonth) || any(day(dates) ~= 1)
    error("rdata:InvalidTimeIndex", "Datetime cannot retain the requested calendar periods.")
end
index(present) = dates;
end
