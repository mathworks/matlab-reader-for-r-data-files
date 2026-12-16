# Copyright 2026 The MathWorks, Inc.
# Generate genuine base-R ALTREP fixtures, verifying class names and readback.

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L)
root <- args[[1]]
dir.create(root, recursive = TRUE, showWarnings = FALSE)
cases <- list(intseq = function() 1L:5L,
              realseq = function() 2147483648:2147483652,
              wrap_integer = function() sort(c(3L, 1L, NA_integer_, 2L), na.last = TRUE),
              wrap_real = function() sort(c(3, 1, NA_real_, NaN), na.last = TRUE),
              descending = function() 2147483652:2147483648,
              deferred = function() as.character(c(-1L, NA_integer_, 1000000L)))
classes <- c(intseq = "compact_intseq", realseq = "compact_realseq",
             wrap_integer = "wrap_integer", wrap_real = "wrap_real",
             descending = "compact_realseq", deferred = "deferred_string")
for (id in names(cases)) {
    for (format in c("xdr", "native", "gzip")) {
        if (id %in% c("descending", "deferred") && format != "xdr") next
        # Serialization/readback can materialize an ALTREP wrapper's cache.
        # Construct a fresh object for each wire format to retain its class.
        value <- cases[[id]]()
        bytes <- serialize(value, NULL, xdr = format != "native", version = 3L)
        if (!any(grepRaw(charToRaw(classes[[id]]), bytes, fixed = TRUE) > 0L)) {
            stop(sprintf("Fixture %s (%s) did not serialize as %s.",
                         id, format, classes[[id]]))
        }
        path <- file.path(root, paste0(id, "_", format, ".rds"))
        con <- if (format == "gzip") gzfile(path, "wb") else file(path, "wb")
        writeBin(bytes, con)
        close(con)
        restored <- readRDS(path)
        stopifnot(identical(as.vector(restored), as.vector(value)))
    }
}
saveRDS(cases$realseq(), file.path(root, "realseq_v2.rds"), version = 2L, compress = FALSE)
