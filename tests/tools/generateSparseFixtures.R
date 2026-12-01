# Copyright 2026 The MathWorks, Inc.

args <- commandArgs(trailingOnly=TRUE)
root <- normalizePath(args[[1]], winslash="/", mustWork=FALSE)
stopifnot(requireNamespace("Matrix", quietly=TRUE))
for (folder in c("rds", "rdata", "oracle")) dir.create(file.path(root, folder), recursive=TRUE, showWarnings=FALSE)
write_variants <- function(id, value) {
    for (version in c(2L,3L)) for (format in c("xdr","native","gzip")) {
        path <- file.path(root,"rds",paste0(id,"_",format,"_v",version,".rds"))
        if (format == "native") {
            con <- file(path,"wb")
            serialize(value,con,xdr=FALSE,version=version)
            close(con)
        } else saveRDS(value,path,version=version,compress=if (format == "gzip") "gzip" else FALSE)
    }
}
x <- Matrix::sparseMatrix(i=c(1,3,2), j=c(1,1,3), x=c(2,NA_real_,5), dims=c(4,3),
    dimnames=list(c("a","b","c","d"),c("x","y","z")))
special <- Matrix::sparseMatrix(i=c(1,3,2,4,1,2), j=c(1,1,2,2,3,3),
    x=c(0,-0,NA_real_,NaN,Inf,-Inf), dims=c(4,4))
cases <- list(sparse_dgc=x, sparse_special=special,
    sparse_empty=Matrix::sparseMatrix(i=integer(),j=integer(),x=numeric(),dims=c(4L,5L)),
    sparse_zero_rows=Matrix::sparseMatrix(i=integer(),j=integer(),x=numeric(),dims=c(0L,3L)),
    sparse_zero_columns=Matrix::sparseMatrix(i=integer(),j=integer(),x=numeric(),dims=c(4L,0L)),
    sparse_zero_size=Matrix::sparseMatrix(i=integer(),j=integer(),x=numeric(),dims=c(0L,0L)),
    sparse_large=Matrix::sparseMatrix(i=c(1L,10000000L),j=c(1L,10L),x=c(2,3),dims=c(10000000L,10L)))
for (id in names(cases)) {
    value <- cases[[id]]
    stopifnot(identical(as.character(class(value)),"dgCMatrix"))
    write_variants(id,value)
    restored <- readRDS(file.path(root,"rds",paste0(id,"_xdr_v3.rds")))
    write.table(data.frame(RowIndex=restored@i, Value=restored@x,
        Missing=as.integer(is.na(restored@x) & !is.nan(restored@x)), NaNMask=as.integer(is.nan(restored@x))),
        file.path(root,"oracle",paste0(id,"_entries.tsv")),sep="\t",row.names=FALSE,quote=FALSE,na="NaN")
    write.table(data.frame(Pointer=restored@p),file.path(root,"oracle",paste0(id,"_p.tsv")),sep="\t",row.names=FALSE,quote=FALSE)
    write.table(data.frame(Size=dim(restored)),file.path(root,"oracle",paste0(id,"_dim.tsv")),sep="\t",row.names=FALSE,quote=FALSE)
}
# Slot mutation bypasses validity to serialize malformed CSC, without invoking it.
bad <- x; bad@p <- c(0L,2L,1L,3L); write_variants("sparse_bad_p",bad)
bad <- x; bad@p <- c(0L,2L,2L,2L); write_variants("sparse_bad_last",bad)
bad <- x; bad@i <- c(0L,0L,1L); write_variants("sparse_duplicate_i",bad)
bad <- x; bad@i <- c(2L,0L,1L); write_variants("sparse_descending_i",bad)
bad <- x; bad@i <- c(-1L,2L,1L); write_variants("sparse_negative_i",bad)
bad <- x; bad@i <- c(0L,4L,1L); write_variants("sparse_outside_i",bad)
bad <- x; bad@i <- c(0L,NA_integer_,1L); write_variants("sparse_missing_i",bad)
bad <- x; bad@x <- c(2,NA_real_); write_variants("sparse_bad_x",bad)
bad <- x; bad@Dimnames <- list("wrong",NULL); write_variants("sparse_bad_labels",bad)
bad <- x; attr(bad,"p") <- as.numeric(bad@p); write_variants("sparse_wrong_p_type",bad)
bad <- x; attr(bad,"p") <- c(1L,2L,2L,3L); write_variants("sparse_bad_first",bad)
bad <- x; attr(bad,"class") <- structure("dgCMatrix",package="Other"); write_variants("sparse_wrong_package",bad)
cached <- x; cached@factors <- list(cache=structure(c(1,2),class="unmapped_factorization"))
write_variants("sparse_cached",cached)
write_variants("sparse_nested",list(before=11L,matrix=x,after=22L))
df <- structure(list(id=1:4,matrix=x),class="data.frame",row.names=c(NA_integer_,-4L))
write_variants("sparse_table_column",df)
write_variants("sparse_symmetric",Matrix::forceSymmetric(Matrix::sparseMatrix(i=c(1,2),j=c(1,2),x=c(2,3))))
methods::setClass("ReaderFixtureS4",slots=c(values="numeric"))
write_variants("sparse_unknown_s4",methods::new("ReaderFixtureS4",values=c(1,2)))
env <- list2env(list(matrix=x),parent=emptyenv())
save(list="matrix",envir=env,file=file.path(root,"rdata","sparse_workspace.rda"),compress=FALSE,version=3)
writeLines(capture.output(sessionInfo()),file.path(root,"oracle","session-info.txt"))
write.table(data.frame(Package="Matrix",Version=as.character(packageVersion("Matrix"))),
    file.path(root,"oracle","package-versions.tsv"),sep="\t",row.names=FALSE,quote=FALSE)
