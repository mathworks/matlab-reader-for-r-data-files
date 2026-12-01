# Troubleshooting

## Unsupported Compression

`rdata:UnsupportedCompression` means the file is compressed with bzip2, xz, or
zstd. The reader supports uncompressed and gzip-compressed R&reg; serialization
streams using documented MATLAB&reg; functionality. Re-save the file from R with
gzip or no compression:

```r
save(obj, file = "data.RData", compress = "gzip", version = 3)
saveRDS(obj, file = "data.rds", compress = "gzip", version = 3)
```

## Unsupported Serialization Format

`rdata:UnsupportedSerializationFormat` usually means the file uses R ASCII
serialization. Re-save with the default XDR binary format:

```r
saveRDS(obj, file = "data.rds", ascii = FALSE, version = 3)
```

## Unsupported R Object Type

`rdata:UnsupportedRType` means the file contains an R runtime object that this
reader does not reconstruct, such as a function, formula, environment, promise,
external pointer, or package-specific object with a fully parsed layout.

Use `rdatainfo(filename)` to inspect the file. If you still want to keep a
placeholder for unsupported objects, use:

```matlab
x = readrds(filename, PreserveUnsupported="opaque");
```

## Unsupported Serialization Layout

`rdata:UnsupportedSerializationType` means the reader cannot establish the
boundary of a record, such as bytecode, a persistent-hook record, or an unknown
type. The error identifies its type, serialization version, and one-based byte
position in the expanded input. Opaque and raw modes cannot recover that
layout. When R is available, export the supported data components separately.
See [serialization layouts](SERIALIZATION_LAYOUTS.md) for the supported inert
records and reference behavior.

## Resource Limits

`rdata:DecompressedDataTooLarge` means total expanded input exceeded its bound,
including concatenated gzip members or an uncompressed stream.
`rdata:AllocationLimitExceeded` means the conservative allocation/work budget
was exhausted. Invalid dimensions, logical codes, or factor codes are corruption
errors and cannot be rescued with opaque mode. See
[resource limits](RESOURCE_LIMITS.md) for the defaults and estimator scope.

## Missing Rscript During Tests

R is not required to import files. It is only used for fixture regeneration
and oracle tests. If `rdata:MissingRscript` occurs, either install R or set:

```matlab
setenv("RDATA_RSCRIPT", "path-to-Rscript")
```

## Name Changes

Original R names are retained, including spaces and punctuation. Duplicate
names raise `rdata:DuplicateNames`; no values are overwritten. Empty, missing,
or reserved table column names (`:`, `Properties`, `Row`, `Variables`) raise
`rdata:InvalidTableVariableName`. Rename those columns or list elements in R
before saving. There is no `VariableNamingRule` option.

## Metadata Differences from CSV Baselines

CSV, TSV, XLSX, and MAT comparison files often lose R-specific metadata such as
factor levels, classes, encodings, and R missing-value distinctions. Use the
metadata output from `readrds`, `readrdata`, or `rdatainfo` for R-specific
details.

<!-- Copyright 2026 The MathWorks, Inc. -->
