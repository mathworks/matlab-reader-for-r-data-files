# Copyright 2026 The MathWorks, Inc.

args <- commandArgs(trailingOnly = TRUE)
root <- normalizePath(args[[1]], winslash = "/", mustWork = FALSE)
if (!requireNamespace("bit64", quietly = TRUE)) {
    stop("Development fixtures require bit64; install it in the development R library.")
}
dir.create(file.path(root, "rds"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(root, "rdata"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(root, "oracle"), recursive = TRUE, showWarnings = FALSE)

write_variants <- function(id, value) {
    for (version in c(2L, 3L)) {
        for (format in c("xdr", "native", "gzip")) {
            path <- file.path(root, "rds", paste0(id, "_", format, "_v", version, ".rds"))
            if (format == "native") {
                con <- file(path, "wb")
                serialize(value, con, xdr = FALSE, version = version)
                close(con)
            } else {
                saveRDS(value, path, version = version,
                        compress = if (format == "gzip") "gzip" else FALSE)
            }
        }
    }
}

ids <- bit64::as.integer64(c("0", "1", "-1", "9007199254740993",
                            "9223372036854775807", "-9223372036854775807", NA))
nan_bits <- bit64::as.integer64(c("9218868437227407266", "-1", NA))
write_variants("integer64_exact", ids)
write_variants("integer64_nan_bits", nan_bits)
write_variants("integer64_table", data.frame(id = ids, flag = rep(TRUE, length(ids))))
write_variants("integer64_nested", list(ids = ids, table = data.frame(id = ids)))
matrix_ids <- bit64::as.integer64(c(as.character(ids), "12"))
dim(matrix_ids) <- c(2L, 4L)
names(matrix_ids) <- paste0("entry", seq_along(matrix_ids))
write_variants("integer64_matrix", matrix_ids)
write_variants("integer64_empty", bit64::integer64())
write_variants("integer64_wrong_storage", structure(1:2, class = "integer64"))
real_values <- c(NA_real_, NaN, Inf, -Inf, -0, NA_real_ + 0)
complex_values <- complex(real = c(NA_real_, 1, NaN, Inf, 0),
                          imaginary = c(2, NA_real_, 3, -Inf, NaN))
write_variants("real_na_nan", real_values)
write_variants("complex_na_parts", complex_values)

# Oracles come from R after serialization, independently of the reader.
for (id in c("integer64_exact", "integer64_nan_bits")) {
    original <- if (id == "integer64_exact") ids else nan_bits
    restored <- readRDS(file.path(root, "rds", paste0(id, "_xdr_v3.rds")))
    stopifnot(identical(as.character(restored), as.character(original)),
              identical(is.na(restored), is.na(original)))
    write.table(data.frame(Value = as.character(restored), Missing = as.integer(is.na(restored))),
                file.path(root, "oracle", paste0(id, ".tsv")), sep = "\t",
                row.names = FALSE, quote = FALSE, na = "NA")
}
restored_real <- readRDS(file.path(root, "rds", "real_na_nan_xdr_v3.rds"))
restored_matrix <- readRDS(file.path(root, "rds", "integer64_matrix_xdr_v3.rds"))
stopifnot(identical(names(restored_matrix), names(matrix_ids)), identical(dim(restored_matrix), c(2L, 4L)))
real_masks <- data.frame(Missing = as.integer(is.na(restored_real) & !is.nan(restored_real)),
                          OrdinaryNaN = as.integer(is.nan(restored_real)))
names(real_masks)[2L] <- "NaN"
write.table(real_masks,
            file.path(root, "oracle", "real_na_nan.tsv"), sep = "\t", row.names = FALSE, quote = FALSE)
restored_complex <- readRDS(file.path(root, "rds", "complex_na_parts_xdr_v3.rds"))
write.table(data.frame(RealMissing = as.integer(is.na(Re(restored_complex)) & !is.nan(Re(restored_complex))),
                       ImagMissing = as.integer(is.na(Im(restored_complex)) & !is.nan(Im(restored_complex))),
                       RealNaN = as.integer(is.nan(Re(restored_complex))),
                       ImagNaN = as.integer(is.nan(Im(restored_complex)))),
            file.path(root, "oracle", "complex_na_parts.tsv"), sep = "\t", row.names = FALSE, quote = FALSE)
env <- new.env(parent = emptyenv())
env$ids <- ids
env$table <- data.frame(id = ids)
save(list = c("ids", "table"), envir = env, file = file.path(root, "rdata", "integer64_workspace.rda"),
     version = 3, compress = FALSE)
writeLines(capture.output(sessionInfo()), file.path(root, "oracle", "session-info.txt"))
write.table(data.frame(Package = c("bit", "bit64"),
                       Version = vapply(c("bit", "bit64"), function(p) as.character(packageVersion(p)), "")),
            file.path(root, "oracle", "package-versions.tsv"), sep = "\t", row.names = FALSE, quote = FALSE)
