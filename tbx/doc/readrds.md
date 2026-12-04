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

Selected base R ALTREP vectors are supported: compact integer/real sequences and
ordinary integer/real wrappers. Storage types and source missing masks are retained.
Unknown classes, foreign-package implementations, and deferred strings remain
unsupported. Saving with R serialization version 2 can materialize such vectors.

R `bit64::integer64` values always return exact MATLAB `int64`, independently
of `IntegerType`. Values above 2^53 retain their integer bits. R NA is represented
by `intmin("int64")`; the existing metadata missing mask identifies it. Names
and dimensions are preserved. This also applies to integer64 columns in data
frames and objects in R workspaces. No bit64 installation is needed at runtime.

R `POSIXlt` values become `datetime` arrays. The reader uses MATLAB calendar
and POSIX-time conversion with R's stored UTC offsets (`gmtoff`), retaining
fractional seconds and either occurrence of a repeated daylight-saving time.
R missing values become `NaT` and are identified by `metadata.Missing`.
Only the first `tzone` entry identifies the display zone; later entries are
abbreviations. When that identifier is empty or absent, usable offsets establish
the instants and the output is displayed in UTC.

Older nine-component UTC/GMT records are supported without `gmtoff`.
Regional records with unknown offsets, ragged or unbalanced components, and
leap-second values are not reconstructed. Convert them to `POSIXct` in R before
saving. For unknown offsets or leap-second values, `PreserveUnsupported` applies.
Invalid components or a disagreement between stored offsets/DST flags and
MATLAB's rules for the declared zone raise `rdata:InvalidPosixlt`.
Zone identifiers must be supported by MATLAB; timezone database versions can
differ between R and MATLAB.

```matlab
value = readrds(filename, TextType="cellstr"); 
value = readrds(filename, IntegerType="int32"); 
value = readrds(filename, PreserveUnsupported="opaque"); 
```

`TextType` is `"string"` by default. `IntegerType` is `"double"` by default,
which represents missing R integers as `NaN`. `PreserveUnsupported` is
`"error"` by default; `"opaque"` returns a diagnostic placeholder and `"raw"`
returns an unstable internal representation.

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

## See Also

[readrdata](readrdata.md), [rdata2table](rdata2table.md),
[rdatainfo](rdatainfo.md)

<!-- Copyright 2026 The MathWorks, Inc. -->
