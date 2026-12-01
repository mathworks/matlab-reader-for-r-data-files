function measurements = measureImportBenchmarks(options)
%measureImportBenchmarks - Record repeatable import timings and allocation costs
%   T = measureImportBenchmarks writes a JSON manifest under tempdir using
%   the development benchmark fixtures. Profiling is a separate import;
%   profiler stage times include instrumentation overhead.
%
%   T = measureImportBenchmarks(Files=FILES,Modes=MODES,Samples=N) selects
%   fixture basenames, metadata modes, and the number of warm timing samples.
%   Modes are one, summary, full, and off. ManifestFile selects the JSON file.

% Copyright 2026 The MathWorks, Inc.

arguments
    options.Files (1,:) string = ["real_100000","real_1000000","real_8000000", ...
        "integer_1000000","complex_1000000","table_100000","table_1000000", ...
        "strings_10000","strings_100000","nested_10000","nested_100000", ...
        "sparse_10000","sparse_100000","altrep_1000000"]
    options.Modes (1,:) string {mustBeMember(options.Modes,["one","summary","full","off"])} = ...
        ["one","summary","full","off"]
    options.Samples (1,1) double {mustBeInteger,mustBePositive} = 3
    options.ManifestFile (1,1) string = fullfile(tempdir,"rdata-import-benchmarks.json")
end
fixtures = rdata.test.generateBenchmarkFixtures();
rows = cell(numel(options.Files)*numel(options.Modes),1);
index = 0;
for file = options.Files
    filename = fullfile(fixtures,file+".rds");
    for mode = options.Modes
        importFile(filename,mode);
        seconds = zeros(options.Samples,1);
        for sample = 1:options.Samples
            timer = tic;
            [value,metadata] = importFile(filename,mode); %#ok<ASGLU> both outputs measured by whos below
            seconds(sample) = toc(timer);
        end
        sizes = whos("value","metadata");
        returnedBytes = sum([sizes.bytes]);
        profile("-memory","on")
        profileCleanup = onCleanup(@() profile("off"));
        importFile(filename,mode);
        profile("off")
        report = profile("info");
        clear profileCleanup
        functions = report.FunctionTable;
        allocation = NaN;
        if ~isempty(functions) && isfield(functions,"TotalMemAllocated")
            allocation = max([functions.TotalMemAllocated]);
        end
        info = dir(filename);
        index = index + 1;
        rows{index} = struct(Id=file+"_"+mode, InputBytes=info.bytes, ...
            ExpandedBytes=info.bytes, Compression="none", SerializationVersion=3, ...
            Shape=string(mat2str(size(value))), MATLABType=string(class(value)), ...
            Mode=mode, Samples=seconds, MedianSeconds=median(seconds), ReturnedBytes=returnedBytes, ...
            ProfilerAllocatedBytes=allocation, ProfiledParseSeconds=stageTime(functions,"parseRFile"), ...
            ProfiledConversionSeconds=stageTime(functions,"convertRObject"), ...
            ProfiledMetadataSeconds=stageTime(functions,"makeMetadata"), ...
            PeakProcessBytes=NaN, MATLAB=version, OS=computer);
    end
end
measurements = struct2table(vertcat(rows{:}));
fid = fopen(options.ManifestFile,"w");
assert(fid >= 0,"Unable to write benchmark manifest.")
cleanup = onCleanup(@() fclose(fid));
fprintf(fid,"%s",jsonencode(table2struct(measurements),PrettyPrint=true));
end

function [value,metadata] = importFile(file,mode)
metadata = [];
switch mode
    case "one"
        value = readrds(file);
    case "summary"
        [value,metadata] = readrds(file);
    case "full"
        [value,metadata] = readrds(file,MetadataDetail="full");
    case "off"
        [value,metadata] = readrds(file,AttachMetadata=false);
end
end

function seconds = stageTime(functions,name)
names = string({functions.FunctionName});
selected = endsWith(names,"."+name) | names == name;
seconds = sum([functions(selected).TotalTime]);
end
