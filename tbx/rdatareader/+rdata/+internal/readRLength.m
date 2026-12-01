function lengthValue = readRLength(reader, limits)
%READRLENGTH Read an R serialized vector length.

% Copyright 2026 The MathWorks, Inc.

first = reader.readInt32();
if first == -1
    % R uses -1 as the sentinel for a serialized long-vector length, then
    % stores the high and low uint32 words of the element count.
    upper = uint64(reader.readUInt32());
    lower = uint64(reader.readUInt32());
    count = bitor(bitshift(upper, 32), lower);
elseif first < 0
    error("rdata:InvalidLength", "R serialization stream contains a negative length.")
else
    count = uint64(first);
end

if count > uint64(limits.MaxVectorElements) || count > uint64(flintmax)
    error("rdata:VectorTooLarge", ...
        "R vector length exceeds the configured exact allocation limit.")
end
lengthValue = double(count);
end
