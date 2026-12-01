function fixtureRoot = generateBenchmarkFixtures(outputFolder, options)
%GENERATEBENCHMARKFIXTURES Generate large R fixtures outside the repository.

% Copyright 2026 The MathWorks, Inc.

arguments
    outputFolder (1,1) string = fullfile(tempdir, "matlab-r-reader-benchmarks")
    options.Force (1,1) logical = false
end

requiredFiles = [
    "integer_100000.rds"
    "integer_1000000.rds"
    "real_100000.rds"
    "real_1000000.rds"
    "complex_100000.rds"
    "complex_1000000.rds"
    "table_1000000.rds"
    "table_100000.rds"
    "real_8000000.rds"
    "strings_10000.rds"
    "strings_100000.rds"
    "nested_10000.rds"
    "nested_100000.rds"
    "sparse_10000.rds"
    "sparse_100000.rds"
    "altrep_1000000.rds"
];
fixtureRoot = outputFolder;
projectRoot = currentProject().RootFolder;
scriptFile = fullfile(projectRoot, "tests", "performance", "generateBenchmarkFixtures.R");
cachedSource = fullfile(fixtureRoot, "fixture-source.R");
if ~options.Force && all(isfile(fullfile(fixtureRoot, requiredFiles))) && isfile(cachedSource) && ...
        strcmp(fileread(cachedSource), fileread(scriptFile))
    return
end
rscript = rdata.test.findRscript();
if strlength(rscript) == 0
    error("rdata:MissingRscript", ...
        "Rscript is required to generate benchmark fixtures. Set RDATA_RSCRIPT to its executable.")
end

projectRoot = currentProject().RootFolder;
scriptFile = fullfile(projectRoot, "tests", "performance", "generateBenchmarkFixtures.R");
command = rdata.test.quoteCommandArgument(rscript) + " " + ...
    rdata.test.quoteCommandArgument(scriptFile) + " " + ...
    rdata.test.quoteCommandArgument(fixtureRoot);
[status, output] = system(command);
if status ~= 0
    error("rdata:FixtureGenerationFailed", ...
        "R benchmark fixture generation failed with status %d: %s", status, output)
end
copyfile(scriptFile, cachedSource)
end
