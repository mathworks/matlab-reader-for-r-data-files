function spec = validateSparseMatrix(robj, limits, state)
%validateSparseMatrix - Validate exactly Matrix dgCMatrix source slots
%   SPEC = validateSparseMatrix(ROBJ,LIMITS) checks canonical CSC storage,
%   slot types, dimensions, labels, and budgets without a dense allocation.

% Copyright 2026 The MathWorks, Inc.

if nargin < 2
    limits = rdata.internal.defaultLimits();
end
if nargin < 3
    state = rdata.internal.ParseState;
end
if robj.Type ~= "OBJSXP" || ~isscalar(robj.RClass) || robj.RClass ~= "dgCMatrix"
    error("rdata:InvalidSparseMatrix", "DgCMatrix requires one S4 class and canonical CSC slots.")
end
classObject = rdata.internal.getAttribute(robj, "class");
package = rdata.internal.getAttribute(classObject, "package");
if ~isempty(package) && (package.Type ~= "STRSXP" || ~isscalar(package.Value) || package.Value ~= "Matrix")
    error("rdata:InvalidSparseMatrix", "DgCMatrix declares an inconsistent source package.")
end
dimensions = requiredSlot(robj, "Dim", "INTSXP");
pointerObject = requiredSlot(robj, "p", "INTSXP");
rowObject = requiredSlot(robj, "i", "INTSXP");
valueObject = requiredSlot(robj, "x", "REALSXP");
if numel(dimensions.Value) ~= 2 || any(dimensions.Missing) || any(dimensions.Value < 0) || ...
        ~isa(valueObject.Value, "double") || ~isreal(valueObject.Value)
    error("rdata:InvalidSparseMatrix", "Sparse dimensions or real stored-value slots are invalid.")
end
numStored = numel(valueObject.Value);
matrixSize = rdata.internal.validateSparseSize(dimensions.Value, numStored, limits);
if numel(pointerObject.Value) ~= matrixSize(2) + 1 || numel(rowObject.Value) ~= numStored || ...
        any(pointerObject.Missing) || any(rowObject.Missing)
    error("rdata:InvalidSparseMatrix", "Sparse pointer/index lengths or missing codes are invalid.")
end
state.reserveAllocation(128*(numStored + numel(pointerObject.Value)) + 2048,limits,"sparse-validation")
pointers = pointerObject.Value(:);
rows = rowObject.Value(:);
if pointers(1) ~= 0 || pointers(end) ~= numStored || any(pointers(2:end) < pointers(1:end-1)) || ...
        any(rows < 0 | rows >= matrixSize(1))
    error("rdata:InvalidSparseMatrix", "CSC pointers must span stored entries and row indexes must be in bounds.")
end
badAdjacent = rows(2:end) <= rows(1:end-1);
boundaries = pointers(2:end-1);
boundaries = boundaries(boundaries > 0 & boundaries < numStored);
badAdjacent(boundaries) = false;
if any(badAdjacent)
    error("rdata:InvalidSparseMatrix", "CSC row indexes must increase strictly within each column.")
end
labelsObject = rdata.internal.getAttribute(robj, "Dimnames");
labels = cell(2, 1);
if ~isempty(labelsObject) && labelsObject.Type ~= "NILSXP"
    if labelsObject.Type ~= "VECSXP" || numel(labelsObject.Value) ~= 2
        error("rdata:InvalidSparseMatrix", "Sparse Dimnames must contain two label vectors or NULL.")
    end
    for k = 1:2
        axis = labelsObject.Value{k};
        if axis.Type ~= "NILSXP"
            if axis.Type ~= "STRSXP" || numel(axis.Value) ~= matrixSize(k)
                error("rdata:InvalidSparseMatrix", "Sparse labels do not match their source dimension.")
            end
            labels{k} = axis.Value(:);
        end
    end
end
factors = rdata.internal.getAttribute(robj, "factors");
spec = struct(Size=matrixSize, ColumnPointers=pointers, RowIndices=rows, ValueObject=valueObject, ...
    DimNames={labels}, HasCachedFactors=~isempty(factors) && ~isempty(factors.Value));
end

function slot = requiredSlot(robj, name, type)
slot = rdata.internal.getAttribute(robj, name);
if isempty(slot) || slot.Type ~= type || ~isempty(slot.Dimensions)
    error("rdata:InvalidSparseMatrix", "Sparse slot %s must use an undimensioned %s vector.", name, type)
end
end
