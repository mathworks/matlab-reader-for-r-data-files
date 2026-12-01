function [value, type] = materializeCompactSequence(state, identity, limits, allocationState)
%materializeCompactSequence - Expand a validated base compact sequence
%   [VALUE,TYPE] = materializeCompactSequence(STATE,ID,LIMITS,BUDGET)
%   retains the registered integer/real type and rejects invalid arithmetic.

% Copyright 2026 The MathWorks, Inc.

if state.Type ~= "REALSXP" || ~isa(state.Value, "double") || numel(state.Value) ~= 3 || ...
        ~isempty(state.Dimensions) || any(state.Missing) || any(state.NaNMask)
    error("rdata:InvalidAltrepState", "Compact sequence state must be one ordinary real count/start/step triple.")
end
count = state.Value(1);
first = state.Value(2);
step = state.Value(3);
if ~isfinite(count) || count < 0 || fix(count) ~= count || ...
        ~isfinite(first) || ~isfinite(step) || ~ismember(step, [-1 1])
    error("rdata:InvalidAltrepState", "Compact sequence count/start/step do not match the supported contract.")
end
if count > limits.MaxVectorElements
    error("rdata:VectorTooLarge", "Compact sequence expansion exceeds the configured vector limit.")
end
last = first + max(0, count - 1)*step;
if ~isfinite(last)
    error("rdata:InvalidAltrepState", "Compact sequence endpoint arithmetic is not finite.")
end
type = identity.BaseType;
if type == "INTSXP" && (fix(first) ~= first || first <= double(intmin("int32")) || ...
        first > double(intmax("int32")) || last <= double(intmin("int32")) || last > double(intmax("int32")))
    error("rdata:InvalidAltrepState", "Compact integer sequence would leave the nonmissing R integer range.")
end
allocationState.reserveAllocation(24*count, limits)
value = first + (0:count - 1).'*step;
if type == "INTSXP"
    value = int32(value);
end
end
