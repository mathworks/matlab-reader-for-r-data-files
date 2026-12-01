function fixtureRoot = generateIndexedFixtures(projectRoot, options)
%generateIndexedFixtures - Cache real xts/zoo development fixtures
%   ROOT = generateIndexedFixtures(projectRoot) generates serialized
%   series and independent index/value oracles using development R packages.
%
%   ROOT = generateIndexedFixtures(...,Force=TF) regenerates the cache
%   when TF is true. Runtime readers do not require these packages.

% Copyright 2026 The MathWorks, Inc.

arguments
    projectRoot (1,1) string
    options.Force (1,1) logical = false
end

fixtureRoot = fullfile(projectRoot, "tests", "testdata", "packages", "indexed");
scriptFile = fullfile(projectRoot, "tests", "tools", "generateIndexedFixtures.R");
cachedSource = fullfile(fixtureRoot, "fixture-source.R");
ids = ["xts_date", "xts_dst", "xts_fractional", "xts_duplicate", "xts_one_row", "xts_empty", ...
    "zoo_month", "zoo_quarter", "zoo_numeric", "zoo_date", "zoo_posixct", "zoo_empty", "zooreg_numeric", ...
    "xts_unsorted", "xts_missing_zone", "xts_invalid_zone", "xts_invalid_length", ...
    "zoo_invalid_index", "zoo_custom_index", "zoo_invalid_period", "xts_legacy_metadata", ...
    "yearmon_missing", "zoo_complex", "zoo_integer_index", "zoo_characters", ...
    "xts_invalid_zone_type", "xts_invalid_tclass", ...
    "zooreg_invalid_frequency", "zoo_text_index"];
formats = ["xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"];
required = fullfile(fixtureRoot, "rds", reshape(ids(:) + "_" + formats + ".rds", [], 1));
required = [required; fullfile(fixtureRoot, "rdata", "indexed_workspace.rda"); ...
    fullfile(fixtureRoot, "oracle", ["package-versions.tsv"; "session-info.txt"])];
oracleIds = ids(1:13);
required = [required; fullfile(fixtureRoot, "oracle", oracleIds(:) + ".tsv"); ...
    fullfile(fixtureRoot, "oracle", oracleIds(:) + "_missing.tsv")];
if ~options.Force && all(isfile(required)) && isfile(cachedSource) && ...
        strcmp(fileread(cachedSource), fileread(scriptFile))
    return
end
rscript = rdata.test.findRscript();
if strlength(rscript) == 0
    error("rdata:MissingRscript", "Rscript is required for indexed fixture generation.")
end
command = rdata.test.quoteCommandArgument(rscript) + " " + ...
    rdata.test.quoteCommandArgument(scriptFile) + " " + rdata.test.quoteCommandArgument(fixtureRoot);
[status, output] = system(command);
if status ~= 0
    error("rdata:PackageFixtureGenerationFailed", "R indexed fixture generation failed: %s", output)
end
copyfile(scriptFile, cachedSource)
end
