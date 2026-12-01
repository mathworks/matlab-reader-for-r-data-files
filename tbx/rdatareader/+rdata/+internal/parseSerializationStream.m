function parsed = parseSerializationStream(streamBytes, fileInfo, options, payloadStart)
%PARSESERIALIZATIONSTREAM Parse one lower-level R serialization stream.

% Copyright 2026 The MathWorks, Inc.

if nargin < 4
    payloadStart = 1;
end
if ~isfield(options, "State")
    options.State = rdata.internal.ParseState;
    options.State.reserveAllocation(numel(streamBytes), options.Limits)
end
reader = rdata.internal.SerializationReader(streamBytes, fileInfo.SerializationFormat);
reader.Position = payloadStart;
streamOffset = 0;
if isfield(fileInfo, "PayloadOffset")
    streamOffset = fileInfo.PayloadOffset - payloadStart + 1;
end
context = struct( ...
    Options=options, ...
    FileInfo=fileInfo, ...
    StreamOffset=streamOffset, ...
    Depth=0, ...
    State=options.State);
robj = rdata.internal.parseSexp(reader, context);
if reader.Position <= numel(streamBytes)
    error("rdata:InvalidHeader", ...
        "R serialization stream contains trailing bytes after the top-level object.")
end

parsed = struct( ...
    Object=robj, ...
    State=options.State, ...
    FileInfo=fileInfo);
end
