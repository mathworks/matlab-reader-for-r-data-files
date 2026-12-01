# R date and time values

R Date values count days since 1970-01-01 and import as unzoned MATLAB datetime
values. POSIXct values count epoch seconds and preserve absolute instants and
the declared display zone. The first `tzone` entry is the zone identifier;
later standard/daylight abbreviations do not replace an empty first entry.
Missing/empty POSIXct display zones use UTC with `rdata:AssumedTimeZone` in full
metadata and inspection. Invalid explicit identifiers raise
`rdata:InvalidTimeZone`.

## Balanced POSIXlt

POSIXlt stores named civil-time components. The reader supports balanced
`sec`, `min`, `hour`, `mday`, `mon`, `year`, `wday`, `yday`, and `isdst` vectors,
with optional balanced `zone` and `gmtoff` vectors. Months are zero-based and
years are offsets from 1900. Civil calendar ranges are validated without
normalizing invalid dates. Weekday and year-day remain informational.

```matlab
[times, metadata] = readrds("civil-times.rds", MetadataDetail="full");
sourceMissing = metadata.MissingMask;
```

Reliable per-row `gmtoff` seconds east of UTC establish the absolute instant.
The result is displayed in the declared named zone after checking its civil
fields, offset, and known DST state. Conflicts, including differences between
time-zone databases, raise `rdata:InconsistentTimeZone`. A missing display zone
with reliable offsets uses UTC with an explicit full-metadata/inspection
diagnostic. Without offsets or a zone identifier, interpretation raises
`rdata:UnspecifiedTimeZone`; no machine-local zone is used.

Old nine-component objects without `gmtoff` support fixed zones and validated
regional rules for Europe/London, America/New_York, and Australia/Lord_Howe in
1970-2100. The resolver checks nearby zone offsets and accepts exactly one
matching civil/DST candidate. An unresolved repeated hour raises
`rdata:AmbiguousTime`; a nonexistent spring-forward time raises
`rdata:NonexistentTime`. Other offsetless regional histories require reliable
source offsets and raise `rdata:UnsupportedDateTime` initially. Leap-second
normalization is also explicitly unsupported. This is scoped POSIXlt support.

Rows with all required civil components marked R NA become NaT and one true
entry in the per-date missing mask. Partially missing components and ragged or
invalid vectors raise `rdata:InvalidPosixlt`. Root and table-variable masks use
date order, while full source children retain the individual component masks,
optional fields, and original `tzone` attributes. Fixed zone aliases may be
normalized by MATLAB (for example, Etc/GMT-2 to +02:00); full source attributes
retain the original label.

Source fixtures and epoch/missingness oracles are generated with R 4.6.1 for
serialization versions 2/3, XDR/native, and plain/gzip. Imported UTC, DST,
fractional-second, pre-epoch, and fixed-offset instants agree with those oracles.
The runtime reader does not use R or execute serialized code.

<!-- Copyright 2026 The MathWorks, Inc. -->
