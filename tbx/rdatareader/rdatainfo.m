function info = rdatainfo(filename)
%RDATAINFO - Return metadata for an R serialized data file
%   INFO = RDATAINFO(FILENAME) inspects an .rds, .rda, .RData, or .Rdata
%   file without returning a converted payload. Temporal schema checks
%   may construct budgeted validation arrays.
%
%   Supported payloads are parsed to produce summaries. Top-level
%   unsupported R runtime objects are reported with stable diagnostics.
%
%   INFO is a scalar structure. Its file fields are Filename, FileType,
%   Compression, SaveHeader, SerializationFormat, SerializationVersion,
%   WriterVersion, MinReaderVersion, and NativeEncoding. Objects is a table
%   with Name, RType, RClass, Size, Supported, ConversionStatus, and
%   Diagnostic variables. Warnings reports stored class interpretations.
%   Supported indicates whether the top-level representation is recognized.
%   Nested content can still be unsupported during conversion.
%
%   Example: Inspect the objects saved in an R workspace
%       info = rdatainfo("workspace.RData");
%       disp(info.Objects)
%
%   See also readrds, readrdata, rdata2table

% Copyright 2026 The MathWorks, Inc.

arguments
    filename (1,1) string {mustBeFile}
end

options = struct(Limits=rdata.internal.defaultLimits());

parsed = rdata.internal.parseRFile(filename, options);
numObjects = 1;
if isfield(parsed, "Objects")
    numObjects = numel(parsed.Objects);
end
parsed.State.reserveAllocation(256*numObjects, options.Limits)
options.State = parsed.State;

if parsed.FileInfo.FileType == "RData"
    objectNames = [parsed.Objects.Name].';
    objectTypes = strings(numel(parsed.Objects), 1);
    objectClasses = strings(numel(parsed.Objects), 1);
    objectSizes = strings(numel(parsed.Objects), 1);
    objectSupported = false(numel(parsed.Objects), 1);
    conversionStatuses = strings(numel(parsed.Objects), 1);
    diagnostics = strings(numel(parsed.Objects), 1);
    for k = 1:numel(parsed.Objects)
        [summary,classification] = rdata.internal.summarizeRObject(parsed.Objects(k).Object,options);
        objectTypes(k) = summary.RType;
        objectClasses(k) = strjoin(summary.RClass, ",");
        objectSizes(k) = strjoin(string(summary.Size), "x");
        objectSupported(k) = summary.Supported;
        conversionStatuses(k) = summary.ConversionStatus;
        diagnostics(k) = summary.Diagnostic;
        collectClassDiagnostics(parsed.Objects(k).Object, "$.Objects(" + k + ")", options,classification)
    end
else
    [summary,classification] = rdata.internal.summarizeRObject(parsed.Object,options);
    objectNames = "";
    objectTypes = summary.RType;
    objectClasses = strjoin(summary.RClass, ",");
    objectSizes = strjoin(string(summary.Size), "x");
    objectSupported = summary.Supported;
    conversionStatuses = summary.ConversionStatus;
    diagnostics = summary.Diagnostic;
    collectClassDiagnostics(parsed.Object, "$", options,classification)
end

info = parsed.FileInfo;
info.Objects = table(objectNames, objectTypes, objectClasses, objectSizes, objectSupported, conversionStatuses, diagnostics, ...
    VariableNames=["Name", "RType", "RClass", "Size", "Supported", "ConversionStatus", "Diagnostic"]);
info.Warnings = strings(0, 1);
if ~isempty(parsed.State.UnmappedClasses)
    info.Warnings = "Stored class behavior is not mapped for " + join(unique(parsed.State.UnmappedClasses, "stable"), ", ") + ...
        " at " + join(unique(parsed.State.UnmappedPaths, "stable"), ", ");
end
end

function collectClassDiagnostics(robj, path, options, classification)
if nargin < 4
    classification = rdata.internal.classifyRObject(robj,options);
end
if classification.ConversionStatus == "storage-only"
    options.State.recordUnmappedClass(classification.UnmappedClasses, path, options.Limits)
end
if robj.Type == "VECSXP" && classification.Supported
    for k = 1:numel(robj.Value)
        if k == classification.IndexColumn && ~isempty(classification.IndexClassification)
            collectClassDiagnostics(robj.Value{k}, path + ".Children(" + k + ")", options,classification.IndexClassification)
        else
            collectClassDiagnostics(robj.Value{k}, path + ".Children(" + k + ")", options)
        end
    end
end
end
