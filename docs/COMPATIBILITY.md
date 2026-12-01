# Requirements and Compatibility

MATLAB&reg; Reader for R&reg; Data Files is implemented entirely in MATLAB.

## Requirements

- MATLAB R2023a or later
- Windows, Linux, or macOS
- No additional MATLAB products or third-party software required

R is not required to import data. The same MATLAB reader handles supported
files across platforms without external executables or compiled extensions.

## File formats

The reader supports binary XDR and native R serialization, versions 2 and 3,
in `.rds`, `.rda`, `.RData`, and `.Rdata` files. File type and compression are
detected from the contents. Uncompressed and gzip files are supported.
ASCII serialization and bzip2/xz compression are detected but unsupported.

## Data and class support

Common analytical data convert to MATLAB arrays, strings, categoricals,
datetimes, durations, tables, timetables, sparse matrices, and dictionaries.
Supported representations include:

- Logical, integer, real, complex, character, and raw vectors and arrays.
- Factors, dates, POSIXct, supported POSIXlt, and difftime values.
- Lists, data frames, tibbles, and supported data.table/tsibble representations.
- Base R ts/mts and supported xts/zoo/zooreg indexes, including period types.
- Exact bit64 integer64 values and Matrix dgCMatrix sparse storage.
- Selected verified ALTREP representations.

Support depends on the stored representation and class semantics. See
[time series](../tbx/doc/time-series.md),
[date/time values](../tbx/doc/date-time-values.md),
[package tables](../tbx/doc/package-tables.md),
[sparse matrices](../tbx/doc/sparse-matrices.md), and
[alternative vectors](../tbx/doc/alternative-vectors.md) for class-specific limits.

## Preservation and limitations

Source NA/NaN distinctions, class vectors, encodings, dimensions, names, and
attributes are retained in metadata where supported. Some MATLAB conversions
are lossy; use source missing masks to distinguish those cases. Detailed
metadata is optional, and unsupported class behavior can be rejected or
reported as retained storage according to the selected conversion policy.

R functions, environments, promises, external pointers, and other runtime
objects are never reconstructed or executed. Opaque placeholders describe
unsupported complete records; raw output is an unstable diagnostic format.
Unknown serialization layouts fail during parsing. Model data import does
not create executable prediction models; see [model scope](MODEL_ADAPTERS.md).

Files are processed in memory with bounded decompression and independent
byte, element, depth, reference, and allocation limits. A file below one
limit can still exceed another limit or available memory. Large compressed
files can take substantially longer than native decompression and can use
much more memory than their on-disk size. See [resource limits](RESOURCE_LIMITS.md)
and [performance considerations](../tests/performance/README.md).

<!-- Copyright 2026 The MathWorks, Inc. -->
