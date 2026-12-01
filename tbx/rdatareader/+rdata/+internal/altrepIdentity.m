function [identity, adapter] = altrepIdentity(classInfo, stateType, version)
%altrepIdentity - Validate a serialized ALTREP identity and registry key
%   [IDENTITY,ADAPTER] = altrepIdentity(INFO,STATETYPE,VERSION) matches
%   class, package, base SEXPTYPE, and the verified three-field layout.

% Copyright 2026 The MathWorks, Inc.

items = cell(3, 1);
node = classInfo;
for k = 1:3
    if node.Type ~= "LISTSXP" || node.Value.Tag.Type ~= "NILSXP" || ~isempty(node.Attributes)
        error("rdata:InvalidAltrepInfo", "ALTREP class info must be an untagged three-item pairlist.")
    end
    items{k} = node.Value.Car;
    node = node.Value.Cdr;
end
if node.Type ~= "NILSXP" || version ~= 3
    error("rdata:InvalidAltrepInfo", "ALTREP class-info boundary or serialization version is invalid.")
end
for k = 1:2
    if ~ismember(items{k}.Type, ["SYMSXP", "CHARSXP", "STRSXP"]) || ~isscalar(items{k}.Value) || ...
            ismissing(items{k}.Value) || strlength(string(items{k}.Value)) == 0
        error("rdata:InvalidAltrepInfo", "ALTREP class and package identities must be nonempty scalar names.")
    end
end
storage = items{3};
types = [10 13 14 15 16 19 24];
typeNames = ["LGLSXP", "INTSXP", "REALSXP", "CPLXSXP", "STRSXP", "VECSXP", "RAWSXP"];
if storage.Type ~= "INTSXP" || ~isscalar(storage.Value) || any(storage.Missing) || ~ismember(storage.Value, types)
    error("rdata:InvalidAltrepInfo", "ALTREP base storage must be one supported SEXPTYPE code.")
end
code = double(storage.Value);
identity = struct(ClassName=string(items{1}.Value), Package=string(items{2}.Value), ...
    BaseType=typeNames(types == code), BaseTypeCode=code, LayoutVersion=1, SerializationVersion=version, ...
    SourceWireType="ALTREP_SXP", StateType=string(stateType), StateSummary=[]);
adapter = "unsupported";
names = ["compact_intseq", "compact_realseq", "wrap_integer", "wrap_real"];
codes = [13 14 13 14];
index = find(names == identity.ClassName);
if identity.Package == "base" && ~isempty(index)
    if code ~= codes(index)
        error("rdata:InvalidAltrepInfo", "The known ALTREP class and base storage code disagree.")
    end
    adapter = names(index);
end
end
