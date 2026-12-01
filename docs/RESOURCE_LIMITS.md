# Resource limits and bounded gzip

The importer checks independent limits before reading or allocating from a
declared count. These are guardrails, not R format maxima or a guarantee that
every object below a ceiling fits the reader machine's memory.

| Internal limit | Default | Scope |
| --- | --- | --- |
| MaxCompressedBytes | 512 MiB | Actual input file bytes |
| MaxDecompressedBytes | 2 GiB | Total expanded bytes, including all gzip members |
| MaxVectorElements | 100 million | Dense vector elements and dimensions |
| MaxStringBytes | 256 MiB | Serialized character bytes, native encoding names, and gzip header text |
| MaxRecursionDepth | 256 | Nested serialization records |
| MaxObjectCount | 5 million | Parsed records |
| MaxReferenceCount | 5 million | Reference slots |
| MaxReferenceUses | 5 million | Reference resolutions |
| MaxEstimatedAllocationBytes | 4 GiB | Conservative cumulative allocation estimate |
| MaxSparseDimension | 100 million | Each sparse dimension, without a dense product |
| MaxSparseStoredElements | 100 million | Stored sparse entries |
| MaxGzipMembers | 10,000 | Concatenated-member work |
| MaxGzipBlocks | 100,000 | Total DEFLATE blocks across all members |

Limits are internal and configurable in lower-level tests through `Limits`.
No larger public profile is exposed. Invalid, fractional, nonfinite, complex,
negative, or inexact budgets raise `rdata:InvalidLimit` before parsing.

Version 3 native encoding names are checked against the string limit and
remaining input before reading. The shared budget reserves `8*N + 256` bytes
before copying/decoding the name; corrupt lengths retain their structural errors.

Long-vector high/low words are combined as uint64 and compared with the limit
before conversion to a MATLAB allocation count. Reader cursor/count checks use
remaining-byte subtraction and division before multiplication or indexing.
Integer, real, complex, raw, list, and string-vector readers check minimum
remaining bytes before allocating. These minima do not replace complete record
validation. Dimensions must match stored counts; zero sizes, source rank, and
dimension labels are validated independently. Sparse budgets never form a
dense dimension product. Logical storage and factor codes/levels are checked
rather than converted to valid values after corruption.

Schema validation and inspection share the import state. Before materializing
POSIXlt, the estimate reserves `1024*N + 4096` bytes for civil components,
masks, candidate/output datetimes, and temporaries. Period validation reserves
`256*N + 2048` before coordinates and calendar arrays. Yearmon/yearqtr grid
validation reserves `96*N + 2048` before numeric conversion, period coordinates,
and tolerance scratch. This charge also applies during classification,
inspection, and zoo period-index validation. These estimates are
conservative accounting terms, not measured heap sizes. Group coverage, sparse
validation, row-name validation, table output, and timetable output also reserve
shape-aware estimates before their managed allocations. Named internal stages
make injected-limit tests distinguish an early guard from a late failure.

Validated temporal values, sparse specifications, package descriptors, and
column missing masks are reused within an import. Inspection reuses the root
classification while collecting diagnostics; column metadata does not decode
POSIXlt again. The default allocation cap remains unchanged.

## Allocation estimate

One shared ParseState spans file reading, parsing, conversion, and requested
metadata. It charges input/header copies, vector containers and scratch arrays,
IR records, reference slots, native outputs, and metadata before those managed
allocations. The estimate is cumulative and conservative: it can include a
temporary allocation after that allocation has been released. Copy-on-write
sharing and MATLAB heap overhead are not measured exactly. An estimate cap is
not an exact process-memory measurement; the separate byte/count/depth limits
still apply. Unmanaged MATLAB/platform allocation failure remains possible.

`rdata:AllocationLimitExceeded` identifies this estimate or gzip work limit.
`rdata:VectorTooLarge`, `rdata:StringTooLarge`, `rdata:SparseTooLarge`, and the
reference/depth errors identify their respective bounds. Corrupt counts,
dimensions, logical values, and factor codes use separate stable errors.

## Gzip behavior

Gzip is decoded with independently implemented MATLAB operations following
RFC 1951 and RFC 1952. No Java, external executable, package code, or additional
MATLAB product is used at runtime. Stored, fixed, and dynamic DEFLATE blocks,
overlapping matches, optional header fields/header CRC, and concatenated gzip
members are handled. Each member has its own history and CRC; the total output
limit spans all members.

The block budget is checked before each block header and does not reset at a
member boundary. Excess block work raises `rdata:GzipWorkLimitExceeded`, including
streams with tiny or empty output. Fixed Huffman lookup tables are retained once
per decoder and reused; integrity and expanded-byte checks are unchanged.

The numeric kernel uses bounded scratch chunks of at most 64 KiB. It checks
each decoded literal/match against remaining expansion before writing; matches
retain exact overlap and the prior 32 KiB history. Cursor/bit state transfers
at chunk boundaries. Scratch and CRC batching estimates are reserved before
managed arrays, and retained output chunks still enter the shared budget.
These are allocation/work guardrails, not an OS memory or wall-clock quota.

The decoder checks the expanded-byte limit before every literal, match, or
stored-block append. It checks the allocation estimate before retaining an
output chunk and before joining chunks. The trailer ISIZE is a consistency
check modulo 2^32, never permission for an unbounded expansion. CRC, size,
truncation, reserved codes, invalid Huffman trees, and unavailable history
raise `rdata:InvalidHeader`. Over-limit expansion raises
`rdata:DecompressedDataTooLarge`. No temporary files are created.

Development fixtures use independent Python zlib streams and raw expected
bytes, plus actual R-generated gzip serialization files. Tests include all
block forms, mixed byte patterns, optional headers, concatenated members,
corrupt trailers/trees, and small injected limits. A shared state records actual
produced bytes so tests verify that failed expansion did not exceed its bound.

References: [RFC 1951](https://www.rfc-editor.org/rfc/rfc1951),
[RFC 1952](https://www.rfc-editor.org/rfc/rfc1952).

<!-- Copyright 2026 The MathWorks, Inc. -->
