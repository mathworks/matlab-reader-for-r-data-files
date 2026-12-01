# Alternative R vector representations

R version 3 can serialize ALTREP vectors as a class/package/base-storage
identity, state, and attributes. The reader validates the complete three-field
identity before using its registry. A matching class name from a different
package does not select a base adapter.

Supported base classes are `compact_intseq`, `compact_realseq`, `wrap_integer`,
and `wrap_real`. Compact states require a real count/start/step triple, a
nonnegative bounded integral count, finite start/endpoint, and step +1 or -1.
Integer sequences stay integer storage and cannot include the reserved R NA
integer or leave its range. Real sequences stay doubles even when all values
fit in int32. `IntegerType` continues to govern ordinary integer conversion.

Verified wrappers copy the underlying stored vector and its actual NA/NaN masks
after validating the two integer cache flags and base type. Cached sort/NA
information does not sort, discard, or rewrite imported observations. Unknown
wrapped representations and unrecovered integer64 bits remain unsupported.

```matlab
[values, metadata] = readrds("compact-real.rds", IntegerType="int32");
identity = metadata.Altrep;
```

`Altrep` retains `ClassName`, `Package`, `BaseType`, `BaseTypeCode`,
`LayoutVersion`, `SerializationVersion`, `SourceWireType`, `StateType`, and a
compact `StateSummary` when interpreted. It remains available after native
materialization and in opaque diagnostics. Invalid identities/state fail with
`rdata:InvalidAltrepInfo` or `rdata:InvalidAltrepState`; expansion limits retain
their separate resource errors.

Deferred string conversion and arbitrary package, lazy-file, mapped, and
external-pointer-backed encodings remain `rdata:UnsupportedAltrep`. Deferred
formatting depends on R precision/locale settings; MATLAB string conversion is
not used as a substitute. Opaque/raw modes require complete parsed class,
state, and attribute boundaries. An unknown nested wire layout still fails
during parsing in every mode.

When R is available at the source, re-save with `saveRDS(x,file,version=2)` or
export materialized values and metadata. Version 2 avoids custom ALTREP but
does not make every object class supported or restore model execution.
Inspection can still materialize compact vectors under the existing limits.

Layouts were checked against released R 4.3/4.5 source and real R 4.6.1 fixtures.
Fixtures assert emitted class identity, storage, and independent v2/v3 value/NA
oracles rather than assuming a lazy expression remains ALTREP after writing.

<!-- Copyright 2026 The MathWorks, Inc. -->
