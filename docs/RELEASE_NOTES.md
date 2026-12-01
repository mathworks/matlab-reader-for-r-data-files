# Release Notes

## 0.2.0

- Import more analytical R&reg; types and classes, including supported POSIXlt,
  package tables, period types, and selected ALTREP representations.
- Work with financial and econometric time series from ts/mts and xts/zoo/zooreg,
  retaining source indexes, duplicate times, units, and display zones. Use tables
  or timetables with explicit calendar conversion where supported.
- Convert bit64 integer64 values to exact MATLAB&reg; int64 without floating-point
  rounding, retaining the source missing-value sentinel.
- Import Matrix dgCMatrix objects as sparse matrices while preserving stored-entry
  missing masks, dimensions, labels, and source CSC metadata.
- Preserve richer attributes and recursive metadata, including source class
  vectors, dimensions, encodings, ordered children, and actual MATLAB types.
- Distinguish R missing values from ordinary NaNs, including complex-component
  masks, and retain source masks for lossy conversions.
- Choose warn, error, or storage policies for unmapped classes and use opaque/raw
  diagnostics to retain completely parsed unsupported R records without executing them.
- Enforce resource limits before allocation and use bounded MATLAB-only gzip
  decompression with integrity checks and independent work/expansion limits.
- Improve parsing and string-processing allocation efficiency and bounded gzip
  throughput for measured numeric/string workloads. Large compressed imports can
  still be substantially slower than native decompression.

Requirements: MATLAB R2023a or later on Windows, Linux, or macOS. No additional
MATLAB products or third-party software are required.

See [compatibility](COMPATIBILITY.md), [resource limits](RESOURCE_LIMITS.md), and
[performance considerations](../tests/performance/README.md) for functional limits.

## 0.1.2

- Update release compatibility and File Exchange installation instructions.

## 0.1.1

- Include the README in the toolbox and make its links work outside a source
  checkout for File Exchange installation.

## 0.1.0

Initial release of MATLAB Reader for R Data Files, with RDS/workspace
imports, common analytical conversions, source metadata, and searchable help.

<!-- Copyright 2026 The MathWorks, Inc. -->
