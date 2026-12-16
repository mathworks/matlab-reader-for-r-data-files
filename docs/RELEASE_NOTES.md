# Release Notes

## Unreleased

- Import balanced POSIXlt civil times as MATLAB datetimes, retaining stored
  UTC offsets, fractional seconds, missing values, and repeated DST times.
  Reconstruct missing offsets when the region and DST information identify one
  instant, and preserve valid leap seconds in UTCLeapSeconds arrays.

- Import verified base R compact real sequences and integer/real ALTREP wrappers;
  retain existing compact integer sequences, registered types, and missing values.

- Import bit64 integer64 identifiers and counters as exact MATLAB int64 values,
  preserving values above 2^53, the R NA sentinel, names, and dimensions.

## 0.1.1

- Include the README and its package metadata reference in the toolbox for
  File Exchange publication.
- Make packaged README links work outside the source checkout.
- Verify README content and metadata before publishing a package.

## 0.1.0

Initial release of MATLAB&reg; Reader for R&reg; Data Files.

- Import RDS objects and RData/RDA workspaces without running R.
- Convert analytical vectors, arrays, factors, dates, lists, and data frames.
- Inspect serialization metadata and unsupported objects.
- Preserve missing-value metadata, including separate timetable row-time
  metadata.
- Reject duplicate and unrepresentable table names explicitly to prevent
  silent data loss.
- Include an interactive Getting Started guide and searchable HTML help.

Requires MATLAB R2025a or later. Supports uncompressed/gzip binary XDR and
native serialization, versions 2 and 3. See [README.md](../README.md) for the
support matrix and limitations, and [COMPATIBILITY.md](COMPATIBILITY.md) for
validation details.

<!-- Copyright 2026 The MathWorks, Inc. -->
