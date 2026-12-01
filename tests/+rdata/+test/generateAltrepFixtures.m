function fixtureRoot = generateAltrepFixtures(projectRoot, options)
%generateAltrepFixtures - Cache actual base ALTREP sources and R oracles
%   ROOT = generateAltrepFixtures(projectRoot) creates compact sequences,
%   sorted wrappers, and deferred-string diagnostic sources.
%
%   ROOT = generateAltrepFixtures(...,Force=TF) regenerates cached files
%   when TF is true. R is a development dependency only.

% Copyright 2026 The MathWorks, Inc.

arguments
    projectRoot (1,1) string
    options.Force (1,1) logical = false
end
fixtureRoot = fullfile(projectRoot, "tests", "testdata", "synthetic", "altrep");
scriptFile = fullfile(projectRoot, "tests", "tools", "generateAltrepFixtures.R");
cachedSource = fullfile(fixtureRoot, "fixture-source.R");
ids = ["altrep_int_asc", "altrep_int_desc", "altrep_real", "altrep_real_desc", ...
    "altrep_wrap_integer", "altrep_wrap_real", "altrep_deferred"];
formats = ["xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"];
required = fullfile(fixtureRoot, "rds", reshape(ids(:) + "_" + formats + ".rds", [], 1));
required = [required; fullfile(fixtureRoot, "oracle", ids(1:6).' + ".tsv"); ...
    fullfile(fixtureRoot, "oracle", ids(:) + "_inspect.txt"); ...
    fullfile(fixtureRoot, "oracle", ["altrep_deferred_values.txt"; "session-info.txt"])];
if ~options.Force && all(isfile(required)) && isfile(cachedSource) && ...
        strcmp(fileread(cachedSource), fileread(scriptFile))
    return
end
rscript = rdata.test.findRscript();
if strlength(rscript) == 0
    error("rdata:MissingRscript", "Rscript is required for ALTREP fixture generation.")
end
command = rdata.test.quoteCommandArgument(rscript) + " " + ...
    rdata.test.quoteCommandArgument(scriptFile) + " " + rdata.test.quoteCommandArgument(fixtureRoot);
[status, output] = system(command);
if status ~= 0
    error("rdata:FixtureGenerationFailed", "R ALTREP fixture generation failed: %s", output)
end
copyfile(scriptFile, cachedSource)
end
