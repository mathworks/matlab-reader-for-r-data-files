# R package tables

## data.table

Real `data.table` objects import as MATLAB tables, preserving source column
types, missingness, names, and row order. Source `sorted` names become
`DataTable.Key`. The reader does not sort from these names or create a query
index. The `.internal.selfref` record is parsed completely and remains an
inert type/reference diagnostic; its pointer is never reconstructed.

```matlab
[T, metadata] = readrds("keyed-table.rds", MetadataDetail="full");
keyNames = metadata.DataTable.Key;
```

The verified secondary-index layout is an empty integer `index` attribute
with `__column` or `__column__column` attributes. `SecondaryIndexes` records
their source names and column names. Full detail includes the original
one-based `RowOrder` permutation; an empty full order is the source identity
representation. Summary does not populate row permutations. Unknown layouts
retain original attribute values in full metadata and expose
`rdata:UnsupportedIndexMetadata`. Declared keys and interpreted permutations
are validated; invalid declarations raise `rdata:InvalidDataTable`.

## tsibble

A `tsibble` imports as a table retaining every declared key and index column.
Repeated dates across entities remain separate rows. `Tsibble` metadata records
`IndexVariable`, `KeyVariables`, `IndexClass`, the source `Interval` name/value
record, `IsRegular`, original class, and informational grouping diagnostics.
Full detail also retains grouped source row positions and original key-table
attributes. No grouping cache, package method, missing row, or regularity is
reconstructed.

```matlab
[T, metadata] = readrds("panel.rds", MetadataDetail="full");
TT = rdata2table("panel.rds", OutputType="timetable");
```

Timetable output uses the declared index when `RowTimes` is unspecified and
retains key columns and duplicate row times. A conflicting explicit selector
raises `rdata:ConflictingRowTimes`. Numeric indexes retain tables; requesting a
timetable raises `rdata:NoncalendarTimeIndex`. Date and POSIXct indexes retain
their ordinary date/time semantics.

Tsibble `yearmonth`, `yearquarter`, and `yearweek` use source **epoch-day counts**,
distinct from zoo fractional-year indexes. They map to unzoned period-start
dates after validation. Yearmonth requires the first day; yearquarter checks
the declared `fiscal_start`; yearweek checks `week_start` (Monday=1 through
Sunday=7). These attributes remain in full source metadata. No date is inferred
from an ordinary integer sequence or numeric index. Invalid period grids raise
`rdata:InvalidTimeIndex`.

The verified schemas are data.table 1.18.6.1 and tsibble 1.2.0. Declared columns,
group-row coverage, and interval component types/regularity must match the
source schema. Malformed tsibble declarations raise `rdata:InvalidTsibble`;
unsupported index classes remain named unsupported diagnostics.

## Shared table shapes and metadata

Matrix columns keep the source first dimension, including one-row matrices
with several value columns, zero-row matrices, and zero-width columns. Named
list columns remain ordered cells with source names in metadata. Zero-column
tables keep their declared row count. Column-height mismatches raise
`rdata:InvalidTableColumn`; invalid row-name records raise
`rdata:InvalidRowNames`.

With attachment enabled, `Properties.UserData.RDataMetadata` carries the basic
package descriptor. Full detail also retains it in the source tree and the
reader's second output. Attachment can be disabled while keeping that second
output. Metadata remains an import snapshot after editing the returned table.

<!-- Copyright 2026 The MathWorks, Inc. -->
