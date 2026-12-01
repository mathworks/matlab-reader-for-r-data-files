function [zone, assumed] = posixctTimeZone(robj)
%posixctTimeZone - Use the first source zone identifier or explicit UTC policy
%   [ZONE,ASSUMED] = posixctTimeZone(ROBJ) retains a declared display zone.
%   Missing/empty first entries use UTC, never later abbreviations.

% Copyright 2026 The MathWorks, Inc.

object = rdata.internal.getAttribute(robj, "tzone");
zone = "UTC";
assumed = true;
if ~isempty(object)
    if object.Type ~= "STRSXP" || any(ismissing(object.Value))
        error("rdata:InvalidTimeZone", "POSIXct tzone must be nonmissing text.")
    end
    if ~isempty(object.Value) && strlength(object.Value(1)) > 0
        zone = object.Value(1);
        assumed = false;
    end
end
try
    datetime(1970, 1, 1, TimeZone=zone);
catch failure
    error("rdata:InvalidTimeZone", "The POSIXct display zone cannot be represented: %s", failure.message)
end
end
