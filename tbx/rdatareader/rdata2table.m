function T = rdata2table(filename, options)
%rdata2table - Read a tabular R object as a MATLAB table or timetable
%   T = rdata2table(FILENAME) reads an .rds or single-table .RData file and
%   returns the imported table. File type is detected from the contents.
%
%   TT = rdata2table(...,OutputType="timetable") uses the Time variable
%   as row times for ordinary tables. A tsibble uses its declared index.
%   Its values must be datetimes or durations; key columns remain variables.
%
%   TT = rdata2table(...,OutputType="timetable",RowTimes=NAME) uses the
%   variable NAME instead. RowTimes is ignored for table output.
%
%   T = rdata2table(...,TextType=TEXTTYPE) also selects the representation
%   for R character vectors. TEXTTYPE must be:
%       "string"  - (default) Return a string array and preserve missing.
%       "cellstr" - Return a cell array of character vectors.
%
%   T = rdata2table(...,IntegerType=INTEGERTYPE) also selects the
%   representation for R integer vectors. INTEGERTYPE must be:
%       "double" - (default) Return doubles and represent R NA as NaN.
%       "int32"  - Return int32 values, including the R NA sentinel.
%   R integer64 uses bit-encoded REALSXP and always returns exact int64,
%   including intmin("int64") for R NA. INTEGERTYPE does not change it.
%
%   T = rdata2table(...,PreserveUnsupported=MODE) also controls unsupported
%   nested R objects. MODE must be:
%       "error"  - (default) Throw an error.
%       "opaque" - Return a diagnostic placeholder structure.
%       "raw"    - Return the unstable internal parsed representation.
%   These modes require a complete parsed record. Unknown wire layouts
%   raise rdata:UnsupportedSerializationType in every mode. Runtime
%   references remain inert IDs. Opaque diagnostics include ReasonCode.
%
%   T = rdata2table(...,AttachMetadata=TF) also controls table metadata.
%   TF is true by default. When TF is false, rdata2table omits metadata
%   from all converted tables, including nested tables.
%
%   T = rdata2table(...,MetadataDetail=DETAIL) also selects metadata depth.
%   DETAIL must be "summary" (default) or "full". Full detail attaches the
%   source tree as UserData.RDataMetadata.ObjectMetadata when metadata is
%   enabled. With AttachMetadata=false, no detached tree is returned.
%
%   T = rdata2table(...,TsTimeBasis=BASIS) also interprets ts/mts indexes.
%   BASIS is "numeric" (default) or explicit "calendar" period starts.
%   Indexed adapters retain their source index; conflicting RowTimes
%   selectors fail. Timetable output requires a temporal index.
%
%   T = rdata2table(...,UnmappedClassAction=ACTION) also controls benign
%   unmapped classes. ACTION is "warn" (default), "error", or "storage".
%   Storage keeps data without warnings but does not bypass unsafe types.
%
%   An .rds file must contain a tabular object. An R workspace file must
%   contain exactly one object, and that object must be tabular.
%
%   Per-variable metadata is stored in
%   T.Properties.CustomProperties.RDataVariableMetadata. This table
%   contains VariableName, RType, RClass, MissingMask, Encoding, Names,
%   Dimensions, Levels, IsOrdered, and MATLABType. RClass and RowNames are
%   stored in T.Properties.UserData.RDataMetadata. For timetables, the
%   row-time variable's metadata is in the RDataRowTimeMetadata custom
%   property, separate from metadata for the remaining variables.
%
%   Duplicate names are rejected with rdata:DuplicateNames. Empty,
%   missing, and reserved table names are rejected with
%   rdata:InvalidTableVariableName. Other names are retained unchanged.
%
%   With TextType="cellstr", R missing and empty strings both become ''.
%   Use a variable's MissingMask in RDataVariableMetadata to distinguish
%   them. Missing masks also preserve lossy logical, integer, real, and
%   complex missing-value conversions where applicable.
%
%   Example: Import a table and inspect a text variable's missing mask
%       T = rdata2table("data.rds");
%       variableMetadata = ...
%           T.Properties.CustomProperties.RDataVariableMetadata;
%       textMissing = variableMetadata.MissingMask{1}
%
%   See also readrds, readrdata, rdatainfo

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
    options.OutputType (1,1) string {mustBeMember(options.OutputType, ["table", "timetable"])} = "table"
    options.RowTimes (1,1) string = ""
end

output = options.OutputType;
options.Limits = rdata.internal.defaultLimits();

parsed = rdata.internal.parseRFile(filename, options);
options.State = parsed.State;
options.FileInfo = parsed.FileInfo;
if parsed.FileInfo.FileType == "RDS"
    sourceObject = parsed.Object;
else
    if numel(parsed.Objects) ~= 1
        error("rdata:UnsupportedRType", ...
            "R workspace file must contain exactly one object.")
    end
    sourceObject = parsed.Objects(1).Object;
end
classification = rdata.internal.classifyRObject(sourceObject,options);
T = rdata.internal.convertRObject(sourceObject, options,classification);
indexed = ismember(classification.Adapter, ["ts", "indexed-series"]);
if indexed
    expectedIndex = "Index";
    if istimetable(T)
        expectedIndex = "Time";
    end
    if strlength(options.RowTimes) > 0 && options.RowTimes ~= expectedIndex
        error("rdata:ConflictingRowTimes", "An indexed R object cannot replace its source index with another variable.")
    end
    if output == "timetable" && ~istimetable(T)
        error("rdata:NoncalendarTimeIndex", "The source numeric index has no supported temporal interpretation.")
    end
    if output == "table" && istimetable(T)
        if options.AttachMetadata
            variables = T.Properties.CustomProperties.RDataVariableMetadata;
            rowTimes = T.Properties.CustomProperties.RDataRowTimeMetadata;
        end
        rdata.internal.reserveManagedAllocation(options,128*height(T) + 256*width(T),"table-output")
        T = timetable2table(T);
        if options.AttachMetadata
            T.Properties.CustomProperties.RDataVariableMetadata = [rowTimes; variables];
        end
    end
    rdata.internal.emitClassWarnings(options)
    return
end

if ~istable(T)
    error("rdata:UnsupportedRType", "Imported R object is not tabular.")
end

if output == "timetable"
    if classification.Adapter == "tsibble"
        descriptor = classification.Descriptor;
        if strlength(options.RowTimes) > 0 && options.RowTimes ~= descriptor.IndexVariable
            error("rdata:ConflictingRowTimes", "Tsibble timetable output must retain its declared index column.")
        end
        options.RowTimes = descriptor.IndexVariable;
        if ~(isdatetime(T.(options.RowTimes)) || isduration(T.(options.RowTimes)))
            error("rdata:NoncalendarTimeIndex", "The tsibble source index does not supply datetime or duration row times.")
        end
    end
    if strlength(options.RowTimes) == 0
        options.RowTimes = "Time";
    end
    if options.AttachMetadata
        variableMetadata = T.Properties.CustomProperties.RDataVariableMetadata;
    end
    rdata.internal.reserveManagedAllocation(options,128*height(T) + 256*width(T),"timetable-output")
    T = table2timetable(T, RowTimes=options.RowTimes);
    if options.AttachMetadata
        isRowTime = variableMetadata.VariableName == options.RowTimes;
        T.Properties.CustomProperties.RDataVariableMetadata = ...
            variableMetadata(~isRowTime, :);
        T = addprop(T, "RDataRowTimeMetadata", "table");
        T.Properties.CustomProperties.RDataRowTimeMetadata = ...
            variableMetadata(isRowTime, :);
    end
end
rdata.internal.emitClassWarnings(options)

end
