function [value, metadata] = readrds(filename, options)
%READRDS - Read one object from an R serialized data file
%   X = READRDS(FILENAME) reads an R serialized single-object file and
%   converts supported R data objects to MATLAB values.
%
%   [X,METADATA] = READRDS(...) also returns file and object metadata.
%
%   X = READRDS(...,TextType=TEXTTYPE) also selects the representation
%   for R character vectors. TEXTTYPE must be:
%       "string"  - (default) Return a string array and preserve missing.
%       "cellstr" - Return a cell array of character vectors.
%
%   X = READRDS(...,IntegerType=INTEGERTYPE) also selects the
%   representation for R integer vectors. INTEGERTYPE must be:
%       "double" - (default) Return doubles and represent R NA as NaN.
%       "int32"  - Return int32 values, including the R NA sentinel.
%   R integer64 uses bit-encoded REALSXP and always returns exact int64,
%   including intmin("int64") for R NA. INTEGERTYPE does not change it.
%
%   X = READRDS(...,PreserveUnsupported=MODE) also controls unsupported
%   R objects. MODE must be:
%       "error"  - (default) Throw an error.
%       "opaque" - Return a diagnostic placeholder structure.
%       "raw"    - Return the unstable internal parsed representation.
%   These modes require a complete parsed record. Unknown wire layouts
%   raise rdata:UnsupportedSerializationType in every mode. Runtime
%   references remain inert IDs. Opaque diagnostics include ReasonCode.
%
%   X = READRDS(...,AttachMetadata=TF) also controls table metadata.
%   TF is true by default. When TF is false, READRDS omits metadata from
%   all converted tables but does not change the METADATA output.
%
%   [...] = READRDS(...,MetadataDetail=DETAIL) also selects metadata depth.
%   DETAIL must be "summary" (default) or "full". Full detail adds ordered
%   Children and AttributeValues, DimNames, DimNameLabels, and Diagnostics.
%   It remains available in METADATA when AttachMetadata=false.
%
%   [...] = READRDS(...,TsTimeBasis=BASIS) also chooses how R ts/mts
%   indexes are interpreted. BASIS is "numeric" (default) or "calendar".
%   Numeric coordinates remain an Index table variable. Calendar mode uses
%   unzoned annual, quarterly, or monthly period starts in a timetable.
%   Supported xts/zoo indexes retain their declared date/time units; numeric
%   zoo indexes remain tables. TsTimeBasis applies only to ts/mts.
%
%   [...] = READRDS(...,UnmappedClassAction=ACTION) also selects handling
%   of benign unmapped classes. ACTION is "warn" (default), "error", or
%   "storage". Warn reports classes/paths once per import; storage keeps
%   data without the warning. Neither bypasses unsafe encodings or errors.
%
%   METADATA is a scalar structure. Its file fields are Filename,
%   FileType, Compression, SerializationFormat, SerializationVersion,
%   WriterVersion, MinReaderVersion, and NativeEncoding. Its object fields
%   are ObjectName, RType, RClass, Names, Dimensions, Encoding, RawBytes,
%   Missing, IsReference, ReferenceIndex, Attributes, ParsingStatus, and
%   ReasonCode. ParsingStatus distinguishes data and inert records.
%   MATLABType records the actual converted class. MissingMask follows
%   source array dimensions; NaNMask excludes R NA. Complex values also
%   provide RealMissingMask, ImagMissingMask, RealNaNMask, and ImagNaNMask.
%   Inapplicable masks are empty. NaN payload bits are not guaranteed.
%   R dgCMatrix imports as a sparse double matrix. Its masks follow stored
%   entry order; full metadata retains source CSC pointers/indexes and labels.
%   DataTable and Tsibble describe supported package keys/indexes and source
%   interval records. Package methods and grouping caches remain informational.
%   Balanced POSIXlt uses reliable offsets or supported unique zone/DST rules.
%   Its masks follow dates; full children retain component missingness. Leap
%   seconds and unverified offsetless histories remain unsupported. POSIXct
%   uses the first tzone identifier; an empty identifier uses UTC, not a later
%   abbreviation. Full metadata and inspection describe assumed display zones.
%   Altrep retains original alternative-vector identity/state summaries after
%   supported materialization. Unknown encodings remain explicit diagnostics;
%   re-saving with R serialization version 2 can materialize their vectors.
%
%   A converted table stores per-variable metadata in
%   T.Properties.CustomProperties.RDataVariableMetadata. This table
%   contains VariableName, RType, RClass, MissingMask, Encoding, Names,
%   Dimensions, Levels, IsOrdered, and MATLABType. RClass and RowNames are
%   stored in T.Properties.UserData.RDataMetadata.
%
%   With TextType="cellstr", R missing and empty strings both become ''.
%   For a top-level character vector, use METADATA.Missing to distinguish
%   them. For a direct table variable, use its MissingMask. Nested
%   character vectors in lists expose child masks with MetadataDetail="full".
%   Logical R NA becomes false, integer R NA becomes NaN for the default
%   IntegerType, and real and complex R NA values become NaN payloads.
%   Missing masks preserve these distinctions where applicable.
%
%   Example: Import a data frame and inspect its column metadata
%       T = readrds("data.rds");
%       columnMetadata = ...
%           T.Properties.CustomProperties.RDataVariableMetadata
%
%   See also readrdata, rdata2table, rdatainfo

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

parsed = rdata.internal.parseRFile(filename, options, "RDS");
options.State = parsed.State;
options.FileInfo = parsed.FileInfo;
if nargout > 1
    [value, metadata] = rdata.internal.convertRObject(parsed.Object, options);
else
    value = rdata.internal.convertRObject(parsed.Object, options);
end
rdata.internal.emitClassWarnings(options)

end
