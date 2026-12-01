# Serialization parsing and inert diagnostics

Parsing a record and converting its stored data are separate operations. The
parser must establish a complete record boundary before conversion can return
an opaque diagnostic. Unsupported layouts fail during parsing in every
`PreserveUnsupported` mode; these modes do not recover a damaged stream.

The layouts below were checked against the R 4.3 and 4.5 release branches of
`src/main/serialize.c` (`WriteItem`, `ReadItem`, and the reference helpers).
The MATLAB implementation is independent of that GPL reference implementation.
Native binary remains restricted to the reader host's byte order.

| Record | Serialized payload order | Reference behavior | Conversion |
| --- | --- | --- | --- |
| NULL and pseudo-environments | Info word only | No new reference | NULL becomes empty; environments remain inert |
| Unbound/missing arguments | Info word only | No new reference | Inert diagnostic |
| Symbol | Character print-name record | Registered before print-name parsing | Used as a name or an inert record |
| Pairlist/language/dots/promise | Optional attributes, optional tag, CAR, CDR | No new reference | Pairlists support attributes/workspaces; other records remain inert |
| Closure | Optional attributes, environment, formals, body | No new reference | Inert diagnostic; body is not executed |
| Ordinary environment | Lock flag, enclosure, frame, hash table, attributes | Reserved before children | Inert diagnostic; self-references remain reference IDs |
| Package/namespace environment | Reserved zero word, length, character records | Reserved before names | Names only; no package or namespace resolution |
| External pointer | Protected object, tag, optional attributes | Reserved before children | Inert diagnostic; no pointer address is recreated |
| Weak reference | Optional attributes | Reserved before attributes | Inert diagnostic; no weak-reference relationship is recreated |
| Builtin/special | Name byte count, name bytes, optional attributes | No new reference | Name only; no function lookup or execution |
| S4/OBJSXP (historically S4SXP) | Optional attributes containing slots | No new reference | Inert until a validated class adapter is available |
| Atomic vector | Length, values, optional attributes | No new reference | Existing primitive conversion rules |
| Vector/expression list | Length, element records, optional attributes | No new reference | Lists convert; expression vectors remain inert |
| ALTREP | Class-info record, state record, attributes record | Child records follow ordinary rules | Only explicitly implemented identities materialize |
| Reference | Packed index, or extra index word when packed index is zero | Resolves an existing slot | Symbols resolve to names; runtime records retain an inert ID |
| Bytecode, persistent hooks, class/generic references, and unknown types | Unimplemented | No speculative registration or skipping | Parse-time `rdata:UnsupportedSerializationType` |

Scalar record names and enum values are not evidence that their payload layout
is implemented. Bytecode-specific language pseudo-records are rejected outside
a supported bytecode decoder. Corrupt lengths, references, attributes, and
truncation retain their corruption or resource error identifiers.

Unsupported-layout errors identify the numeric type, known name when available,
serialization version, and one-based byte position in the expanded input. For
gzip files this position refers to the decompressed bytes, not compressed file
coordinates. Inert diagnostics retain the existing `Unsupported`, `RType`,
`RClass`, and `Metadata` fields and add `ReasonCode`.

References to environments, external pointers, package/namespace environments,
and weak references remain inert even after their first record is complete.
This avoids copying or recursively expanding runtime-object graphs. They
cannot be used to execute a promise, evaluate a closure, load a package, or
restore an external pointer. Reference slots and uses have separate budgets.

Tests generate actual attributed closures, external pointers, environments
with cycles and an unevaluated promise, namespaces, package environments,
primitives, and S4 slots using base R and methods. Each combined fixture has
known scalar siblings before and after the diagnostic records, in serialization
versions 2 and 3, XDR and host-native binary, and plain/gzip files. Controlled
byte fixtures additionally cover invalid indexes, weak references, unsupported
layouts that resemble valid following records, truncation, and depth limits.

Format references:

- [R 4.3 serialization source](https://github.com/wch/r-source/blob/cd1c693cb78287f9c1826090ecedbcf90d6fd0c5/src/main/serialize.c)
- [R 4.5 serialization source](https://github.com/wch/r-source/blob/b4322f3207e8d99d9dc6e6fa6b80ad23c4dc2f5f/src/main/serialize.c)

<!-- Copyright 2026 The MathWorks, Inc. -->
