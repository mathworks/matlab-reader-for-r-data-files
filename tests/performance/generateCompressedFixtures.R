# Copyright 2026 The MathWorks, Inc.
# Base-R compressed benchmark data, never used by the installed runtime.
root <- commandArgs(trailingOnly=TRUE)[[1]]
dir.create(root, recursive=TRUE, showWarnings=FALSE)
set.seed(1729)
cases <- list(numeric_high=rep(c(1,NA_real_,NaN,Inf),8192), numeric_low=rnorm(32768),
    mixed_table=data.frame(id=seq_len(4096),value=rnorm(4096),
        label=rep(c("north","south",NA_character_,""),1024),flag=rep(c(TRUE,FALSE),2048)),
    strings_low=replicate(4096,paste(sample(letters,24,replace=TRUE),collapse="")))
manifest <- data.frame()
for (id in names(cases)) {
    bytes <- serialize(cases[[id]],NULL,xdr=TRUE,version=2)
    writeBin(bytes,file.path(root,paste0(id,".rds")))
    path <- file.path(root,paste0(id,"_gzip.rds"))
    con <- gzfile(path,"wb",compression=6)
    writeBin(bytes,con)
    close(con)
    manifest <- rbind(manifest,data.frame(Id=id,ExpandedBytes=length(bytes),CompressedBytes=file.info(path)$size))
}
write.table(manifest,file.path(root,"manifest.tsv"),sep="\t",quote=FALSE,row.names=FALSE)
set.seed(42)
for (n in c(32768L,131072L,1048576L,8388608L)) {
    values <- list(low=rnorm(n),high=rep(c(1,NA_real_,NaN,Inf),length.out=n))
    for (kind in names(values)) for (version in c(2L,3L)) {
        id <- paste0("numeric_",n,"_",kind,"_v",version)
        bytes <- serialize(values[[kind]],NULL,xdr=TRUE,version=version)
        writeBin(bytes,file.path(root,paste0(id,".rds")))
        path <- file.path(root,paste0(id,"_gzip.rds"))
        con <- gzfile(path,"wb",compression=6)
        writeBin(bytes,con)
        close(con)
        manifest <- rbind(manifest,data.frame(Id=id,ExpandedBytes=length(bytes),CompressedBytes=file.info(path)$size))
    }
}
for (id in c("mixed_table_1m","strings_low_1m")) {
    value <- if(id=="mixed_table_1m") data.frame(id=seq_len(32768),value=rnorm(32768),
        label=rep(c("north","south",NA_character_,""),8192),flag=rep(c(TRUE,FALSE),16384)) else
        replicate(32768,paste(sample(letters,24,replace=TRUE),collapse=""))
    for (version in c(2L,3L)) {
        name <- paste0(id,"_v",version)
        bytes <- serialize(value,NULL,xdr=TRUE,version=version)
        writeBin(bytes,file.path(root,paste0(name,".rds")))
        path <- file.path(root,paste0(name,"_gzip.rds"))
        con <- gzfile(path,"wb",compression=6)
        writeBin(bytes,con)
        close(con)
        manifest <- rbind(manifest,data.frame(Id=name,ExpandedBytes=length(bytes),CompressedBytes=file.info(path)$size))
    }
}
write.table(manifest,file.path(root,"manifest.tsv"),sep="\t",quote=FALSE,row.names=FALSE)
writeLines(capture.output(sessionInfo()),file.path(root,"session-info.txt"))
