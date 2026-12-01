# Copyright 2026 The MathWorks, Inc.

args <- commandArgs(trailingOnly = TRUE)
root <- normalizePath(args[[1]], winslash = "/", mustWork = FALSE)
for (p in c("xts", "zoo")) {
    if (!requireNamespace(p, quietly = TRUE)) stop(paste("Development fixtures require", p))
}
library(zoo)
for (folder in c("rds", "rdata", "oracle")) dir.create(file.path(root, folder), recursive = TRUE, showWarnings = FALSE)
write_variants <- function(id, value) {
    for (version in c(2L, 3L)) for (format in c("xdr", "native", "gzip")) {
        path <- file.path(root, "rds", paste0(id, "_", format, "_v", version, ".rds"))
        if (format == "native") {
            con <- file(path, "wb")
            serialize(value, con, xdr = FALSE, version = version)
            close(con)
        } else saveRDS(value, path, version = version, compress = if (format == "gzip") "gzip" else FALSE)
    }
}
utc <- as.POSIXct(c("2024-10-27 00:30:00", "2024-10-27 01:30:00"), tz = "UTC")
cases <- list(
    xts_date = xts::xts(matrix(c(100, 101, 99, 2, 3, NA), 3, dimnames = list(NULL, c("Price", "Yield"))),
                        order.by = as.Date(c("2024-01-02", "2024-01-03", "2024-01-05"))),
    xts_dst = xts::xts(1:2, order.by = utc, tzone = "Europe/London"),
    xts_fractional = xts::xts(c(2, NA, 4), order.by = as.POSIXct(c(-0.25, 0.125, 1.5), origin="1970-01-01", tz="UTC")),
    xts_duplicate = xts::xts(c(1, 2, 3), order.by = utc[c(1, 1, 2)], tzone="Europe/London"),
    xts_one_row = xts::xts(matrix(1:3, 1, dimnames=list(NULL, c("Price", "Price", "Time"))), order.by=as.Date("1969-12-31")),
    xts_empty = xts::xts(matrix(numeric(), 0, 2), order.by=as.Date(character())),
    zoo_month = zoo::zoo(c(1, NA, 3), zoo::as.yearmon(c("2023-12", "2024-01", "2024-03"))),
    zoo_quarter = zoo::zoo(1:2, zoo::as.yearqtr(c("2023 Q4", "2024 Q1"))),
    zoo_numeric = zoo::zoo(c(10, 20, 30), c(1.25, 2.75, 5)),
    zoo_date = zoo::zoo(c(10, 20), as.Date(c("2024-01-02", "2024-01-05"))),
    zoo_posixct = zoo::zoo(matrix(c(TRUE, NA, FALSE, TRUE), 2), utc),
    zoo_empty = zoo::zoo(numeric(), as.Date(character())),
    zooreg_numeric = zoo::zooreg(c(1, NA, 3), start=1.2, frequency=2.5))
for (id in names(cases)) {
    write_variants(id, cases[[id]])
    restored <- readRDS(file.path(root, "rds", paste0(id, "_xdr_v3.rds")))
    idx <- zoo::index(restored)
    index_values <- if (inherits(idx, c("yearmon", "yearqtr"))) as.character(as.Date(idx, frac=0)) else if (inherits(idx, "Date")) as.character(idx) else as.numeric(idx)
    oracle_data <- as.matrix(zoo::coredata(restored))
    storage.mode(oracle_data) <- "double"
    write.table(data.frame(Index=index_values, oracle_data),
                file.path(root, "oracle", paste0(id, ".tsv")), sep="\t", row.names=FALSE, quote=FALSE, na="NaN")
    write.table(data.frame(Missing=as.integer(is.na(as.matrix(zoo::coredata(restored))))),
                file.path(root, "oracle", paste0(id, "_missing.tsv")), sep="\t", row.names=FALSE, quote=FALSE)
}
# These mutations deliberately retain serialized source order and shape.
unsorted <- cases$xts_duplicate
attr(unsorted, "index") <- attr(unsorted, "index")[c(3, 1, 2)]
attributes(attr(unsorted, "index")) <- attributes(attr(cases$xts_duplicate, "index"))
write_variants("xts_unsorted", unsorted)
missing_zone <- cases$xts_dst
attr(attr(missing_zone, "index"), "tzone") <- NULL
write_variants("xts_missing_zone", missing_zone)
bad_zone <- cases$xts_dst
attr(attr(bad_zone, "index"), "tzone") <- "Invalid/Zone"
write_variants("xts_invalid_zone", bad_zone)
bad_length <- cases$xts_date
attr(bad_length, "index") <- attr(bad_length, "index")[1:2]
write_variants("xts_invalid_length", bad_length)
bad_finite <- cases$zoo_numeric
attr(bad_finite, "index") <- c(1, NaN, 3)
write_variants("zoo_invalid_index", bad_finite)
bad_class <- cases$zoo_numeric
attr(bad_class, "index") <- structure(c(1, 2, 3), class="chron")
write_variants("zoo_custom_index", bad_class)
bad_period <- cases$zoo_month
attr(bad_period, "index") <- structure(c(2023.1, 2024, 2024.2), class="yearmon")
write_variants("zoo_invalid_period", bad_period)
legacy <- cases$xts_dst
attr(legacy, ".indexTZ") <- "UTC"
write_variants("xts_legacy_metadata", legacy)
write_variants("yearmon_missing", zoo::as.yearmon(c("2023-12", NA, "2024-03")))
write_variants("zoo_complex", zoo::zoo(c(1+2i, NA_complex_, 3-4i), c(1, 2, 4)))
write_variants("zoo_integer_index", zoo::zoo(1:3, c(1L, 2L, 4L)))
write_variants("zoo_characters", zoo::zoo(c("a", "b"), c(1, 2)))
write_variants("zoo_text_index", zoo::zoo(1:2, c("a", "b")))
bad_zone_type <- cases$xts_dst
attr(attr(bad_zone_type, "index"), "tzone") <- 1
write_variants("xts_invalid_zone_type", bad_zone_type)
bad_tclass <- cases$xts_date
attr(attr(bad_tclass, "index"), "tclass") <- NULL
write_variants("xts_invalid_tclass", bad_tclass)
bad_frequency <- cases$zooreg_numeric
attr(bad_frequency, "frequency") <- 0
write_variants("zooreg_invalid_frequency", bad_frequency)
env <- list2env(list(series=cases$xts_dst), parent=emptyenv())
save(list="series", envir=env, file=file.path(root, "rdata", "indexed_workspace.rda"), compress=FALSE, version=3)
writeLines(capture.output(sessionInfo()), file.path(root, "oracle", "session-info.txt"))
write.table(data.frame(Package=c("xts", "zoo"), Version=vapply(c("xts", "zoo"), function(p) as.character(packageVersion(p)), "")),
            file.path(root, "oracle", "package-versions.tsv"), sep="\t", row.names=FALSE, quote=FALSE)
