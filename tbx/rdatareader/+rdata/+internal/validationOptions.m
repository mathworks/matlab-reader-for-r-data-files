function options = validationOptions(options)
%validationOptions - Supply shared limits and state to schema validation
%   OPTIONS = validationOptions(OPTIONS) retains the caller's parse state.

% Copyright 2026 The MathWorks, Inc.

if ~isfield(options,"Limits")
    options.Limits = rdata.internal.defaultLimits();
end
if ~isfield(options,"State")
    options.State = rdata.internal.ParseState();
end
end
