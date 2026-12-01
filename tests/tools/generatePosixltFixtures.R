# Copyright 2026 The MathWorks, Inc.

args <- commandArgs(trailingOnly=TRUE)
root <- normalizePath(args[[1]],winslash="/",mustWork=FALSE)
for (folder in c("rds","rdata","oracle")) dir.create(file.path(root,folder),recursive=TRUE,showWarnings=FALSE)
write_variants <- function(id,value) {
    for (version in c(2L,3L)) for (format in c("xdr","native","gzip")) {
        path <- file.path(root,"rds",paste0(id,"_",format,"_v",version,".rds"))
        if (format=="native") {
            con <- file(path,"wb");serialize(value,con,xdr=FALSE,version=version);close(con)
        } else saveRDS(value,path,version=version,compress=if(format=="gzip") "gzip" else FALSE)
    }
}
utc <- as.POSIXlt(as.POSIXct(c("2024-01-01 12:30:00",NA),tz="UTC"),tz="UTC")
dst <- as.POSIXlt(as.POSIXct(c("2024-10-27 00:30:00","2024-10-27 01:30:00"),tz="UTC"),tz="Europe/London")
old <- unclass(dst);old$zone <- NULL;old$gmtoff <- NULL;class(old) <- c("POSIXlt","POSIXt")
old_utc <- unclass(utc);old_utc$zone <- NULL;old_utc$gmtoff <- NULL;class(old_utc) <- c("POSIXlt","POSIXt")
fraction <- as.POSIXlt(as.POSIXct(c(-0.25,0.125,1.5),origin="1970-01-01",tz="UTC"),tz="UTC")
fixed <- as.POSIXlt(as.POSIXct(c("1969-12-31 12:00:00","2024-06-01 12:00:00"),tz="UTC"),tz="Etc/GMT-2")
legacy <- function(x) { x <- unclass(x);x$zone <- NULL;x$gmtoff <- NULL;class(x) <- c("POSIXlt","POSIXt");x }
new_york <- legacy(as.POSIXlt(as.POSIXct(c("2024-11-03 05:30:00","2024-11-03 06:30:00"),tz="UTC"),tz="America/New_York"))
lord_howe <- legacy(as.POSIXlt(as.POSIXct(c("2024-04-06 14:45:00","2024-04-06 15:15:00"),tz="UTC"),tz="Australia/Lord_Howe"))
cases <- list(posixlt_utc=utc,posixlt_dst=dst,posixlt_old=old,posixlt_old_utc=old_utc,
    posixlt_fraction=fraction,posixlt_fixed=fixed,
    posixlt_empty=as.POSIXlt(as.POSIXct(character(),tz="UTC"),tz="UTC"),
    posixlt_old_new_york=new_york,posixlt_old_lord_howe=lord_howe)
for (id in names(cases)) {
    write_variants(id,cases[[id]])
    restored <- readRDS(file.path(root,"rds",paste0(id,"_xdr_v3.rds")))
    write.table(data.frame(Epoch=as.numeric(as.POSIXct(restored)),Missing=as.integer(is.na(restored))),
        file.path(root,"oracle",paste0(id,".tsv")),sep="\t",row.names=FALSE,quote=FALSE,na="NaN")
}
write_bad <- function(id,value) { class(value) <- c("POSIXlt","POSIXt");write_variants(id,value) }
bad <- unclass(dst);bad$min <- 30L;write_bad("posixlt_ragged",bad)
bad <- unclass(dst);bad$mday <- c(32L,27L);write_bad("posixlt_bad_day",bad)
bad <- unclass(dst);bad$sec <- c(60,0);write_bad("posixlt_leap_second",bad)
bad <- unclass(dst);bad$sec[1] <- NA_real_;write_bad("posixlt_partial_missing",bad)
bad <- unclass(dst);attr(bad,"tzone") <- c("Invalid/Zone","GMT","BST");write_bad("posixlt_bad_zone",bad)
bad <- unclass(dst);bad$gmtoff <- NULL;bad$zone <- NULL;bad$isdst <- c(-1L,-1L);write_bad("posixlt_ambiguous",bad)
bad <- unclass(dst);bad$gmtoff[1] <- 0L;write_bad("posixlt_conflicting_offset",bad)
bad <- unclass(dst);bad$isdst[1] <- 0L;write_bad("posixlt_conflicting_dst",bad)
bad <- unclass(dst);bad$gmtoff <- NULL;bad$zone <- NULL;attr(bad,"tzone") <- c("","GMT","BST");write_bad("posixlt_unspecified_zone",bad)
spring <- unclass(as.POSIXlt(as.POSIXct("2024-03-31 00:30:00",tz="UTC"),tz="Europe/London"))
spring$hour <- 1L;spring$gmtoff <- NULL;spring$zone <- NULL;spring$isdst <- -1L
write_bad("posixlt_nonexistent",spring)
bad <- unclass(dst);attr(bad,"tzone") <- c("","GMT","BST");write_bad("posixlt_offset_no_zone",bad)
named_fixed_old <- unclass(fixed);named_fixed_old$zone <- NULL;named_fixed_old$gmtoff <- NULL
write_bad("posixlt_old_fixed",named_fixed_old)
unsupported <- unclass(as.POSIXlt(as.POSIXct("2024-01-01 00:00:00",tz="UTC"),tz="Asia/Kathmandu"))
unsupported$zone <- NULL;unsupported$gmtoff <- NULL;write_bad("posixlt_unverified_offsetless",unsupported)
table_times <- structure(list(id=1:2,time=utc),class="data.frame",row.names=c(NA_integer_,-2L))
write_variants("posixlt_table",table_times)
write_variants("posixct_empty_first_zone",structure(c(0,3600),class=c("POSIXct","POSIXt"),tzone=c("","CET","CEST")))
write_variants("posixct_invalid_zone",structure(c(0,3600),class=c("POSIXct","POSIXt"),tzone="Invalid/Zone"))
env <- list2env(list(times=dst),parent=emptyenv())
save(list="times",envir=env,file=file.path(root,"rdata","posixlt_workspace.rda"),version=3,compress=FALSE)
writeLines(capture.output(sessionInfo()),file.path(root,"oracle","session-info.txt"))
