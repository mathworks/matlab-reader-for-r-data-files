# Copyright 2026 The MathWorks, Inc.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1) {
    stop("Usage: generateSyntheticFixtures.R <output-folder>")
}

root <- normalizePath(args[[1]], winslash = "/", mustWork = FALSE)
dir.create(root, recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(root, "rds"), recursive = TRUE, showWarnings = FALSE)
dir.create(file.path(root, "rdata"), recursive = TRUE, showWarnings = FALSE)

set.seed(1729)

write_rds <- function(id, value, compress = FALSE, version = 3) {
    saveRDS(value, file.path(root, "rds", paste0(id, ".rds")),
            compress = compress, version = version)
}

write_workspace <- function(id, values, compress = FALSE) {
    env <- new.env(parent = emptyenv())
    for (name in names(values)) {
        assign(name, values[[name]], envir = env)
    }
    save(list = names(values), file = file.path(root, "rdata", paste0(id, ".rda")),
         envir = env, compress = compress, version = 3)
}

logical_vector <- c(TRUE, FALSE, NA)
integer_vector <- c(-10L, 0L, 25L, NA_integer_, 100L)
real_vector <- c(1.5, NA_real_, NaN, Inf, -Inf, -0)
complex_vector <- c(1 + 2i, NA_complex_, NaN + 3i)
raw_vector <- as.raw(c(0, 1, 127, 128, 255))
character_empty_vector <- c("", NA_character_)
e_acute <- intToUtf8(0x00E9)
character_vector <- c("abc", NA_character_, enc2utf8(e_acute))
latin1_vector <- iconv(e_acute, from = "UTF-8", to = "latin1")
Encoding(latin1_vector) <- "latin1"
bytes_vector <- rawToChar(as.raw(c(0x80, 0x81)))
Encoding(bytes_vector) <- "bytes"
named_integer <- c(alpha = 10L, beta = NA_integer_)
numeric_matrix <- matrix(c(1.5, NA_real_, 3, 4, 5, 6), nrow = 2, ncol = 3,
                         dimnames = list(c("r1", "r2"), c("c1", "c2", "c3")))
array_3d <- array(as.numeric(c(1, 2, 3, 4, 5, 6, 7, 8)), dim = c(2, 2, 2))
simple_factor <- factor(c("low", "medium", NA, "high", "low"),
                        levels = c("low", "medium", "high"))
ordered_factor <- ordered(c("small", "large", "medium", NA),
                          levels = c("small", "medium", "large"))
simple_data_frame <- data.frame(
    id = c(10L, 20L, NA_integer_),
    value = c(1.5, NA_real_, 3),
    flag = c(TRUE, FALSE, NA),
    group = factor(c("a", "b", NA), levels = c("a", "b", "c")),
    text = c("alpha", NA_character_, "gamma"),
    stringsAsFactors = FALSE
)
invalid_name_data_frame <- data.frame(
    c(1, 2),
    c(3, 4),
    check.names = FALSE
)
names(invalid_name_data_frame) <- c("bad-name", "bad/name")
implicit_columns_data_frame <- structure(
    list(c(1L, 2L), c("a", "b")),
    class = "data.frame",
    row.names = c(NA_integer_, -2L)
)
tibble_like <- simple_data_frame
class(tibble_like) <- c("tbl_df", "tbl", "data.frame")
date_vector <- as.Date(c("2020-01-01", NA, "1970-01-01"))
posixct_utc <- as.POSIXct(c("2020-01-01 12:30:00", NA, "1970-01-01 00:00:00"),
                          tz = "UTC")
posixct_london <- as.POSIXct(c("2024-03-31 00:30:00", "2024-03-31 02:30:00"),
                             tz = "Europe/London")
difftime_seconds <- as.difftime(c(30, NA, 3600), units = "secs")
posixlt_object <- as.POSIXlt(as.POSIXct("2020-01-01 00:00:00", tz = "UTC"))
unnamed_list <- list(c(1.5, NA_real_), c("x", NA_character_), NULL)
named_list <- list(first = c(1L, NA_integer_), second = c("a", "b"))
nested_list <- list(outer = list(inner = c(TRUE, NA)), value = 42)
list_with_data_frame <- list(frame = simple_data_frame)
invalid_name_list <- list(c(1, 2), c(3, 4))
names(invalid_name_list) <- c("bad-name", "bad/name")
altrep_sequence <- 1:3
function_object <- function(x) x + 1
list_with_function <- list(ok = c(1L, 2L), bad = function(x) x + 1)
formula_object <- y ~ x

write_rds("logical_vector", logical_vector)
write_rds("integer_vector", integer_vector)
write_rds("real_vector", real_vector)
write_rds("complex_vector", complex_vector)
write_rds("raw_vector", raw_vector)
write_rds("character_vector", character_vector)
write_rds("character_empty_vector", character_empty_vector)
write_rds("latin1_vector", latin1_vector)
write_rds("bytes_vector", bytes_vector)
write_rds("named_integer", named_integer)
write_rds("numeric_matrix", numeric_matrix)
write_rds("array_3d", array_3d)
write_rds("simple_factor", simple_factor)
write_rds("ordered_factor", ordered_factor)
write_rds("simple_data_frame", simple_data_frame)
write_rds("frame_matrix_col", data.frame(id=1L, m=I(matrix(c(2,3),nrow=1))))
write_rds("frame_matrix_first", data.frame(m=I(matrix(c(2,3),nrow=1))))
write_rds("frame_zero_rows", data.frame(id=integer(), m=I(matrix(numeric(),0,2))))
write_rds("frame_zero_columns", structure(list(),class="data.frame",row.names=c("a","b","c")))
write_rds("frame_zero_width_col", structure(list(id=1:3,m=matrix(numeric(),3,0)),class="data.frame",row.names=c(NA_integer_,-3L)))
write_rds("frame_named_list_col", data.frame(id=1:2, details=I(setNames(list(1:2,c(3L,NA_integer_)),c("first","second")))))
write_rds("frame_bad_heights", structure(list(id=1L,m=c(2,3)),class="data.frame",row.names=c(NA_integer_,-1L)))
write_rds("frame_rank_one", data.frame(id=1:3,x=I(array(1:3,dim=3))))
# Controlled XDR records retain compact/malformed row names that R normalizes
# before serialization of a real data frame. Primitive record layouts only.
frame_u32 <- function(value) writeBin(as.integer(value),raw(),size=4,endian="big")
frame_char <- function(value) c(frame_u32(9L),frame_u32(nchar(value,type="bytes")),charToRaw(value))
frame_symbol <- function(value) c(frame_u32(1L),frame_char(value))
frame_attr <- function(name,value) c(frame_u32(1026L),frame_symbol(name),value)
frame_header <- serialize(NULL,NULL,version=2,xdr=TRUE)[1:14]
frame_class <- c(frame_attr("class",c(frame_u32(16L),frame_u32(1L),frame_char("data.frame"))),frame_u32(254L))
write_frame_record <- function(id,rows=NULL,column=FALSE,has_rows=TRUE) {
    column_data <- if (column) c(frame_u32(13L),frame_u32(3L),frame_u32(c(11L,22L,33L))) else raw()
    attributes <- frame_class
    if (has_rows) attributes <- c(frame_attr("row.names",c(frame_u32(13L),frame_u32(length(rows)),frame_u32(rows))),attributes)
    bytes <- c(frame_header,frame_u32(787L),frame_u32(as.integer(column)),column_data,attributes)
    writeBin(bytes,file.path(root,"rds",paste0(id,".rds")))
}
write_frame_record("frame_compact_negative",c(NA_integer_,-3L))
write_frame_record("frame_compact_positive",c(NA_integer_,3L))
write_frame_record("frame_duplicate_rows",c(1L,1L))
write_frame_record("frame_missing_rows",c(1L,NA_integer_,3L))
write_frame_record("frame_row_limit",c(NA_integer_,-100000001L))
write_frame_record("frame_no_rows",column=TRUE,has_rows=FALSE)
write_frame_record("frame_no_rows_empty",has_rows=FALSE)
write_rds("invalid_name_data_frame", invalid_name_data_frame)
write_rds("implicit_columns_data_frame", implicit_columns_data_frame)
duplicate_columns <- data.frame(x = c(1, 2), x = c(3, 4), check.names = FALSE)
write_rds("duplicate_columns", duplicate_columns)
write_rds("duplicate_list", list(x = 1, x = 2))
write_rds("nested_duplicate_list", list(outer = list(x = 1, x = 2)))
reserved_column <- data.frame(c(1, 2), check.names = FALSE)
names(reserved_column) <- ":"
write_rds("reserved_column", reserved_column)
names(reserved_column) <- "Properties"
write_rds("properties_column", reserved_column)
names(reserved_column) <- ""
write_rds("empty_column", reserved_column)
write_rds("timetable_metadata", data.frame(
    Time = as.Date(c("2020-01-01", "2020-01-02")), flag = c(NA, TRUE)))
write_rds("timetable_custom_time", data.frame(
    before = c(NA_integer_, 2L),
    When = as.POSIXct(c("2020-01-01", "2020-01-02"), tz = "UTC"),
    after = c(TRUE, NA)))
x <- c(1, 2)
save(list = c("x", "x"), file = file.path(root, "rdata", "duplicate_workspace.rda"),
     compress = FALSE, version = 3)
write_rds("tibble_like", tibble_like)
write_rds("date_vector", date_vector)
write_rds("posixct_utc", posixct_utc)
write_rds("posixct_london", posixct_london)
write_rds("difftime_seconds", difftime_seconds)
write_rds("posixlt_object", posixlt_object)
write_rds("unnamed_list", unnamed_list)
write_rds("named_list", named_list)
write_rds("nested_list", nested_list)
write_rds("list_with_data_frame", list_with_data_frame)
write_rds("invalid_name_list", invalid_name_list)
write_rds("altrep_sequence", altrep_sequence)
write_rds("function_object", function_object)
write_rds("list_with_function", list_with_function)
write_rds("formula_object", formula_object)
write_rds("base_environment", baseenv())
write_rds("empty_environment", emptyenv())
write_rds("global_environment", globalenv())

# Inert runtime records test stream boundaries, aliases, and cycles. The
# pending promise deliberately fails if anything attempts to evaluate it.
parser_env <- new.env(parent = emptyenv(), hash = FALSE)
parser_env$self <- parser_env
parser_env$amount <- 42L
delayedAssign("pending", stop("Serialized promises must not execute"),
              eval.env = emptyenv(), assign.env = parser_env)
parser_fun <- function(x) x + 1
attr(parser_fun, "label") <- "attributed closure"
parser_ptr <- new("externalptr")
attr(parser_ptr, "label") <- "inert pointer"
setClass("ReaderSlotsForTest", slots = c(x = "numeric", label = "character"))
parser_records <- list(before = 11L, closure = parser_fun,
                       pointer = parser_ptr, pointer_again = parser_ptr,
                       env = parser_env, env_again = parser_env,
                       namespace = asNamespace("stats"),
                       namespace_again = asNamespace("stats"),
                       package = as.environment("package:stats"),
                       builtin = sum, special = get("if", baseenv()),
                       s4 = new("ReaderSlotsForTest", x = c(1, 2), label = "slots"),
                       after = 22L)
for (version in c(2L, 3L)) {
    write_rds(paste0("parser_records_xdr_v", version), parser_records,
              version = version)
    write_rds(paste0("parser_records_gzip_v", version), parser_records,
              compress = "gzip", version = version)
    native_file <- file.path(root, "rds", paste0("parser_records_native_v", version, ".rds"))
    native_con <- file(native_file, "wb")
    serialize(parser_records, native_con, xdr = FALSE, version = version)
    close(native_con)
}
write_workspace("parser_workspace", list(before = 11L, closure = parser_fun,
                                          pointer = parser_ptr, after = 22L))

metadata_matrix <- matrix(c(1, NA_real_, NaN, 4, 5, 6), 2, 3,
                          dimnames = list(region = c("UK", "US"), tenor = c("2Y", "5Y", "10Y")))
attr(metadata_matrix, "units") <- "basis points"
attr(metadata_matrix, "source") <- list(provider = "synthetic", revision = 2L)
metadata_tree <- list(outer = list(flag = c(FALSE, NA), text = c("", NA_character_),
                                  matrix = metadata_matrix), empty = NULL)
write_rds("metadata_tree", metadata_tree)
write_rds("metadata_matrix", metadata_matrix)
write_rds("metadata_partial_names", structure(list(1L, c(TRUE, NA), NULL), names = c("x", "", NA_character_)))
write_rds("metadata_list_column", data.frame(id = 1:2, details = I(list(c(FALSE, NA), c(TRUE, FALSE)))))
metadata_nested_table <- list(table = data.frame(id = 1:2, flag = c(FALSE, NA), text = c("", NA)))
write_rds("metadata_nested_table", metadata_nested_table)
metadata_labels <- array(1:4, dim = c(2L, 2L), dimnames = list(NULL, c("", "")))
attr(metadata_labels, "empty_attribute") <- integer()
write_rds("metadata_labels", metadata_labels)
metadata_inert <- c(1, NA_real_)
attr(metadata_inert, "pointer") <- parser_ptr
attr(metadata_inert, "duplicate_list") <- list(x = 1L, x = 2L)
metadata_bad_frame <- data.frame(first = 1:2, second = 3:4)
names(metadata_bad_frame) <- c("x", "x")
attr(metadata_inert, "duplicate_frame") <- metadata_bad_frame
write_rds("metadata_inert_attribute", metadata_inert)
metadata_unicode <- setNames(list(c(TRUE, NA)), enc2utf8(paste0("bad/", intToUtf8(0x00A3))))
write_rds("metadata_unicode", metadata_unicode)
write_rds("metadata_snapshot", data.frame(id = 1:2, flag = c(FALSE, NA)))
custom_numeric <- structure(c(1, 2), class = "my_measure", units = "GBP")
custom_model <- structure(list(coef = c(1, 2)), class = "my_model")
write_rds("class_custom_numeric", custom_numeric)
write_rds("class_custom_model", custom_model)
write_rds("class_custom_mix", list(first = custom_numeric, model = custom_model, again = custom_numeric))
write_rds("class_indexed_ts", ts(c(1, 2, 3), start = c(2023, 1), frequency = 12))
write_rds("class_invalid_date", structure(c("a", "b"), class = "Date"))
write_rds("class_invalid_frame", structure(1:2, class = "data.frame"))
write_rds("class_invalid_integer64", structure(1:2, class = "integer64"))
write_rds("class_invalid_posixct", structure(c("a", "b"), class = "POSIXct"))
write_rds("class_invalid_posixlt", structure(1:2, class = "POSIXlt"))
write_rds("class_invalid_difftime", structure(1:2, class = "difftime"))
write_rds("class_invalid_factor", structure(c(1, 2), class = "factor"))
write_rds("class_invalid_sparse", structure(c(1, 2), class = "dgCMatrix"))
ts_cases <- list(
    ts_quarterly = ts(c(1, NA, 3, 4), start = c(2023, 4), frequency = 4),
    ts_monthly = ts(cbind(GDP = c(100, 101, 102), CPI = c(2, NA, 3)), start = c(2023, 12), frequency = 12),
    ts_annual = ts(c(10, 20, 30), start = 2022, frequency = 1),
    ts_noncalendar = ts(c(10, 20, 30), start = 1.5, frequency = 2.5),
    ts_integer = ts(c(1L, 2L, NA_integer_), start = c(2020, 1), frequency = 12),
    ts_one_column = ts(matrix(1:3, ncol = 1, dimnames = list(NULL, "Price")), start = 2020),
    ts_one_row = ts(matrix(1:3, nrow = 1, dimnames = list(NULL, c("Price", "Price", "Index"))), start = 2020),
    ts_long = ts(seq_len(37), start = c(2022, 11), frequency = 12))
for (id in names(ts_cases)) {
    value <- ts_cases[[id]]
    write_rds(id, value)
    write_rds(paste0(id, "_v2"), value, version = 2)
    write.table(data.frame(Index = as.numeric(time(value)), as.matrix(value), check.names = FALSE),
                file.path(root, paste0(id, "_oracle.tsv")), sep = "\t", row.names = FALSE, quote = FALSE, na = "NA")
    frequency_value <- frequency(value)
    if (frequency_value %in% c(1, 4, 12)) {
        start_value <- start(value)
        first_period <- start_value[[1L]] * frequency_value + if (length(start_value) > 1L) start_value[[2L]] - 1L else 0L
        period <- first_period + seq_len(NROW(value)) - 1L
        dates <- sprintf("%04d-%02d-01", period %/% frequency_value, (period %% frequency_value) * (12 / frequency_value) + 1L)
        writeLines(dates, file.path(root, paste0(id, "_calendar.txt")))
    }
}
write_workspace("ts_workspace", list(series = ts_cases$ts_quarterly))
ts_source <- serialize(ts_cases$ts_quarterly, NULL, version = 3, xdr = TRUE)
ts_original <- writeBin(as.double(tsp(ts_cases$ts_quarterly)), raw(), size = 8, endian = "big")
ts_offsets <- which(vapply(seq_len(length(ts_source) - length(ts_original) + 1L),
                          function(i) identical(ts_source[i:(i + length(ts_original) - 1L)], ts_original), TRUE))
stopifnot(length(ts_offsets) == 1L)
for (id in c("ts_invalid_tsp", "ts_invalid_frequency")) {
    damaged <- ts_source
    replacement <- if (id == "ts_invalid_tsp") c(2023.75, 2030, 4) else c(2023.75, 2024.5, 0)
    damaged[ts_offsets:(ts_offsets + length(ts_original) - 1L)] <-
        writeBin(replacement, raw(), size = 8, endian = "big")
    writeBin(damaged, file.path(root, "rds", paste0(id, ".rds")))
}
write_rds("ts_empty", structure(numeric(), class = "ts"))
write_rds("ts_off_grid", ts(1:3, start = 2023.1, frequency = 12))
write_rds("ts_huge_calendar", ts(1, start = 1e20, frequency = 1))
write_rds("class_indexed_unknown", structure(c(1, 2), class = "chron"))
write_workspace("metadata_workspace", list(tree = metadata_tree, table = metadata_nested_table$table,
                                            matrix = metadata_matrix, scalar = 42L))
write_workspace("class_workspace", list(numeric = custom_numeric, model = custom_model))
write_rds("integer_vector_gzip", integer_vector, compress = "gzip")
saveRDS(integer_vector, file.path(root, "rds", "integer_vector_v2.rds"),
        compress = FALSE, version = 2)
xInt <- c(11L, 22L, NA_integer_)
save(xInt, file = file.path(root, "rdata", "primitive_workspace_v2.rda"),
     compress = FALSE, version = 2)
write_rds("integer_vector_bzip2", integer_vector, compress = "bzip2")
write_rds("integer_vector_xz", integer_vector, compress = "xz")
saveRDS(integer_vector, file.path(root, "rds", "integer_vector_ascii.rds"),
        ascii = TRUE, compress = FALSE, version = 3)

write_workspace("primitive_workspace", list(
    xInt = c(11L, 22L, NA_integer_),
    xText = c("aa", NA_character_, "bb"),
    xReal = c(1.25, NA_real_, NaN),
    xTable = simple_data_frame
))

write_workspace("single_table_workspace", list(
    xTable = simple_data_frame
))

write_workspace("primitive_workspace_gzip", list(
    xInt = c(11L, 22L, NA_integer_),
    xText = c("aa", NA_character_, "bb")
), compress = "gzip")

json_escape <- function(value) {
    gsub('"', '\\"', value, fixed = TRUE)
}

manifest_entries <- character()
rds_files <- sort(basename(list.files(file.path(root, "rds"), pattern = "\\.rds$")))
for (filename in rds_files) {
    id <- sub("\\.rds$", "", filename)
    path <- file.path("rds", filename)
    path <- gsub("\\\\", "/", path)
    manifest_entries <- c(
        manifest_entries,
        sprintf("    {\"id\": \"%s\", \"type\": \"rds\", \"path\": \"%s\"}",
                json_escape(id), json_escape(path))
    )
}

rdata_files <- sort(basename(list.files(file.path(root, "rdata"), pattern = "\\.rda$")))
for (filename in rdata_files) {
    id <- sub("\\.rda$", "", filename)
    path <- file.path("rdata", filename)
    path <- gsub("\\\\", "/", path)
    manifest_entries <- c(
        manifest_entries,
        sprintf("    {\"id\": \"%s\", \"type\": \"rdata\", \"path\": \"%s\"}",
                json_escape(id), json_escape(path))
    )
}

if (length(manifest_entries) > 1) {
    manifest_entries[-length(manifest_entries)] <- paste0(manifest_entries[-length(manifest_entries)], ",")
}

manifest <- file.path(root, "manifest.json")
writeLines(c(
    "{",
    "  \"schemaVersion\": 1,",
    "  \"copyright\": \"Copyright 2026 The MathWorks, Inc.\",",
    "  \"description\": \"Synthetic fixtures generated by tests/tools/generateSyntheticFixtures.R\",",
    "  \"fixtures\": [",
    manifest_entries,
    "  ]",
    "}"
), manifest, useBytes = TRUE)
