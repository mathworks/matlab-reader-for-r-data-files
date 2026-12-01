function dimensions = validateSparseSize(dimensions, numStored, limits)
%validateSparseSize - Check sparse dimensions and stored-entry budgets
%   DIMS = validateSparseSize(DIMS,N,LIMITS) validates two dimensions and
%   N stored entries without forming or allocating their dense product.

% Copyright 2026 The MathWorks, Inc.

if ~isnumeric(dimensions) || ~isreal(dimensions) || numel(dimensions) ~= 2 || ...
        any(~isfinite(dimensions) | dimensions < 0 | fix(dimensions) ~= dimensions)
    error("rdata:InvalidDimensions", "Sparse dimensions must be two nonnegative integers.")
end
if ~isnumeric(numStored) || ~isreal(numStored) || ~isscalar(numStored) || ...
        ~isfinite(numStored) || numStored < 0 || fix(numStored) ~= numStored
    error("rdata:InvalidLength", "Sparse stored-entry count must be a nonnegative integer.")
end
if any(dimensions > limits.MaxSparseDimension) || numStored > limits.MaxSparseStoredElements
    error("rdata:SparseTooLarge", "Sparse dimensions or stored entries exceed the configured limits.")
end
dimensions = double(dimensions(:).');
end
