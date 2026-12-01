# Source metadata detail

`readrds`, `readrdata`, and `rdata2table` accept
`MetadataDetail="summary"` (default) or `MetadataDetail="full"`.
Summary retains the existing root fields and attribute name/type table. Full
detail adds an ordered source tree, attribute values, dimension labels, and
conversion diagnostics. The tree describes imported source data; editing or
sorting a MATLAB value does not update it.

Both detail levels include `TimeSeries`, `Sparse`, `DataTable`, and `Tsibble`.
Each field is empty when its adapter does not apply, so mixed workspace nodes
share one schema without discarding adapter information. Summary mode omits
`Children` and `AttributeValues`; detached metadata works in either mode.

Known inheritance chains are matched in source order. A custom subclass of a
safely interpretable base (such as Date, data.frame, or integer64) retains the
base value and original class vector, but reports `ConversionStatus="storage-only"`.
`UnmappedClassAction="warn"` names the unmapped subclasses, `"error"` rejects
them, and `"storage"` suppresses the warning. Conflicting known semantics fail
under every policy. Verified `AsIs` decorations do not add a loss diagnostic.

The same safe-base policy applies to yearmon/yearqtr and verified tsibble
yearmonth/yearquarter/yearweek periods. Unknown subclasses keep base period
values with storage-only diagnostics; strict mode rejects them. `AsIs` keeps
verified period semantics. Original classes/settings remain source metadata,
and conflicting period classes or malformed storage remain structural errors.

Parsing/materialization status precedes semantic class dispatch. A complete
foreign ALTREP carrying Date or another recognized class is still unsupported,
with identity and class attributes retained in opaque/raw output. Recognized
attributes do not make its inert state a numeric vector. Verified dgCMatrix
data candidates still receive slot validation; corrupt known ALTREP states and
unknown record layouts still fail under every preservation mode.

```matlab
[value, metadata] = readrds("data.rds", MetadataDetail="full");
childMetadata = metadata.Children(1).Metadata;
attributeValue = metadata.AttributeValues(1).Value;
```

## Full node fields

| Field | Meaning |
| --- | --- |
| Existing fields | Original R type/class/names/dimensions/encoding and legacy metadata retain their meanings |
| MATLABType | Actual converted MATLAB class |
| ConversionStatus | Native conversion, storage-only conversion, or opaque diagnostic |
| MissingMask | Source R NA mask in source array order and shape; container nodes have no synthetic mask |
| NaNMask | Ordinary floating-point NaNs, separate from R NA |
| RealMissingMask / ImagMissingMask | Complex component R NA masks |
| RealNaNMask / ImagNaNMask | Complex component ordinary NaN masks |
| DimNames | One cell per source dimension; string labels or empty for R NULL |
| DimNameLabels | Original names of the dimnames list, separate from axis labels |
| Children | Ordered records with Index, original Name, and child Metadata |
| AttributeValues | Ordered records with original Name, converted Value, and value Metadata |
| Diagnostics | Stable code, message, and source-object path for retained limitations |

Names in metadata can be empty, missing, repeated, or contain punctuation.
Children use source positions, so partially named lists remain discoverable
without inventing MATLAB struct fields. Dimension labels remain labels; they
are not dictionary keys. Existing primary-value duplicate-key and table-name
errors still apply.

Supported attribute values use the same conversion rules and options as data.
Fully parsed runtime values remain inert diagnostics. An arbitrary attribute
list with duplicate names retains ordered cells and original child names.
An attribute table with an unrepresentable column-name shape retains an opaque
diagnostic and ordered stored data. Corruption and resource errors propagate;
attribute diagnostics cannot rescue an unparseable stream or invalid required
conversion attribute. Reference IDs terminate runtime cycles.

## Tables and workspaces

With full detail and `AttachMetadata=true`, each imported table retains its
tree at `T.Properties.UserData.RDataMetadata.ObjectMetadata`, including nested
tables. Legacy table-level class/row names and
`T.Properties.CustomProperties.RDataVariableMetadata` remain available.
`rdata2table(...,OutputType="timetable")` retains the source tree and separates
the selected row-time variable metadata as before.

The full second output from `readrds` and `readrdata` remains available when
`AttachMetadata=false`. For `readrdata`, `metadata.Objects` contains one node
per saved object, with the same full-node schema for heterogeneous contents.
`rdata2table` has one output: requesting full detail with attachment disabled
returns no detached metadata. A one-output primitive/list read does not build
an otherwise detached tree; nested tables can still request their own tree.

## Cost and limits

Conversion collects child metadata alongside converted values. The tree builder
does not rerun child conversion. Attribute values are converted once for their
metadata location. Requested nodes and arrays use the shared conservative
allocation budget described in [resource limits](https://github.com/mathworks/matlab-reader-for-r-data-files/blob/main/docs/RESOURCE_LIMITS.md). Full
metadata can be substantially larger than a summary and is opt-in.

Full metadata preserves source masks even when primary conversion represents
logical NA as false, missing cellstr as empty character vectors, or integer64
NA as its int64 sentinel. These are source masks, not MATLAB `ismissing` rules.
Raw internal parser objects remain an unstable diagnostic representation and
are not the metadata API.

Sparse dgCMatrix masks follow source stored entries rather than the logical
matrix dimensions. Full `Sparse` metadata retains zero-based source CSC
coordinates, stored and zero counts, and entry NA/NaN masks. See
[sparse R matrices](sparse-matrices.md).

`DataTable` and `Tsibble` describe verified package keys/indexes and intervals.
Full attribute/child trees retain grouping and pointer diagnostics. Source
package behavior is not executed. See [R package tables](package-tables.md).

<!-- Copyright 2026 The MathWorks, Inc. -->
