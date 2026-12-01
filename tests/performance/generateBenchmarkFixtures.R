# Copyright 2026 The MathWorks, Inc.

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 1) {
    stop("Usage: generateBenchmarkFixtures.R <output-folder>")
}

root <- normalizePath(args[[1]], winslash = "/", mustWork = FALSE)
dir.create(root, recursive = TRUE, showWarnings = FALSE)

write_vector <- function(type, n, value) {
    filename <- sprintf("%s_%d.rds", type, n)
    saveRDS(value, file.path(root, filename), compress = FALSE, version = 3)
}

for (n in c(100000L, 1000000L)) {
    write_vector("integer", n, rep(c(1L, -2L, NA_integer_, 4L), length.out = n))
    write_vector("real", n, rep(c(1.5, NA_real_, NaN, Inf, -Inf), length.out = n))
    write_vector("complex", n, rep(c(1 + 2i, NA_complex_, NaN + 3i), length.out = n))
}

n <- 1000000L
large_table <- data.frame(
    id = rep(c(1L, 2L, NA_integer_, 4L), length.out = n),
    value = rep(c(1.5, NA_real_, NaN, Inf, -Inf), length.out = n),
    flag = rep(c(TRUE, FALSE, NA), length.out = n)
)
saveRDS(large_table, file.path(root, "table_1000000.rds"),
        compress = FALSE, version = 3)

for (n in c(10000L,100000L)) {
    strings <- data.frame(id=seq_len(n),label=rep(c("North","South",NA_character_,""),length.out=n))
    saveRDS(strings,file.path(root,sprintf("strings_%d.rds",n)),compress=FALSE,version=3)
    nested <- list(numbers=rep(c(1,NA_real_,NaN,4),length.out=n),
        table=data.frame(id=seq_len(n),flag=rep(c(TRUE,FALSE,NA),length.out=n)))
    saveRDS(nested,file.path(root,sprintf("nested_%d.rds",n)),compress=FALSE,version=3)
    sparse <- Matrix::sparseMatrix(i=c(1L,n),j=c(1L,10L),x=c(2,3),dims=c(n,10L))
    saveRDS(sparse,file.path(root,sprintf("sparse_%d.rds",n)),compress=FALSE,version=3)
}
saveRDS(large_table[1:100000,],file.path(root,"table_100000.rds"),compress=FALSE,version=3)
saveRDS(seq_len(1000000L),file.path(root,"altrep_1000000.rds"),compress=FALSE,version=3)
saveRDS(rep(c(1.5,NA_real_,NaN,Inf,-Inf),length.out=8000000L),
    file.path(root,"real_8000000.rds"),compress=FALSE,version=3)
writeLines(capture.output(sessionInfo()),file.path(root,"session-info.txt"))
