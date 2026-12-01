# rdatainfo

Inspect an R&reg; data file from MATLAB&reg; without converting its values.

## Syntax

```matlab 
info = rdatainfo(filename) 
``` 

`info` reports the detected file type, compression, serialization format and
version, writer version, minimum reader version, and native encoding.

`info.Objects` is a table that summarizes top-level objects with their name,
R type, R class, size, and whether the representation is recognized. This is
useful for deciding whether to import a file with `readrds`, `readrdata`, or
`rdata2table`.

The additive `ConversionStatus` and `Diagnostic` columns distinguish native,
storage-only, unsupported, and invalid top-level schemas. `Supported` describes
top-level eligibility, not proof of an entire nested conversion. `Warnings`
lists retained class interpretation limits with source paths. Inspection parses
under the resource limits but does not construct native tables or models.

## See Also

Known table column shapes and row names are checked during inspection without
converting the columns. Matrix/array first axes, list-column lengths, nested
frame heights, and POSIXlt logical lengths are respected. A completely parsed
table with inconsistent heights reports `Supported=false`,
`ConversionStatus="invalid"`, and `Diagnostic="rdata:InvalidTableColumn"`.
Invalid row names report `rdata:InvalidRowNames`. This top-level schema check
does not guarantee conversion of unsupported nested values.

[readrds](readrds.md), [readrdata](readrdata.md),
[rdata2table](rdata2table.md)

<!-- Copyright 2026 The MathWorks, Inc. -->
