function [value, descriptor] = convertSparseMatrix(robj, options, spec)
%convertSparseMatrix - Construct a sparse value from validated source CSC
%   [VALUE,DESCRIPTOR] = convertSparseMatrix(ROBJ,OPTIONS) preserves sparse
%   mathematical values and stored-entry metadata without densifying.

% Copyright 2026 The MathWorks, Inc.

if nargin < 3
    options = rdata.internal.validationOptions(options);
    spec = rdata.internal.validateSparseMatrix(robj,options.Limits,options.State);
end
numStored = numel(spec.RowIndices);
numColumns = spec.Size(2);
if isfield(options, "State")
    options.State.reserveAllocation(64*numStored + 24*(numColumns + 1) + 256, options.Limits)
end
pointers = double(spec.ColumnPointers);
rows = double(spec.RowIndices) + 1;
columns = zeros(0, 1);
if numColumns > 0
    columns = repelem((1:numColumns).', diff(pointers));
end
value = sparse(rows, columns, spec.ValueObject.Value, spec.Size(1), numColumns);
descriptor = struct(Size=spec.Size, StoredEntryCount=numStored, ...
    ExplicitZeroCount=nnz(spec.ValueObject.Value == 0), HasCachedFactors=spec.HasCachedFactors);
if options.MetadataDetail == "full"
    descriptor.ColumnPointers = pointers;
    descriptor.RowIndices = double(spec.RowIndices);
    descriptor.SourceIndexBase = 0;
    descriptor.MissingMask = spec.ValueObject.Missing;
    descriptor.NaNMask = spec.ValueObject.NaNMask;
end
end
