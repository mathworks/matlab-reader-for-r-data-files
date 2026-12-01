function [names, mapping] = seriesVariableNames(labels, numColumns, indexName)
%seriesVariableNames - Preserve usable series labels and map generated names
%   [NAMES,MAPPING] = seriesVariableNames(LABELS,N,INDEXNAME) reserves the
%   index name and keeps all original labels in an ordered mapping table.

% Copyright 2026 The MathWorks, Inc.

if isempty(labels)
    labels = strings(numColumns, 1);
else
    labels = labels(:);
end
if numel(labels) ~= numColumns
    error("rdata:InvalidTimeSeries", "Series column labels do not match its stored columns.")
end
reserved = [indexName; ":"; "Properties"; "Row"; "Variables"];
usable = ~ismissing(labels) & strlength(labels) > 0 & ~ismember(labels, reserved);
names = strings(numColumns, 1);
generated = false(numColumns, 1);
claimed = strings(numel(reserved) + numColumns, 1);
claimed(1:numel(reserved)) = reserved;
for k = 1:numColumns
    if usable(k) && ~ismember(labels(k), claimed)
        names(k) = labels(k);
    else
        candidate = "Series" + k;
        suffix = 1;
        while ismember(candidate, claimed) || ismember(candidate, labels(usable))
            candidate = "Series" + k + "_" + suffix;
            suffix = suffix + 1;
        end
        names(k) = candidate;
        generated(k) = true;
    end
    claimed(numel(reserved) + k) = names(k);
end
mapping = table((1:numColumns).', labels, names, generated, ...
    VariableNames=["SourceIndex", "OriginalName", "VariableName", "Generated"]);
end
