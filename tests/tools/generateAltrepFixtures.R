# Copyright 2026 The MathWorks, Inc.

args <- commandArgs(trailingOnly=TRUE)
root <- normalizePath(args[[1]],winslash="/",mustWork=FALSE)
for (folder in c("rds","oracle")) dir.create(file.path(root,folder),recursive=TRUE,showWarnings=FALSE)
write_variants <- function(id,value) {
    # Version 2 requests ordinary payloads and can clear wrapper caches.
    # Write version 3 first so the emitted fixtures exercise real ALTREP.
    for (version in c(3L,2L)) for (format in c("xdr","native","gzip")) {
        path <- file.path(root,"rds",paste0(id,"_",format,"_v",version,".rds"))
        if (format=="native") {
            con <- file(path,"wb");serialize(value,con,xdr=FALSE,version=version);close(con)
        } else saveRDS(value,path,version=version,compress=if(format=="gzip")"gzip" else FALSE)
    }
}
cases <- list(altrep_int_asc=1L:20L,altrep_int_desc=10L:1L,
    altrep_real=2147483648:2147483652,altrep_real_desc=2147483652:2147483648,
    altrep_wrap_integer=sort(c(3L,1L,2L)),altrep_wrap_real=sort(c(3,1,NA_real_,NaN),na.last=TRUE))
for (id in names(cases)) {
    value <- cases[[id]]
    inspection <- capture.output(.Internal(inspect(value)))
    writeLines(inspection,file.path(root,"oracle",paste0(id,"_inspect.txt")))
    write_variants(id,value)
    restored <- readRDS(file.path(root,"rds",paste0(id,"_xdr_v3.rds")))
    write.table(data.frame(Value=as.vector(restored),Missing=as.integer(is.na(restored)&!is.nan(restored)),
        NaNMask=as.integer(is.nan(restored))),file.path(root,"oracle",paste0(id,".tsv")),
        sep="\t",row.names=FALSE,quote=FALSE,na="NaN")
}
deferred <- as.character(c(-10L,0L,NA_integer_,1000000L))
writeLines(capture.output(.Internal(inspect(deferred))),file.path(root,"oracle","altrep_deferred_inspect.txt"))
write_variants("altrep_deferred",deferred)
writeLines(as.character(readRDS(file.path(root,"rds","altrep_deferred_xdr_v3.rds"))),
    file.path(root,"oracle","altrep_deferred_values.txt"))
writeLines(capture.output(sessionInfo()),file.path(root,"oracle","session-info.txt"))
