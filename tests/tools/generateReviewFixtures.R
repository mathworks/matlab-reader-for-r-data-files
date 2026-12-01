# Copyright 2026 The MathWorks, Inc.
# Synthetic package objects for the a094147 corrective review.
args <- commandArgs(trailingOnly=TRUE)
root <- normalizePath(args[[1]], winslash="/", mustWork=FALSE)
for (p in c("Matrix", "data.table", "tsibble", "bit64")) {
    if (!requireNamespace(p, quietly=TRUE)) stop(paste("Review fixtures require", p))
}
dir.create(file.path(root,"rdata"), recursive=TRUE, showWarnings=FALSE)
dir.create(file.path(root,"rds"), recursive=TRUE, showWarnings=FALSE)
write_workspace <- function(id, objects) {
    env <- list2env(objects, parent=emptyenv())
    for (version in c(2L,3L)) for (format in c("xdr","native","gzip")) {
        path <- file.path(root,"rdata",paste0(id,"_",format,"_v",version,".rda"))
        if (format=="native") {
            con <- file(path,"wb")
            writeBin(charToRaw(paste0("RDB",version,"\n")),con)
            serialize(as.pairlist(objects),con,xdr=FALSE,version=version)
            close(con)
            next
        }
        save(list=names(objects), envir=env,
             file=path, version=version, ascii=FALSE,
             compress=if (format=="gzip") "gzip" else FALSE)
    }
}
scalar <- 42
series <- ts(c(1,2,3), start=c(2024,1), frequency=12)
mat <- Matrix::sparseMatrix(i=c(1L,2L), j=c(1L,2L), x=c(5,7), dims=c(2L,2L))
frame <- data.frame(x=c(1,2))
datatable <- data.table::data.table(id=c(1L,2L), value=c(5,7), key="id")
panel <- tsibble::as_tsibble(data.frame(id=c("a","a"),
    date=as.Date(c("2024-01-01","2024-01-02")),value=c(5,7)), key=id, index=date)
objects <- list(scalar=scalar,series=series,mat=mat,frame=frame,datatable=datatable,panel=panel)
write_workspace("mixed_adapters",objects)
write_workspace("mixed_unsupported",c(objects,list(opaque=function(x) x+1)))
write_variants <- function(id, value) {
    for (version in c(2L,3L)) for (format in c("xdr","native","gzip")) {
        path <- file.path(root,"rds",paste0(id,"_",format,"_v",version,".rds"))
        if (format=="native") {
            con <- file(path,"wb")
            serialize(value,con,xdr=FALSE,version=version)
            close(con)
        } else saveRDS(value,path,version=version,compress=if (format=="gzip") "gzip" else FALSE)
    }
}
custom <- list(
    custom_date=structure(c(0,1),class=c("custom_date","Date")),
    custom_frame=structure(frame,class=c("custom_frame","data.frame")),
    custom_integer64=structure(bit64::as.integer64(c("9007199254740993","-1")),class=c("custom_ids","integer64")),
    custom_factor=structure(factor(c("a","b")),class=c("custom_factor","factor")),
    custom_posixct=structure(as.POSIXct(c(0,1),origin="1970-01-01",tz="UTC"),class=c("custom_time","POSIXct","POSIXt")),
    custom_ts=structure(series,class=c("custom_ts","ts")))
for (id in names(custom)) write_variants(id,custom[[id]])
write_workspace("custom_classes",custom)
write_variants("conflict_ct_date",structure(c(86400,172800),class=c("POSIXct","Date")))
write_variants("conflict_date_ct",structure(c(86400,172800),class=c("Date","POSIXct")))
write_variants("conflict_factor_date",structure(1:2,levels=c("a","b"),class=c("factor","Date")))
write_variants("conflict_integer_date",structure(bit64::as.integer64(c("1","2")),class=c("integer64","Date")))
write_variants("bad_factor_chain",structure(1:2,levels=c("a","b"),class=c("factor","ordered")))
write_variants("bad_posix_chain",structure(c(0,1),class=c("POSIXt","POSIXct")))
write_variants("asis_date",I(as.Date(c("2024-01-01","2024-01-02"))))
write_variants("verified_ordered",ordered(c("a","b")))
write_variants("verified_posixct",as.POSIXct(c(0,1),origin="1970-01-01",tz="UTC"))
write_variants("verified_tibble",tibble::as_tibble(frame))
write_variants("verified_mts",ts(matrix(1:6,ncol=2),start=c(2024,1),frequency=12))
times <- as.POSIXlt(as.POSIXct(seq_len(128),origin="1970-01-01",tz="UTC"),tz="UTC")
write_variants("budget_posixlt",times)
write_variants("budget_posixlt_empty",as.POSIXlt(as.POSIXct(character(),tz="UTC"),tz="UTC"))
write_variants("budget_posixlt_missing",as.POSIXlt(as.POSIXct(rep(NA_real_,128),origin="1970-01-01",tz="UTC"),tz="UTC"))
time_frame <- structure(list(time=times),class="data.frame",row.names=c(NA_integer_,-128L))
write_variants("budget_posixlt_frame",time_frame)
write_variants("budget_period",tsibble::yearmonth(as.Date("2024-01-01")+seq(0,127)*31))
month_panel <- tsibble::as_tsibble(data.frame(id=rep("a",128),
    month=tsibble::yearmonth("2024 Jan")+seq(0,127),value=seq_len(128)),key=id,index=month)
write_variants("budget_panel",month_panel)
bad_frame <- structure(list(a=1:2,b=1:3),class="data.frame",row.names=c(NA_integer_,-2L))
write_variants("bad_frame",bad_frame)
write_variants("bad_tibble",structure(bad_frame,class=c("tbl_df","tbl","data.frame")))
write_variants("bad_datatable",structure(bad_frame,class=c("data.table","data.frame")))
bad_panel <- unclass(panel)
bad_panel$value <- 1:3
class(bad_panel) <- class(panel)
write_variants("bad_panel",bad_panel)
attr(time_frame,"row.names") <- NULL
write_variants("posixlt_frame_no_rows",time_frame)
bad_rows <- structure(list(x=1:2),class="data.frame",row.names=c("a","a"))
write_variants("bad_rows",bad_rows)
nested <- structure(list(frame=structure(list(frame=frame),class="data.frame")),class="data.frame")
write_variants("nested_frames",nested)
write_variants("classified_closure",structure(function(x) x+1,class=c("Date","POSIXct")))
periods <- list(yearmon=structure(c(2024,2024+1/12),class="yearmon"),
    yearqtr=structure(c(2024,2024+1/4),class="yearqtr"),
    yearmonth=tsibble::yearmonth("2024 Jan")+0:1,
    yearquarter=tsibble::yearquarter("2024 Q1")+0:1,
    yearweek=tsibble::yearweek(as.Date(c("2024-01-01","2024-01-08"))))
for (id in names(periods)) {
    value <- periods[[id]]
    write_variants(paste0("period_",id,"_base"),value)
    class(value) <- c("custom_period",class(value))
    write_variants(paste0("period_",id,"_custom"),value)
    class(value) <- c("AsIs",class(periods[[id]]))
    write_variants(paste0("period_",id,"_asis"),value)
}
write_variants("period_conflict",structure(c(2024,2024.25),class=c("yearmon","yearqtr")))
write_variants("period_bad_storage",structure("2024 Jan",class=c("custom_period","yearmon")))
writeLines(capture.output(sessionInfo()),file.path(root,"session-info.txt"))
