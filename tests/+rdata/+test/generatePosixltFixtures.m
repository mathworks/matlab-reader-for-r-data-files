function fixtureRoot = generatePosixltFixtures(projectRoot, options)
%generatePosixltFixtures - Cache balanced POSIXlt and civil-time diagnostics
%   ROOT = generatePosixltFixtures(projectRoot) generates base-R sources
%   and independent epoch/missingness oracles for date/time conversion.
%
%   ROOT = generatePosixltFixtures(...,Force=TF) regenerates cached files
%   when TF is true. R remains a development dependency only.

% Copyright 2026 The MathWorks, Inc.

arguments
    projectRoot (1,1) string
    options.Force (1,1) logical = false
end
fixtureRoot = fullfile(projectRoot, "tests", "testdata", "synthetic", "posixlt");
scriptFile = fullfile(projectRoot, "tests", "tools", "generatePosixltFixtures.R");
cachedSource = fullfile(fixtureRoot, "fixture-source.R");
ids = ["posixlt_utc", "posixlt_dst", "posixlt_old", "posixlt_old_utc", "posixlt_fraction", "posixlt_fixed", ...
    "posixlt_empty", "posixlt_old_new_york", "posixlt_old_lord_howe", ...
    "posixlt_ragged", "posixlt_bad_day", "posixlt_leap_second", "posixlt_partial_missing", ...
    "posixlt_bad_zone", "posixlt_ambiguous", "posixlt_conflicting_offset", "posixlt_conflicting_dst", ...
    "posixlt_unspecified_zone", "posixlt_nonexistent", "posixlt_offset_no_zone", "posixlt_old_fixed", ...
    "posixlt_unverified_offsetless", "posixlt_table", "posixct_empty_first_zone", "posixct_invalid_zone"];
formats = ["xdr_v2", "xdr_v3", "native_v2", "native_v3", "gzip_v2", "gzip_v3"];
required = fullfile(fixtureRoot, "rds", reshape(ids(:) + "_" + formats + ".rds", [], 1));
required = [required; fullfile(fixtureRoot, "oracle", ids(1:9).' + ".tsv"); ...
    fullfile(fixtureRoot, "rdata", "posixlt_workspace.rda"); fullfile(fixtureRoot, "oracle", "session-info.txt")];
if ~options.Force && all(isfile(required)) && isfile(cachedSource) && ...
        strcmp(fileread(cachedSource), fileread(scriptFile))
    return
end
rscript = rdata.test.findRscript();
if strlength(rscript) == 0
    error("rdata:MissingRscript", "Rscript is required for POSIXlt fixture generation.")
end
command = rdata.test.quoteCommandArgument(rscript) + " " + ...
    rdata.test.quoteCommandArgument(scriptFile) + " " + rdata.test.quoteCommandArgument(fixtureRoot);
[status, output] = system(command);
if status ~= 0
    error("rdata:FixtureGenerationFailed", "R POSIXlt fixture generation failed: %s", output)
end
copyfile(scriptFile, cachedSource)
end
