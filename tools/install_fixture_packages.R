# Copyright 2026 The MathWorks, Inc.
# Explicit development/CI provisioning. Never called by the installed reader.
repo <- "https://cloud.r-project.org"
versions <- c(bit="4.6.0", bit64="4.8.6", Matrix="1.7.5", xts="0.14.3",
              zoo="1.9.1", data.table="1.18.6.1", tsibble="1.2.0")
if (!requireNamespace("remotes", quietly=TRUE)) install.packages("remotes", repos=repo)
for (p in names(versions)) {
    if (requireNamespace(p, quietly=TRUE) &&
        as.character(packageVersion(p)) == versions[[p]]) next
    remotes::install_version(p, version=versions[[p]], repos=repo,
                             dependencies=NA, upgrade="never")
}
actual <- vapply(names(versions), function(p) as.character(packageVersion(p)), "")
stopifnot(identical(unname(actual), unname(versions)))
dir.create("public", showWarnings=FALSE)
write.table(data.frame(Package=names(actual), Version=unname(actual)),
            "public/r-fixture-package-versions.tsv", sep="\t", quote=FALSE, row.names=FALSE)
writeLines(capture.output(sessionInfo()), "public/r-fixture-session-info.txt")
