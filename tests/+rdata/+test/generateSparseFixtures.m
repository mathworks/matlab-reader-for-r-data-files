function fixtureRoot = generateSparseFixtures(projectRoot, options)
%generateSparseFixtures - Cache real Matrix development fixtures
%   ROOT = generateSparseFixtures(projectRoot) generates dgCMatrix
%   sources, invalid slots, and independent source CSC oracles.
%
%   ROOT = generateSparseFixtures(...,Force=TF) regenerates cached files
%   when TF is true. Matrix and R are development dependencies only.

% Copyright 2026 The MathWorks, Inc.

arguments
    projectRoot (1,1) string
    options.Force (1,1) logical = false
end

fixtureRoot = fullfile(projectRoot, "tests", "testdata", "packages", "sparse");
scriptFile = fullfile(projectRoot, "tests", "tools", "generateSparseFixtures.R");
cachedSource = fullfile(fixtureRoot, "fixture-source.R");
ids = ["sparse_dgc", "sparse_special", "sparse_empty", "sparse_zero_rows", "sparse_zero_columns", ...
    "sparse_zero_size", "sparse_large", "sparse_bad_p", "sparse_bad_last", "sparse_duplicate_i", ...
    "sparse_descending_i", "sparse_negative_i", "sparse_outside_i", "sparse_missing_i", ...
    "sparse_bad_x", "sparse_bad_labels", "sparse_symmetric", "sparse_unknown_s4", ...
    "sparse_wrong_p_type", "sparse_bad_first", "sparse_wrong_package", "sparse_cached", ...
    "sparse_nested", "sparse_table_column"];
formats = ["xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"];
required = fullfile(fixtureRoot, "rds", reshape(ids(:) + "_" + formats + ".rds", [], 1));
oracleIds = ids(1:7);
required = [required; fullfile(fixtureRoot, "rdata", "sparse_workspace.rda"); ...
    fullfile(fixtureRoot, "oracle", ["package-versions.tsv"; "session-info.txt"]); ...
    fullfile(fixtureRoot, "oracle", reshape(oracleIds(:) + ["_entries", "_p", "_dim"] + ".tsv", [], 1))];
if ~options.Force && all(isfile(required)) && isfile(cachedSource) && ...
        strcmp(fileread(cachedSource), fileread(scriptFile))
    return
end
rscript = rdata.test.findRscript();
if strlength(rscript) == 0
    error("rdata:MissingRscript", "Rscript is required for sparse fixture generation.")
end
command = rdata.test.quoteCommandArgument(rscript) + " " + ...
    rdata.test.quoteCommandArgument(scriptFile) + " " + rdata.test.quoteCommandArgument(fixtureRoot);
[status, output] = system(command);
if status ~= 0
    error("rdata:PackageFixtureGenerationFailed", "R sparse fixture generation failed: %s", output)
end
copyfile(scriptFile, cachedSource)
end
