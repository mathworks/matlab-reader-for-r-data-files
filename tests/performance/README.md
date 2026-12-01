# Performance Considerations and Benchmarks

MATLAB&reg; Reader for R&reg; Data Files imports supported data entirely in MATLAB.
Performance depends on compression, data types, shapes, attributes, and the
requested metadata. No additional runtime software is required.

## Import considerations

The reader uses a shared serialization buffer and reduces intermediate copies
when parsing numeric and character data. Bounded gzip decoding processes numeric
chunks and batches CRC contributions, improving throughput for measured workloads.
These improvements are workload-specific rather than guarantees for every file.

Large compressed files can still be substantially slower than native gzip
decompression. Low-compression numeric data can make the bounded decoder the
dominant cost. Allow additional processing time; when storage permits, saving
uncompressed binary R files can avoid decompression work.

Expanded data, parsed representations, converted values, and metadata can coexist
in memory. On-disk file size is not an estimate of peak memory. Full metadata can
increase time and memory use; use summary metadata and disable table attachment
when those details are unnecessary. Limits are guardrails rather than memory or
wall-clock guarantees. See [resource limits](../../docs/RESOURCE_LIMITS.md).

## Developer benchmarks

The runtime does not require R. Development fixture generation uses Rscript:
set RDATA_RSCRIPT to its executable path if it is not on PATH. Fixture files and
benchmark output are written under tempdir; retain detailed results separately
from public documentation and distributed archives.

From the development project, run:

```matlab
buildtool("perftest")
```

For selected numeric, mixed-table, string, nested, sparse, and ALTREP workloads:

```matlab
addpath("tests/performance")
measurements = measureImportBenchmarks;
```

Use Files, Modes, Samples, and ManifestFile to select a smaller run. Separate warm
elapsed measurements from profiling: profiler stage times include overhead and
can overlap through recursive calls. Allocation totals and whos sizes are not
peak process memory. On Windows&reg;, process peak working set is cumulative;
use a fresh MATLAB process for comparisons. Timing results are workload and
environment dependent and are not CI pass/fail thresholds.

<!-- Copyright 2026 The MathWorks, Inc. -->
