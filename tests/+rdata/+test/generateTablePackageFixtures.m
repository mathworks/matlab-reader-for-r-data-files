function fixtureRoot = generateTablePackageFixtures(projectRoot, options)
%generateTablePackageFixtures - Cache real package table development fixtures
%   ROOT = generateTablePackageFixtures(projectRoot) writes data.table,
%   tsibble, and period sources with independent R accessor/value oracles.
%
%   ROOT = generateTablePackageFixtures(...,Force=TF) regenerates the cache
%   when TF is true. Runtime readers do not require the fixture packages.

% Copyright 2026 The MathWorks, Inc.

arguments
    projectRoot (1,1) string
    options.Force (1,1) logical = false
end
fixtureRoot = fullfile(projectRoot, "tests", "testdata", "packages", "tables");
scriptFile = fullfile(projectRoot, "tests", "tools", "generateTablePackageFixtures.R");
cachedSource = fullfile(fixtureRoot, "fixture-source.R");
ids = ["datatable_keyed", "datatable_empty", "datatable_unkeyed", "tsibble_panel", "tsibble_composite", ...
    "tsibble_unkeyed", "tsibble_irregular", "tsibble_numeric", "tsibble_month", "tsibble_quarter", "tsibble_week", ...
    "datatable_bad_key", "datatable_future_index", "tsibble_bad_index", "tsibble_bad_key", "tsibble_bad_groups", ...
    "tsibble_bad_period", "tsibble_week_sunday", "tsibble_quarter_fiscal", ...
    "datatable_bad_order", "tsibble_conflicting_index", "tsibble_bad_interval", "tsibble_missing_regularity", ...
    "tsibble_missing_fiscal", "tsibble_invalid_week_start", "tsibble_fractional_day", ...
    "tsibble_infinite_period", "tsibble_wrong_period_storage"];
formats = ["xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"];
required = fullfile(fixtureRoot, "rds", reshape(ids(:) + "_" + formats + ".rds", [], 1));
oracleIds = ids(1:11);
required = [required; fullfile(fixtureRoot, "rdata", "table_package_workspace.rda"); ...
    fullfile(fixtureRoot, "oracle", oracleIds(:) + ".tsv"); ...
    fullfile(fixtureRoot, "oracle", oracleIds(:) + "_key.txt"); ...
    fullfile(fixtureRoot, "oracle", ["package-versions.tsv"; "session-info.txt"])];
required = [required; fullfile(fixtureRoot, "oracle", ids(1:3).' + "_indexes.txt"); ...
    fullfile(fixtureRoot, "oracle", reshape(ids(4:11).' + ["_index.txt", "_regular.txt", "_interval.tsv"], [], 1))];
if ~options.Force && all(isfile(required)) && isfile(cachedSource) && ...
        strcmp(fileread(cachedSource), fileread(scriptFile))
    return
end
rscript = rdata.test.findRscript();
if strlength(rscript) == 0
    error("rdata:MissingRscript", "Rscript is required for table package fixture generation.")
end
command = rdata.test.quoteCommandArgument(rscript) + " " + ...
    rdata.test.quoteCommandArgument(scriptFile) + " " + rdata.test.quoteCommandArgument(fixtureRoot);
priorArchitecture = getenv("PROCESSOR_ARCHITECTURE");
architectureCleanup = onCleanup(@() setenv("PROCESSOR_ARCHITECTURE", priorArchitecture));
if ispc && isempty(priorArchitecture) && computer("arch") == "win64"
    % R/vctrs native shutdown requires this Windows process environment.
    setenv("PROCESSOR_ARCHITECTURE", "AMD64")
end
[status, output] = system(command);
if status ~= 0
    error("rdata:PackageFixtureGenerationFailed", "R table fixture generation failed (%d): %s", status, output)
end
copyfile(scriptFile, cachedSource)
end
