# Copyright 2026 The MathWorks, Inc.
# Generate only the POSIXlt records used by the import tests.

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L)
root <- args[[1]]
dir.create(root, recursive = TRUE, showWarnings = FALSE)

write_case <- function(id, value, version = 3L, format = "xdr") {
    path <- file.path(root, paste0(id, ".rds"))
    con <- if (format == "gzip") gzfile(path, "wb") else file(path, "wb")
    writeBin(serialize(value, NULL, version = version, xdr = format != "native"), con)
    close(con)
}

utc <- as.POSIXlt(as.POSIXct(c(-0.25, 0.125, 1709164800.5, NA),
                           origin = "1970-01-01", tz = "UTC"))
legacy <- structure(unclass(utc)[1:9], class = c("POSIXlt", "POSIXt"), tzone = "UTC")
london <- as.POSIXlt(as.POSIXct(c(1711845000.125, 1711848600.125,
                                1729989000.25, 1729992600.25, NA),
                              origin = "1970-01-01", tz = "UTC"), tz = "Europe/London")
lord_howe <- as.POSIXlt(as.POSIXct(c("2024-04-06 14:45:00", "2024-04-06 15:15:00"),
                                 tz = "UTC"), tz = "Australia/Lord_Howe")
stopifnot(london$hour[3] == london$hour[4], london$isdst[3] != london$isdst[4],
          lord_howe$hour[1] == lord_howe$hour[2],
          diff(lord_howe$gmtoff) == -1800L)

cases <- list(legacy = legacy, london = london)
for (id in names(cases)) {
    write_case(id, cases[[id]], version = if (id == "legacy") 2L else 3L,
               format = switch(id, legacy = "xdr", london = "gzip"))
    write.table(as.numeric(as.POSIXct(cases[[id]])), file.path(root, paste0(id, ".csv")),
                row.names = FALSE, col.names = FALSE, sep = ",", na = "NaN")
}
no_zone <- london
attr(no_zone, "tzone") <- c("", "GMT", "BST")
write_case("no_zone", no_zone)
write_case("empty", as.POSIXlt(character(), tz = "UTC"))
write_case("all_missing", as.POSIXlt(as.POSIXct(rep(NA_real_, 3),
           origin = "1970-01-01", tz = "UTC"), tz = "Europe/London"))

# Retain POSIXlt columns explicitly; data.frame() normally converts them to POSIXct.
frame <- structure(list(Time = london[1:4], Price = c(10, 20, 30, 40)),
                   class = "data.frame", row.names = 1:4)
series <- list(Time = london[1:4])
write_case("frame", frame)
save(frame, series, file = file.path(root, "workspace.rda"), compress = FALSE, version = 3L)

partial <- utc
partial$min[1] <- NA_integer_
write_case("partial", partial)
ragged <- utc
ragged$min <- ragged$min[1:2]
write_case("ragged", ragged)
ragged_zone <- utc
ragged_zone$zone <- ragged_zone$zone[1:2]
write_case("ragged_zone", ragged_zone)
calendar <- utc
calendar$mday[3] <- 30L # February 30 must not silently normalize to March 1.
write_case("calendar", calendar)
bad_offset <- london
bad_offset$gmtoff[3] <- 0L
write_case("bad_offset", bad_offset)
bad_dst <- london
bad_dst$isdst[3] <- 0L
write_case("bad_dst", bad_dst)
bad_type <- utc
bad_type$hour <- rep("zero", length(utc))
write_case("bad_type", bad_type)
leap_second <- utc
leap_second$sec[2] <- 60
write_case("unlisted_leap", leap_second)
bad_second <- utc
bad_second$sec[2] <- 61
write_case("bad_second", bad_second)

# strptime-style records can have unknown offsets even with a named zone.
offsetless <- london
offsetless$gmtoff[] <- NA_integer_
offsetless$isdst[1:2] <- -1L # Unknown DST is sufficient outside an overlap.
write_case("offsetless", offsetless)
write.table(as.numeric(as.POSIXct(offsetless)), file.path(root, "offsetless.csv"),
            row.names = FALSE, col.names = FALSE, sep = ",", na = "NaN")
offsetless_half_hour <- lord_howe
offsetless_half_hour$gmtoff[] <- NA_integer_
write_case("offsetless_half_hour", offsetless_half_hour, format = "native")
write.table(as.numeric(as.POSIXct(offsetless_half_hour)), file.path(root, "offsetless_half_hour.csv"),
            row.names = FALSE, col.names = FALSE, sep = ",", na = "NaN")
ambiguous <- offsetless[3]
ambiguous$isdst[] <- -1L
ambiguous$zone[] <- ""
write_case("ambiguous", ambiguous)
gap <- offsetless[1]
gap$hour[] <- 1L
gap$zone[] <- ""
write_case("gap", gap)
attr(offsetless, "tzone") <- c("", "GMT", "BST")
write_case("unspecified", offsetless)

# Kwajalein repeated 23 hours in 1969; both occurrences use standard time.
date_line_overlap <- as.POSIXlt(as.POSIXct(c("1969-09-29 19:00:00", "1969-09-30 18:00:00"),
                                          tz = "UTC"), tz = "Pacific/Kwajalein")
stopifnot(identical(date_line_overlap$hour, c(6L, 6L)),
          identical(date_line_overlap$mday, c(30L, 30L)),
          identical(date_line_overlap$isdst, c(0L, 0L)),
          diff(date_line_overlap$gmtoff) == -23L*3600L)
date_line_overlap$gmtoff[] <- NA_integer_
write_case("date_line_overlap", date_line_overlap)

# POSIXct ignores leap seconds; preserve them explicitly in POSIXlt components.
before_leap <- as.POSIXct(c("2016-12-31 23:59:59", "2016-12-31 23:59:59",
                          "2017-01-01 00:00:00", NA), tz = "UTC")
leap_utc <- as.POSIXlt(before_leap, tz = "UTC")
leap_utc$sec <- c(59.9999999, 60.9999999, 0.25, NA_real_)
write_case("leap_utc", leap_utc)
leap_paris <- as.POSIXlt(before_leap, tz = "Europe/Paris")
leap_paris$sec <- leap_utc$sec
leap_paris$gmtoff[] <- NA_integer_
write_case("leap_paris", leap_paris)
leap_frame <- structure(list(Time = leap_utc, Price = c(10, 20, 30, 40)),
                        class = "data.frame", row.names = 1:4)
write_case("leap_frame", leap_frame)
