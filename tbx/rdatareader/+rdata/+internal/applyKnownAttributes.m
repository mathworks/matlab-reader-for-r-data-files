function robj = applyKnownAttributes(robj, limits)
%APPLYKNOWNATTRIBUTES Copy common R attributes into top-level IR fields.

% Copyright 2026 The MathWorks, Inc.

if nargin < 2
    limits = rdata.internal.defaultLimits();
end
for k = 1:numel(robj.Attributes)
    entry = robj.Attributes(k);
    switch entry.Name
        case "names"
            if entry.Value.Type == "STRSXP"
                robj.Names = entry.Value.Value(:);
            end
        case "class"
            if entry.Value.Type == "STRSXP"
                robj.RClass = entry.Value.Value(:);
            end
        case "dim"
            if entry.Value.Type == "INTSXP"
                robj.Dimensions = double(entry.Value.Value(:).');
            end
        otherwise
            % Other attributes remain available through robj.Attributes.
    end
end

denseTypes = ["LGLSXP", "INTSXP", "REALSXP", "CPLXSXP", "STRSXP", "RAWSXP", "VECSXP"];
if ismember(robj.Type, denseTypes)
    dimEntries = find(string({robj.Attributes.Name}) == "dim");
    if numel(dimEntries) > 1 || (~isempty(dimEntries) && robj.Attributes(dimEntries).Value.Type ~= "INTSXP")
        error("rdata:InvalidDimensions", "R dimension attribute must be one integer vector.")
    end
    if ~isempty(dimEntries)
        rdata.internal.validateDimensions(robj.Dimensions, numel(robj.Value), limits);
    end
    validateDimnames(robj)
end
end

function validateDimnames(robj)
indices = find(string({robj.Attributes.Name}) == "dimnames");
if numel(indices) > 1
    error("rdata:InvalidDimensions", "R array has duplicate dimension-label attributes.")
end
if isempty(indices)
    return
end
labels = robj.Attributes(indices).Value;
if labels.Type == "NILSXP"
    return
end
if labels.Type ~= "VECSXP" || numel(labels.Value) ~= numel(robj.Dimensions)
    error("rdata:InvalidDimensions", "R dimension-label list does not match the source rank.")
end
for k = 1:numel(labels.Value)
    axis = labels.Value{k};
    if axis.Type ~= "NILSXP" && (axis.Type ~= "STRSXP" || numel(axis.Value) ~= robj.Dimensions(k))
        error("rdata:InvalidDimensions", "R dimension labels do not match the axis length.")
    end
end
end

