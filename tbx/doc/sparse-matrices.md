# Sparse R matrices

`Matrix::dgCMatrix` objects import as native MATLAB sparse double matrices.
The reader validates the S4 class, optional Matrix package attribute, and
compressed sparse column (CSC) slots before construction. Other sparse,
factorization, and unknown S4 classes require separate adapters.

```matlab
[S, metadata] = readrds("sparse-matrix.rds", MetadataDetail="full");
sourcePointers = metadata.Sparse.ColumnPointers;
sourceMissing = metadata.Sparse.MissingMask;
```

The required slots are integer `Dim`, `p`, and `i`, and real `x`. Dimensions
must be nonnegative and within the sparse limits. Column pointers must start
at zero, be nondecreasing, and end at the stored-entry count. Row indexes must
be in range and increase strictly inside each column. This check prevents a
sparse constructor from summing malformed duplicate entries. Invalid slots,
package declarations, or labels raise `rdata:InvalidSparseMatrix`; configured
resource limits retain their separate errors.

Empty columns, zero-size dimensions, stored NA/NaN/Inf values, and source
dimension labels survive import. Allocations depend on the column count and
stored-entry count, without forming a dense matrix or mask. `rdatainfo` reports
the logical source matrix dimensions and eligibility without constructing the
native sparse value.

The output preserves mathematical values. MATLAB can drop explicit stored
zeros, and cached R factorizations are retained only as source metadata. The
summary `Sparse` descriptor records `Size`, `StoredEntryCount`,
`ExplicitZeroCount`, and `HasCachedFactors`. Full detail adds source
`ColumnPointers` and `RowIndices` as doubles with zero-based source coordinates,
`SourceIndexBase=0`, and source-entry `MissingMask` and `NaNMask`. Full attribute
values retain the original CSC slots and cached factor data/diagnostics.

Root `Missing`, `MissingMask`, and `NaNMask` use **stored-entry order**, not the
logical matrix dimensions. `Dimensions` and full `DimNames` describe the
logical matrix. Sparse columns inside a table keep the same stored-entry mask
convention in variable metadata. Metadata requires the reader's second output
for a standalone sparse matrix because a native matrix has no table properties.

The verified source layout is Matrix 1.7.5. Symmetric `dsCMatrix`, triangular
`dtCMatrix`, logical, pattern, triplet, and row-compressed matrices are explicitly
unsupported. Unknown S4 objects can remain opaque diagnostics when their
complete serialized attributes were parsed; no R code or factorization runs.

<!-- Copyright 2026 The MathWorks, Inc. -->
