function [summary, classification] = summarizeRObject(robj, options)
%SUMMARIZEROBJECT Return a compact summary for one parsed R object.

% Copyright 2026 The MathWorks, Inc.

if nargin < 2
    options = struct();
end
options = rdata.internal.validationOptions(options);
classification = rdata.internal.classifyRObject(robj,options);
if robj.Type == "VECSXP" && any(robj.RClass == "data.frame")
    valueSize = [];
    if isfinite(classification.SourceRows)
        valueSize = [classification.SourceRows,numel(robj.Value)];
    end
else
    valueSize = inferSize(robj,options);
end
hasMissing = any(robj.Missing(:));
if classification.Adapter == "posixlt"
    valueSize = size(classification.NativeValue);
    hasMissing = any(classification.MissingMask);
end
summary = struct( ...
    RType=robj.Type, ...
    RClass=robj.RClass, ...
    Size=valueSize, ...
    Names=robj.Names, ...
    Dimensions=robj.Dimensions, ...
    HasMissing=hasMissing, ...
    Supported=classification.Supported, ...
    ConversionStatus=classification.ConversionStatus, ...
    Diagnostic=classification.Diagnostic);
end

function valueSize = inferSize(robj,options)
if ~isempty(robj.Dimensions)
    valueSize = robj.Dimensions;
elseif robj.Type == "VECSXP" && any(robj.RClass == "data.frame")
    valueSize = [rdata.internal.dataFrameHeight(robj,options.Limits,options.State), numel(robj.Value)];
elseif iscell(robj.Value)
    valueSize = [numel(robj.Value), 1];
else
    valueSize = size(robj.Value);
end
end
