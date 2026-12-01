function plan = buildfile
% Copyright 2026 The MathWorks, Inc.

if isempty(meta.class.fromName("matlab.buildtool.tasks.TestTask"))
    plan = buildplan({@testTask, @testallTask});
    plan.DefaultTasks = "test";
    return
end

import matlab.buildtool.tasks.*
import matlab.unittest.selectors.*
import matlab.unittest.TestSuite

plan = buildplan({@generatecontentsTask, @archiveTask, @docTask, @perftestTask});

plan("clean") = CleanTask;
plan("check") = CodeIssuesTask;

suite = TestSuite.fromFolder("tests", ~HasTag("Slow"), ...
    IncludingSubfolders=true);
testFiles = unique(fullfile(string({suite.BaseFolder}), ...
    string({suite.TestClass}) + ".m"));
testFiles = matlab.buildtool.io.FileCollection.fromPaths(testFiles);

plan("test") = TestTask(testFiles, ...
    SourceFiles = "tbx/rdatareader", ...
    TestResults= "public/testresults.html", ...
    CodeCoverageResults= ["public/coverage.xml", "public/coverage.html"]);

plan("testall") = TestTask("./tests", ...
    SourceFiles = "tbx/rdatareader", ...
    TestResults= "public/testresults.html");

plan("archive").Dependencies = ["generatecontents", "testall", "check", "doc"];
plan("archive").Outputs = fullfile("releases", "rDataReader.mltbx");

plan.DefaultTasks = ["check" "test"];

end

function testTask(~)
runCompatibilityTests(false)
end

function testallTask(~)
runCompatibilityTests(true)
end

function runCompatibilityTests(includeSlow)
suite = testsuite("tests", IncludingSubfolders=true);
if ~includeSlow
    suite = suite.selectIf(~matlab.unittest.selectors.HasTag("Slow"));
end
if ~isfolder("public")
    mkdir("public")
end
runner = matlab.unittest.TestRunner.withTextOutput;
runner.addPlugin(matlab.unittest.plugins.DiagnosticsRecordingPlugin);
runner.addPlugin(matlab.unittest.plugins.XMLPlugin.producingJUnitFormat( ...
    fullfile("public", "testresults.xml")));
results = runner.run(suite);
save(fullfile("public", "testresults.mat"), "results")
summary = struct(Total=numel(results), Passed=sum([results.Passed]), ...
    Failed=sum([results.Failed]), Incomplete=sum([results.Incomplete]), ...
    MATLAB=version, OS=computer);
fileId = fopen(fullfile("public", "testresults.json"), "w");
assert(fileId >= 0, "Cannot write compatibility test summary.")
cleanup = onCleanup(@() fclose(fileId));
fprintf(fileId, "%s", jsonencode(summary, PrettyPrint=true));
disp(summary)
assertSuccess(results)
end

function generatecontentsTask(~)
projectRoot = currentProject().RootFolder;
templateFile = fullfile(projectRoot, "tools", "Contents.inc");
contentsFile = fullfile(projectRoot, "tbx", "rdatareader", "Contents.m");
version = releaseVersion();
dateText = string(datetime("today", Format="dd-MMM-yyyy", Locale="en_US"));

contents = string(fileread(templateFile));
contents = replace(contents, "@VERSION@", version);
contents = replace(contents, "@DATE@", dateText);
if contains(contents, ["@VERSION@", "@DATE@"])
    error("rdata:ContentsTemplate", ...
        "Contents.inc contains an unreplaced release placeholder.")
end

fileId = fopen(contentsFile, "w");
if fileId < 0
    error("rdata:ContentsWrite", "Unable to write %s.", contentsFile)
end
cleanup = onCleanup(@() fclose(fileId));
fprintf(fileId, "%s", contents);
end

function archiveTask(~)
projectRoot = currentProject().RootFolder;
packageRoot = fullfile(projectRoot, "tbx");

for supportFile = ["LICENSE.txt", "SECURITY.md"]
    copyfile(fullfile(projectRoot, supportFile), fullfile(packageRoot, supportFile))
end

opts = matlab.addons.toolbox.ToolboxOptions(packageRoot, ...
    "246c70da-75ae-49a6-a15d-2867a43eb24a");

% md removal
mdfiles = dir( fullfile('tbx', 'doc', '*.md') );
[~,idx] = ismember( fullfile( {mdfiles.folder}, {mdfiles.name}), opts.ToolboxFiles);
opts.ToolboxFiles(idx) = [];

opts.AuthorCompany = "MathWorks";
opts.AuthorEmail = "stheakst@mathworks.com";
opts.AuthorName = "Stuart Theakston";
opts.OutputFile = fullfile(projectRoot, "releases", "rDataReader.mltbx");
opts.Summary = "Import serialized R data files without running R.";
opts.PackageName = "rdatareader";
opts.ToolboxName = "MATLAB Reader for R Data Files";
opts.ToolboxVersion = releaseVersion();
opts.MinimumMatlabRelease = "R2023a";
opts.SupportedPlatforms = struct(Win64=true, Glnxa64=true, Mac=true, MatlabOnline=true);
opts.Readme = fullfile(packageRoot, "README.md");
opts.ToolboxGettingStartedGuide = fullfile(packageRoot, "doc", "mfiles", "GettingStarted.m");
opts.ToolboxMatlabPath = [fullfile(packageRoot, "rdatareader"), fullfile(packageRoot, "doc")];

if ~isfolder(fullfile(projectRoot, "releases"))
    mkdir(fullfile(projectRoot, "releases"))
end

matlab.addons.toolbox.packageToolbox(opts)

end

function version = releaseVersion()
version = string(getenv("RDATAREADER_VERSION"));
if strlength(version) == 0
    version = "0.2.0";
end
if startsWith(version, "v")
    version = extractAfter(version, 1);
end
if isempty(regexp(version, "^\d+\.\d+\.\d+$", "once"))
    error("rdata:InvalidReleaseVersion", ...
        "RDATAREADER_VERSION must use v<major>.<minor>.<patch> format.")
end
end

function docTask(~)
% Generate static help locally, without running example code or remote APIs.
projectRoot = currentProject().RootFolder;
docRoot = fullfile(projectRoot, "tbx", "doc");
python = string(getenv("RDATA_PYTHON"));
if strlength(python) == 0
    python = "python";
end
command = rdata.test.quoteCommandArgument(python) + " " + ...
    rdata.test.quoteCommandArgument(fullfile(projectRoot, "tools", "build_help.py"));
[status, output] = system(command);
if status ~= 0
    error("rdata:HelpBuild", ...
        "Static help failed. Install tools/requirements-build.txt.\n%s", output)
end
% Remove stale converter assets from earlier builds before packaging.
resourceFolder = fullfile(docRoot, "resources");
assert(startsWith(string(resourceFolder), string(projectRoot) + filesep))
if isfolder(resourceFolder)
    rmdir(resourceFolder, "s")
end
builddocsearchdb(docRoot)
generatedMetadata = fullfile(docRoot, "custom_toolbox.json");
if isfile(generatedMetadata)
    delete(generatedMetadata)
end
end

function perftestTask(~)
import matlab.perftest.TimeExperiment
testFile = fullfile(currentProject().RootFolder, "tests", ...
    "performance", "largeVectorPerformanceTest.m");
suite = testsuite(testFile);
experiment = TimeExperiment.withFixedSampleSize(4);
results = run(experiment, suite);
displayTimingSummary(results)

fixture = fullfile(tempdir, "matlab-r-reader-benchmarks", "table_1000000.rds");
[beforeMemory, ~] = memory;
peakBefore = processPeakWorkingSet();
[value, metadata] = readrds(fixture); %#ok<ASGLU>
[afterMemory, ~] = memory;
peakAfter = processPeakWorkingSet();

fileInfo = dir(fixture);
valueInfo = whos("value");
metadataInfo = whos("metadata");
memoryObservation = table( ...
    fileInfo.bytes/2^20, ...
    (valueInfo.bytes + metadataInfo.bytes)/2^20, ...
    beforeMemory.MemUsedMATLAB/2^20, ...
    afterMemory.MemUsedMATLAB/2^20, ...
    peakBefore/2^20, ...
    peakAfter/2^20, ...
    VariableNames=[ ...
        "InputFileMB", ...
        "ReturnedValueAndMetadataMB", ...
        "MatlabMemoryBeforeMB", ...
        "MatlabMemoryAfterMB", ...
        "ProcessPeakBeforeMB", ...
        "ProcessPeakAfterMB"]);
disp(memoryObservation)
end

function displayTimingSummary(results)
numResults = numel(results);
testName = strings(numResults, 1);
medianSeconds = zeros(numResults, 1);
minimumSeconds = zeros(numResults, 1);
maximumSeconds = zeros(numResults, 1);
for k = 1:numResults
    samples = results(k).Samples.MeasuredTime;
    testName(k) = string(results(k).Name);
    medianSeconds(k) = median(samples);
    minimumSeconds(k) = min(samples);
    maximumSeconds(k) = max(samples);
end
disp(table(testName, medianSeconds, minimumSeconds, maximumSeconds))
end

function bytes = processPeakWorkingSet()
bytes = NaN;
if ~ispc
    return
end

try
    process = System.Diagnostics.Process.GetCurrentProcess();
    process.Refresh();
    bytes = double(process.PeakWorkingSet64);
catch
    % Peak working set is optional diagnostic information.
end
end
