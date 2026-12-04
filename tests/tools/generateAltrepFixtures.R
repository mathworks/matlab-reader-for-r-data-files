# Copyright 2026 The MathWorks, Inc.
# Generate genuine base-R ALTREP fixtures, verifying class names and readback.

args <- commandArgs(trailingOnly = TRUE)
stopifnot(length(args) == 1L)
root <- args[[1]]
dir.create(root, recursive = TRUE, showWarnings = FALSE)
cases <- list(intseq = 1L:5L, realseq = 2147483648:2147483652,
              wrap_integer = sort(c(3L, 1L, NA_integer_, 2L), na.last = TRUE),
              wrap_real = sort(c(3, 1, NA_real_, NaN), na.last = TRUE),
              descending = 2147483652:2147483648,
              deferred = as.character(c(-1L, NA_integer_, 1000000L)))
classes <- c(intseq = "compact_intseq", realseq = "compact_realseq",
             wrap_integer = "wrap_integer", wrap_real = "wrap_real",
             descending = "compact_realseq", deferred = "deferred_string")
for (id in names(cases)) {
    for (format in c("xdr", "native", "gzip")) {
        if (id %in% c("descending", "deferred") && format != "xdr") next
        bytes <- serialize(cases[[id]], NULL, xdr = format != "native", version = 3L)
        stopifnot(any(grepRaw(charToRaw(classes[[id]]), bytes, fixed = TRUE) > 0L))
        path <- file.path(root, paste0(id, "_", format, ".rds"))
        con <- if (format == "gzip") gzfile(path, "wb") else file(path, "wb")
        writeBin(bytes, con)
        close(con)
        restored <- readRDS(path)
        stopifnot(identical(as.vector(restored), as.vector(cases[[id]])))
    }
}
# Write v2 after v3 because ordinary serialization can materialize wrapper caches.
saveRDS(cases$realseq, file.path(root, "realseq_v2.rds"), version = 2L, compress = FALSE)
