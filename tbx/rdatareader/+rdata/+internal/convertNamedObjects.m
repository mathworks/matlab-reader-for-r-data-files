function [value, metadata] = convertNamedObjects(objects, names, options)
%CONVERTNAMEDOBJECTS Convert named R objects to a dictionary.

% Copyright 2026 The MathWorks, Inc.

arguments
    objects (:,1) cell
    names   (:,1) string
    options (1,1) struct
end

if numel(objects) ~= numel(names)
    error("rdata:InvalidObjectNames", ...
        "The number of object names must equal the number of objects.")
end

if numel(unique(names)) ~= numel(names)
    error("rdata:DuplicateNames", ...
        "Duplicate R names cannot be represented without losing values. " + ...
        "Give each object a unique name in R before saving.")
end

values = cell(numel(objects), 1);
metadata = cell(0, 1);
if nargout > 1
    metadata = cell(numel(objects), 1);
end
for k = 1:numel(objects)
    childOptions = options;
    childOptions.ObjectName = names(k);
    if isfield(options, "ObjectPath")
        childOptions.ObjectPath = options.ObjectPath + ".Children(" + k + ")";
    else
        childOptions.ObjectPath = "$.Objects(" + k + ")";
    end
    if isfield(options, "MetadataDepth")
        childOptions.MetadataDepth = options.MetadataDepth + 1;
    else
        childOptions.MetadataDepth = 0;
    end
    if nargout > 1
        [values{k}, metadata{k}] = rdata.internal.convertRObject(objects{k}, childOptions);
    else
        values{k} = rdata.internal.convertRObject(objects{k}, childOptions);
    end
end

value = dictionary(names, values);
end
