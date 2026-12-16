# Copyright 2026 The MathWorks, Inc.
# Generate small bit64 fixtures and independently verify R readback.

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L)
if (!requireNamespace("bit64", quietly = TRUE)) stop("Install development package bit64 before running these tests.")
root <- args[[1]]
dir.create(root, recursive = TRUE, showWarnings = FALSE)
text <- c("-9223372036854775807", "-9007199254740993", "-1", "0", "1",
          "9007199254740991", "9007199254740992", "9007199254740993",
          "9223372036854775807", NA_character_)
ids <- bit64::as.integer64(text)
names(ids) <- paste0("id", seq_along(ids))
mat <- ids
dim(mat) <- c(2L, 5L)
frame <- structure(list(ids = ids, count = seq_along(ids)),
                   class = "data.frame", row.names = as.character(seq_along(ids)))
objects <- list(vector = ids, matrix = mat, frame = frame,
                empty = bit64::integer64(), asis = I(ids),
                bad_storage = structure(1:3, class = "integer64"),
                bad_class = structure(ids, class = c("integer64", "Date")))
for (version in c(2L, 3L)) {
    for (format in c("xdr", "native", "gzip")) {
        xdr <- format != "native"
        compressed <- format == "gzip"
        suffix <- paste0(format, "_v", version)
        fixture_names <- if (version == 3L && format == "xdr") names(objects) else "vector"
        for (name in fixture_names) {
            path <- file.path(root, paste0(name, "_", suffix, ".rds"))
            con <- if (compressed) gzfile(path, "wb") else file(path, "wb")
            serialize(objects[[name]], con, ascii = FALSE, xdr = xdr, version = version)
            close(con)
            if (name %in% c("vector", "matrix", "asis")) {
                value <- readRDS(path)
                class(value) <- "integer64"
                stopifnot(identical(as.vector(as.character(value)), text))
            }
            if (name == "frame") stopifnot(identical(as.vector(as.character(readRDS(path)$ids)), text))
        }
        if (version == 3L) {
            path <- file.path(root, paste0("workspace_", suffix, ".rda"))
            con <- if (compressed) gzfile(path, "wb") else file(path, "wb")
            writeBin(charToRaw(paste0(if (xdr) "RDX" else "RDB", version, "\n")), con)
            serialize(as.pairlist(list(ids = ids, mat = mat, frame = frame)), con,
                      ascii = FALSE, xdr = xdr, version = version)
            close(con)
            loaded <- new.env(parent = baseenv())
            load(path, envir = loaded)
            stopifnot(identical(as.vector(as.character(loaded$ids)), text))
        }
    }
}
