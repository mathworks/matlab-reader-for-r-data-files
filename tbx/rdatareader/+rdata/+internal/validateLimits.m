function limits = validateLimits(overrides)
%validateLimits - Normalize finite nonnegative importer budgets
%   LIMITS = validateLimits(OVERRIDES) fills omitted fields with defaults
%   and rejects invalid numeric budgets before allocation.

% Copyright 2026 The MathWorks, Inc.

arguments
    overrides (1,1) struct
end
limits = rdata.internal.defaultLimits();
names = fieldnames(overrides);
for k = 1:numel(names)
    name = names{k};
    value = overrides.(name);
    if ~isfield(limits, name) || ~isnumeric(value) || ~isreal(value) || ...
            ~isscalar(value) || ~isfinite(value) || value < 0 || fix(value) ~= value || value > flintmax
        error("rdata:InvalidLimit", "Importer limit '%s' must be an exact finite nonnegative integer.", name)
    end
    limits.(name) = double(value);
end
end
