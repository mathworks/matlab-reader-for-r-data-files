# R time-series indexes

Base R `ts` and `mts` values import with their observations and time coordinate
together. The default output is a table with `Index` containing R's numeric
time coordinate and one variable for each series column. No sorting,
regularization, interpolation, or calendar meaning is inferred.

```matlab
T = readrds("series.rds");
TT = readrds("monthly-series.rds", TsTimeBasis="calendar");
```

`TsTimeBasis="numeric"` is the default. Explicit `"calendar"` mode supports
frequencies 1, 4, and 12 with period starts on January 1, the first day of each
quarter, or the first day of each month. These are documented conventions:
the `tsp` triple does not encode a day or time zone. Row times are unzoned,
and the original numeric index remains in source metadata.

The reader validates atomic numeric/logical/complex storage, a vector or
two-dimensional matrix, and a finite `tsp` triple with positive frequency.
The stored endpoint must agree with `start + (n-1)/frequency` within
`max(1e-5/frequency,16*eps(max(abs(tsp))))`. Calendar grid validation uses
`max(1e-5,16*eps(abs(start*frequency)))`; consecutive periods use integer
calendar arithmetic. Empty or malformed series raise `rdata:InvalidTimeSeries`.
Unsupported frequencies, off-grid starts, or unrepresentable calendar periods
raise `rdata:UnsupportedTimeBasis` instead of inventing dates.

## xts, zoo, and zooreg

Modern `xts` indexes use epoch seconds, including indexes presented as R Date.
The reader validates the numeric `index` and its `tclass` and `tzone` metadata.
Date indexes become unzoned midnight row times from the UTC calendar date.
POSIXct indexes retain absolute instants, fractional seconds, and the declared
display zone, including distinct instants at a daylight-saving fallback.
Missing/empty POSIXct zones use UTC with `rdata:AssumedTimeZone` in the
TimeSeries diagnostics and inspection result. Explicit invalid zones raise
`rdata:InvalidTimeZone`. The reader never uses the machine's local time zone.

`zoo` and `zooreg` use the ordinary source index units: Date counts days since
1970-01-01 and POSIXct counts epoch seconds. Numeric indexes remain a separate
`Index` table variable. Zoo `yearmon` and `yearqtr` indexes use validated
fractional-year periods and unzoned first-day dates. Missing periods in
standalone yearmon/yearqtr vectors become NaT; series indexes must be finite
and nonmissing. `zooreg` frequency is retained without filling any gaps.

```matlab
TT = readrds("xts-series.rds");
T = rdata2table("xts-series.rds"); % Retains the Time column
```

Indexes must match the stored row count. Source order, repeated timestamps,
empty and multivariate shapes, column order, and missing observations survive.
Observations initially support numeric, integer, logical, and complex storage;
character/list-valued series raise `rdata:UnsupportedRClass`. Custom index classes
raise `rdata:UnsupportedTimeIndex`; opaque mode retains their diagnostic.
Malformed index/schema data raise `rdata:InvalidTimeIndex` or
`rdata:InvalidTimeSeries` in every conversion mode.

The verified layouts come from xts 0.14.3 and zoo 1.9.1. Legacy xts
`.indexCLASS`/`.indexTZ` layouts and xts yearmon/yearqtr, chron, and timeDate
presentation require independent package-version fixtures before support.
No units or precedence are guessed for these unsupported layouts.

## Labels, metadata, and table conversion

Column labels are preserved where usable. Missing, empty, repeated, reserved,
or index-colliding labels receive deterministic generated names; full source
labels and the source-to-output mapping remain in `TimeSeries.NameMapping`.
This policy applies to matrix-based series and does not weaken data-frame
duplicate-name errors. Observation values and source missing masks retain
their types and column order.

With attachment enabled, table/timetable UserData.RDataMetadata.TimeSeries
records the source class/index, `tsp`, frequency, time basis, period anchor,
original labels, and mapping. Indexed package series additionally retain
source index units/type/class, original `tclass`/`tzone`, and zone diagnostics.
Full metadata also exposes this descriptor in
the second output and source tree. Variable and row-time metadata remain
separate. Disabling attachment never removes the primary index.

`rdata2table` retains its default table output: a calendar adapter timetable
becomes a table with a `Time` column. Timetable output uses an adapter's row
times directly. An explicit conflicting `RowTimes` selector raises
`rdata:ConflictingRowTimes`; numeric R time coordinates cannot become a
timetable without calendar interpretation. Ordinary data-frame row-time
selection keeps its existing behavior.

`rdatainfo` reports source row/column shape and class eligibility using the
same schema validator without constructing an index, table, or timetable.

<!-- Copyright 2026 The MathWorks, Inc. -->
