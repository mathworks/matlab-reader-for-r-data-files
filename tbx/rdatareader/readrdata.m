function [workspace, metadata] = readrdata(filename, options)
%READRDATA - Read named objects from an R workspace file
%   S = READRDATA(FILENAME) reads an R workspace save file and returns a
%   dictionary containing supported saved objects.
%
%   [S,METADATA] = READRDATA(...) also returns file and object metadata.
%
%   S = READRDATA(...,TextType=TEXTTYPE) also selects the representation
%   for R character vectors. TEXTTYPE must be:
%       "string"  - (default) Return a string array and preserve missing.
%       "cellstr" - Return a cell array of character vectors.
%
%   S = READRDATA(...,IntegerType=INTEGERTYPE) also selects the
%   representation for R integer vectors. INTEGERTYPE must be:
%       "double" - (default) Return doubles and represent R NA as NaN.
%       "int32"  - Return int32 values, including the R NA sentinel.
%   R integer64 uses bit-encoded REALSXP and always returns exact int64,
%   including intmin("int64") for R NA. INTEGERTYPE does not change it.
%
%   S = READRDATA(...,PreserveUnsupported=MODE) also controls unsupported
%   R objects. MODE must be:
%       "error"  - (default) Throw an error.
%       "opaque" - Return a diagnostic placeholder structure.
%       "raw"    - Return the unstable internal parsed representation.
%   These modes require a complete parsed record. Unknown wire layouts
%   raise rdata:UnsupportedSerializationType in every mode. Runtime
%   references remain inert IDs. Opaque diagnostics include ReasonCode.
%
%   S = READRDATA(...,AttachMetadata=TF) also controls table metadata.
%   TF is true by default. When TF is false, READRDATA omits metadata from
%   all converted tables but does not change the METADATA output.
%
%   [...] = READRDATA(...,MetadataDetail=DETAIL) also selects metadata depth.
%   DETAIL must be "summary" (default) or "full". Full detail adds ordered
%   source trees in METADATA.Objects, including attributes and child masks.
%   It remains available when AttachMetadata=false.
%
%   [...] = READRDATA(...,TsTimeBasis=BASIS) also interprets ts/mts indexes.
%   BASIS is "numeric" (default) or explicit "calendar" period starts for
%   validated annual, quarterly, or monthly series.
%   Supported xts/zoo indexes retain declared date/time units or numeric
%   coordinates. TsTimeBasis applies only to ts/mts.
%
%   [...] = READRDATA(...,UnmappedClassAction=ACTION) also selects handling
%   of benign unmapped classes. ACTION is "warn" (default), "error", or
%   "storage". Warn aggregates classes/paths once; storage keeps data
%   without the warning. Unsafe encodings and corruption still fail.
%
%   METADATA is a scalar structure. Its file fields are Filename,
%   FileType, Compression, SerializationFormat, SerializationVersion,
%   WriterVersion, MinReaderVersion, and NativeEncoding. Objects is a
%   structure array with the object metadata fields documented by READRDS.
%
%   A converted table stores per-variable metadata in
%   T.Properties.CustomProperties.RDataVariableMetadata. Table-level
%   metadata is stored in T.Properties.UserData.RDataMetadata. These
%   locations also apply to tables stored in the returned dictionary.
%
%   With TextType="cellstr", R missing and empty strings both become ''.
%   For a saved top-level character vector, use
%   METADATA.Objects(k).Missing to distinguish them. For a direct table
%   variable, use its MissingMask. Full metadata exposes masks for nested
%   character vectors through Children. Missing masks also preserve
%   lossy logical, integer, real, and complex missing-value conversions
%   where applicable.
%
%   Example: Import a workspace and retrieve an object by its R name
%       S = readrdata("workspace.RData");
%       value = S{"object name"}
%
%   See also readrds, rdata2table, rdatainfo

% Copyright 2026 The MathWorks, Inc.

arguments
    filename (1,1) string {mustBeFile}
    options.TextType (1,1) string {mustBeMember(options.TextType, ["string", "cellstr"])} = "string"
    options.IntegerType (1,1) string {mustBeMember(options.IntegerType, ["double", "int32"])} = "double"
    options.PreserveUnsupported (1,1) string ...
        {mustBeMember(options.PreserveUnsupported, ["error", "opaque", "raw"])} = "error"
    options.AttachMetadata (1,1) logical = true
    options.TsTimeBasis (1,1) string {mustBeMember(options.TsTimeBasis, ["numeric", "calendar"])} = "numeric"
    options.MetadataDetail (1,1) string {mustBeMember(options.MetadataDetail, ["summary", "full"])} = "summary"
    options.UnmappedClassAction (1,1) string ...
        {mustBeMember(options.UnmappedClassAction, ["warn", "error", "storage"])} = "warn"
end

options.Limits = rdata.internal.defaultLimits();
parsed = rdata.internal.parseRFile(filename, options, "RData");
options.State = parsed.State;
options.FileInfo = parsed.FileInfo;

objects = parsed.Objects(:);
names = [objects.Name].';

% Workspace dictionary
if nargout > 1
    [workspace, nodes] = rdata.internal.convertNamedObjects({objects.Object}.', names, options);
    objectMetadata = [nodes{:}];

    metadata = struct( ...
        Filename=parsed.FileInfo.Filename, ...
        FileType=parsed.FileInfo.FileType, ...
        Compression=parsed.FileInfo.Compression, ...
        SerializationFormat=parsed.FileInfo.SerializationFormat, ...
        SerializationVersion=parsed.FileInfo.SerializationVersion, ...
        WriterVersion=parsed.FileInfo.WriterVersion, ...
        MinReaderVersion=parsed.FileInfo.MinReaderVersion, ...
        NativeEncoding=parsed.FileInfo.NativeEncoding, ...
        Objects=objectMetadata);
else
    workspace = rdata.internal.convertNamedObjects({objects.Object}.', names, options);
end
rdata.internal.emitClassWarnings(options)

end
