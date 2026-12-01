# Copyright 2026 The MathWorks, Inc.

args <- commandArgs(trailingOnly=TRUE)
root <- normalizePath(args[[1]],winslash="/",mustWork=FALSE)
for (p in c("data.table","tsibble","bit64")) if (!requireNamespace(p,quietly=TRUE)) stop(paste("Development fixtures require",p))
for (folder in c("rds","rdata","oracle")) dir.create(file.path(root,folder),recursive=TRUE,showWarnings=FALSE)
write_variants <- function(id,value) {
    for (version in c(2L,3L)) for (format in c("xdr","native","gzip")) {
        path <- file.path(root,"rds",paste0(id,"_",format,"_v",version,".rds"))
        if (format == "native") {
            con <- file(path,"wb");serialize(value,con,xdr=FALSE,version=version);close(con)
        } else saveRDS(value,path,version=version,compress=if (format=="gzip") "gzip" else FALSE)
    }
}
dt <- data.table::data.table(symbol=c("B","A","A"),date=as.Date(c("2024-01-03","2024-01-02","2024-01-03")),
    id=bit64::as.integer64(c("9007199254740993","3","2")))
data.table::setkey(dt,symbol,date)
data.table::setindex(dt,id)
unkeyed <- data.table::data.table("asset name"=c("B","A"),value=c(2,1))
panel <- tsibble::as_tsibble(data.frame(country=c("UK","UK","US","US"),
    month=as.Date(c("2024-01-01","2024-02-01","2024-01-01","2024-02-01")),
    value=c(1,NA,3,4)),key=country,index=month)
composite <- tsibble::as_tsibble(data.frame(country=c("UK","US","UK"),sector=c("A","A","B"),
    month=as.Date(c("2024-01-01","2024-01-01","2024-01-01")),value=1:3),key=c(country,sector),index=month)
date_unkeyed <- tsibble::as_tsibble(data.frame(month=as.Date(c("2024-01-01","2024-01-03")),value=1:2),index=month)
irregular <- tsibble::as_tsibble(data.frame(month=as.Date(c("2024-01-01","2024-01-05")),value=1:2),index=month,regular=FALSE)
numeric_index <- tsibble::as_tsibble(data.frame(position=c(1,2,5),value=1:3),index=position)
monthly <- tsibble::as_tsibble(data.frame(month=tsibble::yearmonth(c("2023 Dec","2024 Jan","2024 Mar")),value=c(1,NA,3)),index=month)
quarterly <- tsibble::as_tsibble(data.frame(quarter=tsibble::yearquarter(c("2023 Q4","2024 Q1")),value=1:2),index=quarter)
weekly <- tsibble::as_tsibble(data.frame(week=tsibble::yearweek(as.Date(c("2023-12-25","2024-01-08"))),value=1:2),index=week)
cases <- list(datatable_keyed=dt,datatable_empty=dt[0],datatable_unkeyed=unkeyed,
    tsibble_panel=panel,tsibble_composite=composite,tsibble_unkeyed=date_unkeyed,
    tsibble_irregular=irregular,tsibble_numeric=numeric_index,tsibble_month=monthly,
    tsibble_quarter=quarterly,tsibble_week=weekly)
for (id in names(cases)) {
    write_variants(id,cases[[id]])
    restored <- readRDS(file.path(root,"rds",paste0(id,"_xdr_v3.rds")))
    oracle <- as.data.frame(restored)
    for (name in names(oracle)) {
        col <- oracle[[name]]
        if (inherits(col,c("yearmonth","yearquarter","yearweek"))) oracle[[name]] <- as.character(as.Date(col))
        else if (inherits(col,c("Date","integer64"))) oracle[[name]] <- as.character(col)
    }
    write.table(oracle,file.path(root,"oracle",paste0(id,".tsv")),sep="\t",row.names=FALSE,quote=FALSE,na="NaN")
    if (inherits(restored,"data.table")) {
        writeLines(as.character(data.table::key(restored)),file.path(root,"oracle",paste0(id,"_key.txt")))
        writeLines(as.character(data.table::indices(restored)),file.path(root,"oracle",paste0(id,"_indexes.txt")))
    } else {
        writeLines(tsibble::key_vars(restored),file.path(root,"oracle",paste0(id,"_key.txt")))
        writeLines(tsibble::index_var(restored),file.path(root,"oracle",paste0(id,"_index.txt")))
        interval <- tsibble::interval(restored)
        write.table(data.frame(Name=names(unclass(interval)),Value=unlist(unclass(interval))),
            file.path(root,"oracle",paste0(id,"_interval.tsv")),sep="\t",row.names=FALSE,quote=FALSE)
        writeLines(as.character(tsibble::is_regular(restored)),file.path(root,"oracle",paste0(id,"_regular.txt")))
    }
}
bad <- dt;attr(bad,"sorted") <- "absent";write_variants("datatable_bad_key",bad)
unknown <- dt;attr(unknown,"index") <- structure(1L,future_layout="unknown");write_variants("datatable_future_index",unknown)
bad <- panel;attr(bad,"index") <- "absent";write_variants("tsibble_bad_index",bad)
bad <- panel;attr(attr(bad,"key"),"names")[1] <- "absent";write_variants("tsibble_bad_key",bad)
bad <- panel;attr(bad,"key")[[".rows"]] <- list(c(1L,2L),c(3L,5L));write_variants("tsibble_bad_groups",bad)
bad <- monthly;attr(bad[["month"]],"class") <- c("yearmonth","vctrs_vctr")
bad[["month"]] <- structure(c(19693,19723,19783),class=c("yearmonth","vctrs_vctr"));write_variants("tsibble_bad_period",bad)
write_variants("tsibble_week_sunday",tsibble::yearweek(as.Date(c("2023-12-24","2024-01-07")),week_start=7))
write_variants("tsibble_quarter_fiscal",tsibble::yearquarter(as.Date(c("2023-11-01","2024-02-01")),fiscal_start=2))
bad <- dt;attr(bad,"index") <- structure(integer(),"__id"=c(1L,1L,3L));write_variants("datatable_bad_order",bad)
bad <- panel;attr(bad,"index2") <- "value";write_variants("tsibble_conflicting_index",bad)
bad <- panel;interval_raw <- unclass(attr(bad,"interval"));interval_attrs <- attributes(attr(bad,"interval"))
interval_raw[["day"]] <- NA_real_;attributes(interval_raw) <- interval_attrs;attr(bad,"interval") <- interval_raw
write_variants("tsibble_bad_interval",bad)
bad <- panel;attr(attr(bad,"interval"),".regular") <- NULL;write_variants("tsibble_missing_regularity",bad)
bad <- tsibble::yearquarter(as.Date("2024-01-01"));attr(bad,"fiscal_start") <- NULL
write_variants("tsibble_missing_fiscal",bad)
bad <- tsibble::yearweek(as.Date("2024-01-01"));attr(bad,"week_start") <- 0
write_variants("tsibble_invalid_week_start",bad)
write_variants("tsibble_fractional_day",structure(19723.5,class=c("yearmonth","vctrs_vctr")))
write_variants("tsibble_infinite_period",structure(Inf,class=c("yearmonth","vctrs_vctr")))
write_variants("tsibble_wrong_period_storage",structure("2024 Jan",class=c("yearmonth","vctrs_vctr")))
env <- list2env(list(panel=panel),parent=emptyenv())
save(list="panel",envir=env,file=file.path(root,"rdata","table_package_workspace.rda"),version=3,compress=FALSE)
writeLines(capture.output(sessionInfo()),file.path(root,"oracle","session-info.txt"))
write.table(data.frame(Package=c("data.table","tsibble","bit64"),
    Version=vapply(c("data.table","tsibble","bit64"),function(p) as.character(packageVersion(p)),"")),
    file.path(root,"oracle","package-versions.tsv"),sep="\t",row.names=FALSE,quote=FALSE)
