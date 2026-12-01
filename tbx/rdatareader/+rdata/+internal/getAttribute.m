function [value, present] = getAttribute(robj, name, options)
%getAttribute - Retrieve one unambiguous source attribute
%   [VALUE,PRESENT] = getAttribute(ROBJ,NAME) distinguishes an absent
%   attribute from a present NULL record. Original attributes are retained.
%
%   [...] = getAttribute(...,Type=TYPE,NumElements=N) also checks the
%   attribute's storage type and cardinality when specified.

% Copyright 2026 The MathWorks, Inc.

arguments
    robj (1,1) struct
    name (1,1) string
    options.Type (1,1) string = ""
    options.NumElements (1,1) {mustBeNumeric, mustBeReal, mustBeFinite, mustBeInteger} = -1
end
if options.NumElements < -1
    error("rdata:InvalidAttribute", "Attribute cardinality must be nonnegative or unspecified.")
end
indices = find(string({robj.Attributes.Name}) == name);
if numel(indices) > 1
    error("rdata:InvalidAttribute", "R attribute '%s' is ambiguous.", name)
end
present = ~isempty(indices);
value = [];
if ~present
    return
end
value = robj.Attributes(indices).Value;
if strlength(options.Type) > 0 && value.Type ~= options.Type
    error("rdata:InvalidAttribute", "R attribute '%s' has an unexpected storage type.", name)
end
if options.NumElements >= 0 && numel(value.Value) ~= options.NumElements
    error("rdata:InvalidAttribute", "R attribute '%s' has an unexpected element count.", name)
end
end
