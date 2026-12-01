function summary = validate_installed_toolbox(archive, sourceRoot, reportFolder)
%validate_installed_toolbox - Check installed APIs on a clean runtime path
%   SUMMARY = validate_installed_toolbox(ARCHIVE,SOURCE,REPORTS) installs
%   the package in temporary storage, closes SOURCE, and verifies imports
%   without development executables on PATH. Installation is removed.

% Copyright 2026 The MathWorks, Inc.

arguments
    archive (1,1) string {mustBeFile}
    sourceRoot (1,1) string {mustBeFolder}
    reportFolder (1,1) string
end
originalPath = path;
originalFolder = string(pwd);
originalEnvironment = getenv("PATH");
pathCleanup = onCleanup(@() path(originalPath));
folderCleanup = onCleanup(@() cd(originalFolder));
environmentCleanup = onCleanup(@() setenv("PATH", originalEnvironment));
project = matlab.project.rootProject;
if ~isempty(project)
    close(project)
end
temporary = string(tempname);
mkdir(temporary)
cd(temporary)
config = settings;
installation = config.matlab.addons.InstallationFolder;
installation.TemporaryValue = temporary;
settingCleanup = onCleanup(@() clearTemporaryValue(installation));
addon = matlab.addons.toolbox.installToolbox(archive, true);
addonCleanup = onCleanup(@() matlab.addons.toolbox.uninstallToolbox(addon));
reader = string(which("readrds"));
assert(startsWith(reader, temporary), "Validation resolved to source rather than installed toolbox.")
assert(isempty(matlab.project.rootProject), "Source project remains open.")
runtimePath = fullfile(matlabroot, "bin");
if ispc
    runtimePath = runtimePath + pathsep + fullfile(getenv("SystemRoot"), "System32");
    lookup = "where ";
else
    lookup = "command -v ";
end
setenv("PATH", runtimePath)
[rStatus, ~] = system(lookup + "Rscript");
[pythonStatus, ~] = system(lookup + "python");
[python3Status, ~] = system(lookup + "python3");
assert(rStatus ~= 0 && pythonStatus ~= 0 && python3Status ~= 0, "Development executables remain on runtime PATH.")
fixtures = fullfile(sourceRoot, "tests", "testdata");
[value, metadata] = readrds(fullfile(fixtures, "synthetic", "rds", "real_vector.rds"));
assert(value(1) == 1.5 && isequal(metadata.Missing(1:3), [false; true; false]))
workspace = readrdata(fullfile(fixtures, "synthetic", "rdata", "primitive_workspace_gzip.rda"));
assert(~isempty(workspace))
frame = rdata2table(fullfile(fixtures, "synthetic", "rds", "simple_data_frame.rds"));
assert(isequal(size(frame), [3 5]))
info = rdatainfo(fullfile(fixtures, "synthetic", "rds", "real_vector.rds"));
assert(info.Objects.Supported)
ids = readrds(fullfile(fixtures, "packages", "rds", "integer64_exact_xdr_v3.rds"));
assert(isa(ids, "int64") && ids(4) == bitshift(int64(1), 53)+1)
matrix = readrds(fullfile(fixtures, "packages", "sparse", "rds", "sparse_dgc_gzip_v3.rds"));
assert(issparse(matrix))
mixed = fullfile(fixtures, "packages", "review", "rdata", "mixed_adapters_gzip_v3.rda");
for detail = ["summary", "full"]
    for attach = [false, true]
        [workspace, metadata] = readrdata(mixed, MetadataDetail=detail, AttachMetadata=attach);
        assert(workspace{"scalar"} == 42 && issparse(workspace{"mat"}))
        assert(numel(metadata.Objects) == 6 && ~isempty(metadata.Objects(2).TimeSeries))
        assert(isfield(metadata.Objects, "Children") == (detail == "full"))
    end
end
mixed = fullfile(fixtures, "packages", "review", "rdata", "mixed_unsupported_gzip_v3.rda");
for preserve = ["opaque", "raw"]
    [workspace, metadata] = readrdata(mixed, MetadataDetail="full", PreserveUnsupported=preserve);
    assert(isstruct(workspace{"opaque"}) && numel(metadata.Objects) == 7)
    assert(metadata.Objects(7).ConversionStatus == "opaque")
end
periods = fullfile(fixtures, "packages", "review", "rds");
base = readrds(fullfile(periods, "period_yearmon_base_xdr_v2.rds"));
[custom, metadata] = readrds(fullfile(periods, "period_yearmon_custom_xdr_v2.rds"), UnmappedClassAction="storage");
assert(isequaln(custom, base) && metadata.ConversionStatus == "storage-only")
wrapped = readrds(fullfile(periods, "period_yearmon_asis_xdr_v2.rds"), UnmappedClassAction="error");
assert(isequaln(wrapped, base))
summary = struct(Passed=13, Failed=0, Incomplete=0, MATLAB=version, OS=computer, ...
    PackageVersion=addon.Version, ReaderPath=reader, SourceProjectOpen=false, RscriptOnPath=false, PythonOnPath=false);
if ~isfolder(reportFolder)
    mkdir(reportFolder)
end
fid = fopen(fullfile(reportFolder, "installed-runtime.json"), "w");
assert(fid >= 0, "Cannot write installed validation report.")
fileCleanup = onCleanup(@() fclose(fid));
fprintf(fid, "%s", jsonencode(summary, PrettyPrint=true));
end
