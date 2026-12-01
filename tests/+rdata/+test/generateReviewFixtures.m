function root = generateReviewFixtures(projectRoot)
%generateReviewFixtures - Cache deterministic corrective-review fixtures

% Copyright 2026 The MathWorks, Inc.

arguments
    projectRoot (1,1) string
end
root = fullfile(projectRoot, "tests", "testdata", "packages", "review");
script = fullfile(projectRoot, "tests", "tools", "generateReviewFixtures.R");
cached = fullfile(root, "fixture-source.R");
formats = ["xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"];
required = fullfile(root, "rdata", reshape(["mixed_adapters"; "mixed_unsupported"] + "_" + formats + ".rda", [], 1));
ids = ["custom_date","custom_frame","custom_integer64","custom_factor","custom_posixct","custom_ts", ...
    "conflict_ct_date","conflict_date_ct","conflict_factor_date","conflict_integer_date", ...
    "bad_factor_chain","bad_posix_chain","asis_date","verified_ordered","verified_posixct", ...
    "verified_tibble","verified_mts","budget_posixlt","budget_posixlt_empty", ...
    "budget_posixlt_missing","budget_posixlt_frame","budget_period","budget_panel", ...
    "bad_frame","bad_tibble","bad_datatable","bad_panel","posixlt_frame_no_rows","bad_rows","nested_frames", ...
    "classified_closure"];
required = [required; fullfile(root,"rds",reshape(ids(:)+"_"+formats+".rds",[],1)); ...
    fullfile(root,"rdata","custom_classes_"+formats(:)+".rda")];
periods = ["yearmon","yearqtr","yearmonth","yearquarter","yearweek"];
periodIds = reshape("period_"+periods(:)+"_"+["base","custom","asis"],[],1);
periodIds = [periodIds;"period_conflict";"period_bad_storage"];
required = [required;fullfile(root,"rds",reshape(periodIds+"_"+formats+".rds",[],1))];
if all(isfile(required)) && isfile(cached) && strcmp(fileread(cached), fileread(script))
    return
end
rscript = rdata.test.findRscript();
assert(strlength(rscript) > 0, "Rscript is required for review fixtures.")
priorArchitecture = getenv("PROCESSOR_ARCHITECTURE");
cleanup = onCleanup(@() setenv("PROCESSOR_ARCHITECTURE", priorArchitecture));
if ispc && isempty(priorArchitecture)
    setenv("PROCESSOR_ARCHITECTURE", "AMD64")
end
command = rdata.test.quoteCommandArgument(rscript) + " " + ...
    rdata.test.quoteCommandArgument(script) + " " + rdata.test.quoteCommandArgument(root);
[status, output] = system(command);
if status ~= 0
    error("rdata:PackageFixtureGenerationFailed", "Review fixture generation failed: %s", output)
end
copyfile(script, cached)
end
