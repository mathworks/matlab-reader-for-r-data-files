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

R `POSIXlt` values become `datetime` arrays using MATLAB calendar and timezone
operations. Stored UTC offsets (`gmtoff`) retain either occurrence of a repeated
daylight-saving time. R missing values become `NaT` and are identified by
`metadata.Missing`. Only the first `tzone` entry is a region identifier; later
entries and the per-observation `zone` component are abbreviations, not portable
region identifiers. When the identifier is empty or absent, usable offsets
establish the instants and the output is displayed in UTC.

Missing offsets can be reconstructed from a named region when MATLAB's timezone
rules identify one instant. The available `isdst` flag selects standard or
daylight time. Unknown DST is sufficient outside an overlap; an overlap with
unknown DST, or two occurrences having the same DST flag, remains unsupported.
Older nine-component UTC/GMT records are supported without `gmtoff`.
Reconstruction requires extra work for each distinct civil day, so large imports
with missing offsets can take longer than records with stored offsets.

Valid leap-second components (`60 <= sec < 61`) are preserved when the leap second
is in MATLAB's installed leap-second table. An array containing any leap second
returns entirely with `TimeZone="UTCLeapSeconds"`, including ordinary times and
`NaT` values. Regional civil times are converted to UTC in that array. Fractional
seconds and elapsed-time differences retain the leap second. `posixtime` maps a
leap second to the same value as the following midnight, and regional datetime
zones cannot display `:60`; use the returned leap-aware array when that distinction
matters.

Missing region and offset information, unresolved overlaps, nonexistent regional
times, and leap seconds absent from MATLAB's table use `PreserveUnsupported`.
Resolve ordinary ambiguous times in R and save as `POSIXct` before importing.
Do not use POSIXct conversion to preserve leap seconds. Ragged or unbalanced
components, or stored offsets/DST flags that disagree with the declared zone,
raise `rdata:InvalidPosixlt`. Zone identifiers must be supported by MATLAB;
timezone database versions can differ between R and MATLAB.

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
