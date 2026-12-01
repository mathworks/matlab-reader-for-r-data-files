# readrds

Read one object from an RDS file.

## Syntax

```matlab
value = readrds(filename) 
[value, metadata] = readrds(filename) 
```

`readrds` converts supported R&reg; objects to their natural MATLAB&reg;
representations. For example, R data frames become tables, named lists become
dictionaries, and character vectors become string arrays.

## Options

```matlab
value = readrds(filename, TextType="cellstr"); 
value = readrds(filename, IntegerType="int32"); 
value = readrds(filename, PreserveUnsupported="opaque"); 
```

`TextType` is `"string"` by default. `IntegerType` is `"double"` by default,
which represents missing R integers as `NaN`. `PreserveUnsupported` is
`"error"` by default; `"opaque"` returns a diagnostic placeholder and `"raw"`
returns an unstable internal representation.

R `bit64::integer64` vectors use eight-byte integer encodings inside REALSXP
storage. They become exact MATLAB `int64` values, including values beyond
double's exact integer range. `intmin("int64")` remains the reserved missing
sentinel. `IntegerType` applies to ordinary INTSXP integers and does not change
integer64 output. No R package is required when importing these files.

`UnmappedClassAction="warn"` (default) retains benign classed stored data and
warns once per import, aggregating class names and paths. `"error"` rejects
unmapped classes; `"storage"` keeps stored data without that warning. Metadata
labels these interpretations `storage-only`. Known dangerous representations,
corrupt class schemas, and unimplemented wire layouts cannot use storage mode
to bypass their required adapters or errors.

Opaque and raw modes require a completely parsed record. Unknown layouts,
including bytecode and persistent-hook records, raise
`rdata:UnsupportedSerializationType` in every mode. Runtime-object references
remain inert IDs; they do not restore a pointer, environment, or callable
function. Opaque diagnostics also report a `ReasonCode`.

`AttachMetadata=true` (default) attaches per-variable metadata to every
converted table, including nested tables. Set it to `false` to omit that
attached metadata. The separate second output is still returned if requested.

Missing logical values become `false`. With `TextType="cellstr"`, missing
and empty strings both become `''`. With `IntegerType="int32"`, missing
integers retain `intmin("int32")`. Use the separate metadata or a table's
`Properties.CustomProperties.RDataVariableMetadata.MissingMask` to distinguish
these cases. Double arrays use `NaN` for missing integers and reals; metadata
distinguishes an R missing real from an ordinary NaN.

Duplicate names in data frames, named lists, or workspaces raise
`rdata:DuplicateNames`. Empty, missing, or reserved table column names
(`:`, `Properties`, `Row`, `Variables`) raise `rdata:InvalidTableVariableName`.
Other names are preserved, including punctuation. Rename rejected columns or
list elements in R before saving the file.

The optional `metadata` output records the file format and the imported
object's R type, class, names, dimensions, encoding, missing-value mask, and
attributes.

Base R `ts`/`mts` values retain R's numeric index in a table by default.
`TsTimeBasis="calendar"` explicitly requests supported period-start row times.
See [time-series indexes](time-series.md) for frequencies, naming and metadata.

`MetadataDetail="full"` adds ordered child nodes and attribute values,
dimension labels, and diagnostics. Full metadata remains in the second output
with `AttachMetadata=false`; attached table trees are import snapshots.
See [source metadata](metadata.md) for the schema and cost.

`Missing` retains its legacy source-vector mask. `MissingMask` follows source
array dimensions, and `NaNMask` identifies ordinary NaNs separately from R NA.
Container nodes have an empty `MissingMask` rather than synthetic child flags.
Complex values additionally expose `RealMissingMask`, `ImagMissingMask`,
`RealNaNMask`, and `ImagNaNMask`, computed before MATLAB constructs the complex
array. These fields are empty when not applicable. Numeric output does not
promise preservation of every NaN payload. `MATLABType` names the actual
converted class and is also available in table variable metadata.

## See Also

[readrdata](readrdata.md), [rdata2table](rdata2table.md),
[rdatainfo](rdatainfo.md)

<!-- Copyright 2026 The MathWorks, Inc. -->
