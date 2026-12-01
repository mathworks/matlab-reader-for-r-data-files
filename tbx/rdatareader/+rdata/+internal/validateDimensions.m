function dimensions = validateDimensions(dimensions, numElements, limits)
%validateDimensions - Validate source dimensions before reshaping
%   DIMS = validateDimensions(DIMS,N,LIMITS) checks source dimensions
%   against N elements and returns a shape accepted by RESHAPE.

% Copyright 2026 The MathWorks, Inc.

if isempty(dimensions)
    dimensions = [numElements, 1];
    return
end
if ~isnumeric(dimensions) || ~isreal(dimensions) || ~isvector(dimensions) || ...
        any(~isfinite(dimensions) | dimensions < 0 | fix(dimensions) ~= dimensions)
    error("rdata:InvalidDimensions", "R dimensions must be finite nonnegative integers.")
end
dimensions = double(dimensions(:).');
if any(dimensions > limits.MaxVectorElements)
    error("rdata:InvalidDimensions", "An R dimension exceeds the configured dense-array limit.")
end
if any(dimensions == 0)
    elementCount = 0;
else
    elementCount = 1;
    for k = 1:numel(dimensions)
        if elementCount > numElements/dimensions(k)
            error("rdata:InvalidDimensions", "R dimensions do not match the stored element count.")
        end
        elementCount = elementCount*dimensions(k);
    end
end
if elementCount ~= numElements
    error("rdata:InvalidDimensions", "R dimensions do not match the stored element count.")
end
if isscalar(dimensions)
    dimensions(2) = 1;
end
end
