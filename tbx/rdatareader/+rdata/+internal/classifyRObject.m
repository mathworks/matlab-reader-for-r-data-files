function classification = classifyRObject(robj, options)
%classifyRObject - Classify and budget validated R representations
%   CLASSIFICATION = classifyRObject(ROBJ) selects an adapter, validates
%   its top-level schema, and distinguishes native, storage-only, invalid,
%   and unsupported conversion. Nested conversion is not implied.
%   Temporal schema checks may materialize budgeted validation arrays.

% Copyright 2026 The MathWorks, Inc.

if nargin < 2
    options = struct();
end
options = rdata.internal.validationOptions(options);
classification = struct(Adapter="storage", ConversionStatus="native", Supported=true, ...
    Diagnostic="", ErrorIdentifier="", Message="", NativeValue=[], MissingMask=[], UnmappedClasses=strings(0,1), ...
    SparseSpec=struct([]), Descriptor=struct([]), DescriptorField="", IndexClassification=struct([]), IndexColumn=0, ...
    SourceRows=NaN);
classes = robj.RClass;
if robj.Type == "ALTREP_SXP" || (isfield(robj,"ParsingStatus") && robj.ParsingStatus == "diagnostic")
    id = "rdata:UnsupportedRType";
    if robj.Type == "ALTREP_SXP"
        id = "rdata:UnsupportedAltrep";
    elseif any(ismember(classes,["chron","timeDate","dsCMatrix","dtCMatrix", ...
            "ngCMatrix","lgCMatrix","dgTMatrix","dgRMatrix"]))
        id = "rdata:UnsupportedRClass";
    end
    % Verified dgCMatrix candidates are marked data by the parser.
    classification = unsupported(classification,id,"The completely parsed record has no verified data materialization.");
    return
end
if conflictingSemantics(classes) || nnz(ismember(classes,["yearmon","yearqtr"])) > 1
    classification = invalid(classification, "rdata:InvalidClassPayload", ...
        "The ordered R class vector combines incompatible data semantics.");
    return
end
atomicNumeric = ismember(robj.Type, ["INTSXP", "REALSXP"]) && isnumeric(robj.Value) && isreal(robj.Value);
if any(ismember(classes, ["xts", "zoo", "zooreg"]))
    try
        spec = rdata.internal.validateIndexedSeries(robj, options);
        classification.Adapter = "indexed-series";
        if ~isempty(spec.Index.Diagnostics)
            classification.Diagnostic = spec.Index.Diagnostics(1).Code;
            classification.Message = spec.Index.Diagnostics(1).Message;
        end
    catch failure
        if ismember(string(failure.identifier), ["rdata:UnsupportedTimeIndex", "rdata:UnsupportedRClass"])
            classification = unsupported(classification, string(failure.identifier), failure.message);
        elseif ismember(string(failure.identifier), ["rdata:InvalidTimeSeries", "rdata:InvalidTimeIndex", ...
                "rdata:InvalidTimeZone", "rdata:InvalidAttribute"])
            classification = invalid(classification, string(failure.identifier), failure.message);
        else
            rethrow(failure)
        end
    end
elseif any(ismember(classes, ["ts", "mts"]))
    try
        rdata.internal.validateTs(robj);
        classification.Adapter = "ts";
    catch failure
        if ~ismember(string(failure.identifier), ["rdata:InvalidTimeSeries", "rdata:InvalidAttribute"])
            rethrow(failure)
        end
        classification = invalid(classification, "rdata:InvalidTimeSeries", failure.message);
    end
elseif any(classes == "integer64")
    if any(ismember(classes, ["Date", "POSIXct", "difftime", "factor", "data.frame"]))
        classification = invalid(classification, "rdata:InvalidClassPayload", "Integer64 has conflicting semantic classes.");
    elseif robj.Type == "ALTREP_SXP"
        classification = unsupported(classification, "rdata:UnsupportedAltrep", "Integer64 ALTREP is not materialized.");
    elseif robj.Type ~= "REALSXP" || ~isa(robj.Value, "int64")
        classification = invalid(classification, "rdata:InvalidClassPayload", "Integer64 requires original REALSXP integer bits.");
    else
        classification.Adapter = "integer64";
    end
elseif any(ismember(classes, ["yearmon", "yearqtr"]))
    if ~atomicNumeric
        classification = invalid(classification, "rdata:InvalidClassPayload", "Yearmon/yearqtr require numeric period storage.");
    else
        classification.Adapter = "period";
        periods = 12;
        if any(classes == "yearqtr")
            periods = 4;
        end
        try
            rdata.internal.validateCalendarPeriods(robj.Value, periods, options);
        catch failure
            if string(failure.identifier) ~= "rdata:InvalidTimeIndex"
                rethrow(failure)
            end
            classification = invalid(classification, "rdata:InvalidTimeIndex", failure.message);
        end
    end
elseif any(ismember(classes, ["yearmonth", "yearquarter", "yearweek"]))
    try
        baseObject = robj;
        baseObject.RClass = classes(ismember(classes,["yearmonth","yearquarter","yearweek","vctrs_vctr","AsIs"]));
        classification.NativeValue = rdata.internal.validateTsibblePeriod(baseObject,options);
        classification.Adapter = "tsibble-period";
    catch failure
        if ~ismember(string(failure.identifier), ["rdata:InvalidTimeIndex", "rdata:InvalidClassPayload", "rdata:InvalidAttribute"])
            rethrow(failure)
        end
        classification = invalid(classification, string(failure.identifier), failure.message);
    end
elseif any(ismember(classes, ["chron", "timeDate"]))
    classification = unsupported(classification, "rdata:UnsupportedRClass", ...
        "The indexed representation requires a validated class adapter.");
elseif any(classes == "dgCMatrix")
    if robj.Type ~= "OBJSXP"
        classification = invalid(classification, "rdata:InvalidClassPayload", "DgCMatrix requires S4 slot storage.");
    else
        try
            classification.SparseSpec = rdata.internal.validateSparseMatrix(robj,options.Limits,options.State);
            classification.Adapter = "sparse";
        catch failure
            if ~ismember(string(failure.identifier), ["rdata:InvalidSparseMatrix", "rdata:InvalidAttribute"])
                rethrow(failure)
            end
            classification = invalid(classification, "rdata:InvalidSparseMatrix", failure.message);
        end
    end
elseif any(ismember(classes, ["dsCMatrix", "dtCMatrix", "ngCMatrix", "lgCMatrix", "dgTMatrix", "dgRMatrix"]))
    classification = unsupported(classification, "rdata:UnsupportedRClass", ...
        "This sparse class requires a separate structural adapter; only dgCMatrix is supported.");
elseif any(classes == "POSIXlt")
    if robj.Type ~= "VECSXP"
        classification = invalid(classification, "rdata:InvalidClassPayload", "POSIXlt requires list storage.");
    else
        try
            [classification.NativeValue, classification.MissingMask] = rdata.internal.decodePosixlt(robj,options);
            classification.Adapter = "posixlt";
            sourceZone = rdata.internal.getAttribute(robj, "tzone");
            if isempty(sourceZone) || isempty(sourceZone.Value) || strlength(sourceZone.Value(1)) == 0
                classification.Diagnostic = "rdata:AssumedTimeZone";
                classification.Message = "Reliable source offsets establish instants; the missing display zone uses UTC.";
            end
        catch failure
            if string(failure.identifier) == "rdata:UnsupportedDateTime"
                classification = unsupported(classification, "rdata:UnsupportedDateTime", failure.message);
            elseif ismember(string(failure.identifier), ["rdata:InvalidPosixlt", "rdata:InvalidTimeZone", ...
                    "rdata:UnspecifiedTimeZone", "rdata:InconsistentTimeZone", "rdata:NonexistentTime", ...
                    "rdata:AmbiguousTime", "rdata:InvalidAttribute"])
                classification = invalid(classification, string(failure.identifier), failure.message);
            else
                rethrow(failure)
            end
        end
    end
elseif any(classes == "Date")
    if ~atomicNumeric
        classification = invalid(classification, "rdata:InvalidClassPayload", "Date requires numeric day storage.");
    else
        classification.Adapter = "date";
    end
elseif any(classes == "POSIXct")
    if ~atomicNumeric
        classification = invalid(classification, "rdata:InvalidClassPayload", "POSIXct requires numeric epoch storage.");
    else
        classification.Adapter = "posixct";
        zone = rdata.internal.getAttribute(robj, "tzone");
        if ~isempty(zone) && zone.Type ~= "STRSXP"
            classification = invalid(classification, "rdata:InvalidClassPayload", "POSIXct time zone must be text.");
        else
            try
                [~, assumed] = rdata.internal.posixctTimeZone(robj);
                if assumed
                    classification.Diagnostic = "rdata:AssumedTimeZone";
                    classification.Message = "The missing source display zone uses UTC for absolute epoch seconds.";
                end
            catch failure
                if string(failure.identifier) ~= "rdata:InvalidTimeZone"
                    rethrow(failure)
                end
                classification = invalid(classification, "rdata:InvalidTimeZone", failure.message);
            end
        end
    end
elseif any(classes == "difftime")
    units = rdata.internal.getAttribute(robj, "units");
    if ~atomicNumeric || isempty(units) || units.Type ~= "STRSXP" || ~isscalar(units.Value)
        classification = invalid(classification, "rdata:InvalidClassPayload", "Difftime requires numeric data and one units string.");
    elseif ~ismember(units.Value, ["secs", "mins", "hours", "days", "weeks"])
        classification = unsupported(classification, "rdata:UnsupportedRClass", "Difftime units are not supported.");
    else
        classification.Adapter = "difftime";
    end
elseif any(classes == "factor")
    levels = rdata.internal.getAttribute(robj, "levels");
    if robj.Type ~= "INTSXP" || isempty(levels) || levels.Type ~= "STRSXP"
        classification = invalid(classification, "rdata:InvalidClassPayload", "Factor requires integer codes and text levels.");
    elseif any(ismissing(levels.Value)) || numel(unique(levels.Value)) ~= numel(levels.Value) || ...
            any(~robj.Missing & (robj.Value < 1 | robj.Value > numel(levels.Value)))
        classification = invalid(classification, "rdata:InvalidFactor", "Factor codes and levels are inconsistent.");
    else
        classification.Adapter = "factor";
    end
elseif any(ismember(classes, ["data.table", "tbl_ts", "tsibble", "data.frame", "tbl_df", "tbl"]))
    classification.Adapter = "dataframe";
    if robj.Type ~= "VECSXP" || ~any(classes == "data.frame")
        classification = invalid(classification, "rdata:InvalidClassPayload", "Data frame classes require vector-list columns.");
    elseif ~isempty(robj.Names) && numel(robj.Names) ~= numel(robj.Value)
        classification = invalid(classification, "rdata:InvalidObjectNames", "Data frame names do not match its columns.");
    elseif numel(unique(robj.Names)) ~= numel(robj.Names)
        classification = invalid(classification, "rdata:DuplicateNames", "Data frame column names are duplicated.");
    elseif any(ismissing(robj.Names) | strlength(robj.Names) == 0 | ...
            ismember(robj.Names, [":", "Properties", "Row", "Variables"]))
        classification = invalid(classification, "rdata:InvalidTableVariableName", "Data frame column name is invalid.");
    else
        try
            classification.SourceRows = rdata.internal.validateDataFrameShape(robj,options);
        catch failure
            if ~ismember(string(failure.identifier),["rdata:InvalidTableColumn","rdata:InvalidRowNames"])
                rethrow(failure)
            end
            classification = invalid(classification,string(failure.identifier),failure.message);
        end
    end
    if classification.Supported && any(ismember(classes, ["data.table", "tbl_ts", "tsibble"]))
        try
            detail = "summary";
            if isfield(options,"MetadataDetail"), detail = options.MetadataDetail; end
            [descriptor, field, indexClassification] = rdata.internal.describePackageTable(robj,detail,options);
            classification.Adapter = lower(field);
            classification.Descriptor = descriptor;
            classification.DescriptorField = field;
            classification.IndexClassification = indexClassification;
            if field == "Tsibble"
                classification.IndexColumn = find(robj.Names == descriptor.IndexVariable,1);
            end
            if ~isempty(descriptor.Diagnostics)
                classification.Diagnostic = descriptor.Diagnostics(1).Code;
                classification.Message = descriptor.Diagnostics(1).Message;
            end
        catch failure
            if string(failure.identifier) == "rdata:UnsupportedTimeIndex"
                classification = unsupported(classification, "rdata:UnsupportedTimeIndex", failure.message);
            elseif ismember(string(failure.identifier), ["rdata:InvalidDataTable", "rdata:InvalidTsibble", ...
                    "rdata:InvalidTimeIndex", "rdata:InvalidClassPayload", "rdata:InvalidTimeZone", "rdata:InvalidAttribute"])
                classification = invalid(classification, string(failure.identifier), failure.message);
            else
                rethrow(failure)
            end
        end
    end
else
    nativeTypes = ["NILSXP", "LGLSXP", "INTSXP", "REALSXP", "CPLXSXP", "RAWSXP", "STRSXP", "CHARSXP", "VECSXP"];
    if ~ismember(robj.Type, nativeTypes)
        classification = unsupported(classification, "rdata:UnsupportedRType", "The stored type has no native data conversion.");
    elseif ~isempty(classes) && ~all(classes == "AsIs")
        classification.ConversionStatus = "storage-only";
        classification.Diagnostic = "rdata:StorageOnlyConversion";
        classification.Message = "Stored data is converted without unmapped R class behavior.";
        classification.UnmappedClasses = classes(classes ~= "AsIs");
    end
end
if classification.Supported && classification.ConversionStatus == "native" && classification.Adapter ~= "storage"
    [validChain, extraClasses] = matchClassChain(classes, classification.Adapter);
    if ~validChain
        classification = invalid(classification, "rdata:InvalidClassPayload", ...
            "The ordered R class vector does not match a verified inheritance chain.");
    elseif ~isempty(extraClasses)
        classification.ConversionStatus = "storage-only";
        classification.Diagnostic = "rdata:StorageOnlyConversion";
        classification.Message = "The verified base representation is converted without subclass behavior.";
        classification.UnmappedClasses = extraClasses;
    end
end
end

function conflict = conflictingSemantics(classes)
groups = { ["ts","mts"], ["xts","zoo","zooreg"], "integer64", ["yearmon","yearqtr"], ...
    "Date", "POSIXct", "POSIXlt", "difftime", "factor", ...
    ["data.frame","data.table","tbl_ts","tsibble"], ...
    ["dgCMatrix","dsCMatrix","dtCMatrix","ngCMatrix","lgCMatrix","dgTMatrix","dgRMatrix"], ...
    ["yearmonth","yearquarter","yearweek"], ["chron","timeDate"] };
count = 0;
for k = 1:numel(groups)
    count = count + any(ismember(classes, groups{k}));
end
conflict = count > 1;
end

function [valid, extras] = matchClassChain(classes, adapter)
knownClasses = ["ts","mts","matrix","array","xts","zoo","zooreg","integer64", ...
    "yearmon","yearqtr","Date","POSIXct","POSIXlt","POSIXt","difftime","factor","ordered", ...
    "data.frame","data.table","tbl_ts","tsibble","tbl_df","tbl","dgCMatrix", ...
    "yearmonth","yearquarter","yearweek","vctrs_vctr"];
classes = classes(classes ~= "AsIs");
known = classes(ismember(classes, knownClasses));
extras = classes(~ismember(classes, knownClasses));
switch adapter
    case "ts"
        chains = {"ts", ["mts","ts"], ["mts","ts","matrix","array"]};
    case "indexed-series"
        chains = {"zoo", ["xts","zoo"], ["zooreg","zoo"]};
    case "integer64"
        chains = {"integer64"};
    case "period"
        chains = {"yearmon", "yearqtr"};
    case "tsibble-period"
        chains = {"yearmonth", "yearquarter", "yearweek", ["yearmonth","vctrs_vctr"], ...
            ["yearquarter","vctrs_vctr"], ["yearweek","vctrs_vctr"]};
    case "sparse"
        chains = {"dgCMatrix"};
    case "posixlt"
        chains = {"POSIXlt", ["POSIXlt","POSIXt"]};
    case "posixct"
        chains = {"POSIXct", ["POSIXct","POSIXt"]};
    case "date"
        chains = {"Date"};
    case "difftime"
        chains = {"difftime"};
    case "factor"
        chains = {"factor", ["ordered","factor"]};
    case "dataframe"
        chains = {"data.frame", ["tbl_df","tbl","data.frame"]};
    case "datatable"
        chains = {["data.table","data.frame"]};
    case "tsibble"
        chains = {["tbl_ts","tbl_df","tbl","data.frame"], ["tsibble","tbl_df","tbl","data.frame"]};
    otherwise
        chains = {};
end
valid = false;
for k = 1:numel(chains)
    valid = valid || isequal(known(:), chains{k}(:));
end
end

function classification = unsupported(classification, id, message)
classification.Adapter = "unsupported";
classification.ConversionStatus = "unsupported";
classification.Supported = false;
classification.Diagnostic = id;
classification.Message = message;
end

function classification = invalid(classification, id, message)
classification.ConversionStatus = "invalid";
classification.Supported = false;
classification.Diagnostic = id;
classification.ErrorIdentifier = id;
classification.Message = message;
end
