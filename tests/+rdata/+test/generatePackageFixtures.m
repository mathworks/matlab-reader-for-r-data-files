function fixtureRoot = generatePackageFixtures(projectRoot, options)
%generatePackageFixtures - Generate development R package fixtures
%   ROOT = generatePackageFixtures(projectRoot) generates deterministic
%   fixtures and independent R oracles in tests/testdata/packages.
%
%   ROOT = generatePackageFixtures(...,Force=TF) regenerates cached files
%   when TF is true. R and the fixture packages are development tools only.

% Copyright 2026 The MathWorks, Inc.

arguments
    projectRoot (1,1) string
    options.Force (1,1) logical = false
end

fixtureRoot = fullfile(projectRoot, "tests", "testdata", "packages");
scriptFile = fullfile(projectRoot, "tests", "tools", "generatePackageFixtures.R");
cachedSource = fullfile(fixtureRoot, "fixture-source.R");
formats = ["xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"];
ids = ["integer64_exact", "integer64_nan_bits", "integer64_table", "integer64_nested", ...
    "integer64_matrix", "integer64_empty", "integer64_wrong_storage", "real_na_nan", "complex_na_parts"];
required = fullfile(fixtureRoot, "rds", reshape(ids(:) + "_" + formats + ".rds", [], 1));
required = [required; fullfile(fixtureRoot, "rdata", "integer64_workspace.rda"); ...
    fullfile(fixtureRoot, "oracle", ["integer64_exact.tsv"; "integer64_nan_bits.tsv"; ...
    "real_na_nan.tsv"; "complex_na_parts.tsv"; "package-versions.tsv"; "session-info.txt"])];
if ~options.Force && all(isfile(required)) && isfile(cachedSource) && ...
        strcmp(fileread(cachedSource), fileread(scriptFile))
    return
end
rscript = rdata.test.findRscript();
if strlength(rscript) == 0
    error("rdata:MissingRscript", "Rscript is required for package fixture generation.")
end
command = rdata.test.quoteCommandArgument(rscript) + " " + ...
    rdata.test.quoteCommandArgument(scriptFile) + " " + rdata.test.quoteCommandArgument(fixtureRoot);
[status, output] = system(command);
if status ~= 0
    error("rdata:PackageFixtureGenerationFailed", "R package fixture generation failed: %s", output)
end
copyfile(scriptFile, cachedSource)
end
