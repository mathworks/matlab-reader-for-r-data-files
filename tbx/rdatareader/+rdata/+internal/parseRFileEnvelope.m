function envelope = parseRFileEnvelope(filename, limits, state, sharedBuffer)
%parseRFileEnvelope - Read headers using an optional shared byte buffer
%   ENVELOPE = parseRFileEnvelope(FILE,LIMITS,STATE,SHARED) keeps a single
%   expanded buffer when SHARED is true; direct callers retain legacy slices.

% Copyright 2026 The MathWorks, Inc.

if nargin < 3
    state = rdata.internal.ParseState;
end
if nargin < 4
    sharedBuffer = false;
end
limits = rdata.internal.validateLimits(limits);
originalBytes = rdata.internal.readFileBytes(filename, limits.MaxCompressedBytes, State=state, Limits=limits);
compression = rdata.internal.detectCompression(originalBytes);
bytes = rdata.internal.decompressBytes(originalBytes, compression, limits, state);
[fileType, saveHeader, streamStart] = splitSaveHeader(bytes, filename);
[header, payloadStart] = readSerializationHeader(bytes, streamStart, filename, limits, state);
fileInfo = struct(Filename=filename, FileType=fileType, Compression=compression, SaveHeader=saveHeader, ...
    SerializationFormat=header.Format, SerializationVersion=header.Version, WriterVersion=header.WriterVersion, ...
    MinReaderVersion=header.MinReaderVersion, NativeEncoding=header.NativeEncoding, PayloadOffset=payloadStart - 1);
streamBytes = uint8.empty(1, 0);
payloadBytes = uint8.empty(1, 0);
if ~sharedBuffer
    state.reserveAllocation(3*numel(bytes), limits)
    streamBytes = bytes(streamStart:end);
    payloadBytes = bytes(payloadStart:end);
end
envelope = struct(FileInfo=fileInfo, StreamBytes=streamBytes, PayloadBytes=payloadBytes, ...
    BufferBytes=bytes, PayloadStart=payloadStart);
end

function [fileType, saveHeader, streamStart] = splitSaveHeader(bytes, filename)
if isempty(bytes)
    error("rdata:InvalidHeader", "File is empty: %s.", filename)
end
firstLine = "";
if numel(bytes) >= 5
    firstLine = string(native2unicode(bytes(1:5), "US-ASCII"));
end
if any(firstLine == ["RDX2" + newline, "RDX3" + newline, "RDB2" + newline, ...
        "RDB3" + newline, "RDA2" + newline, "RDA3" + newline])
    fileType = "RData";
    saveHeader = erase(firstLine, newline);
    streamStart = 6;
    if startsWith(saveHeader, "RDA")
        error("rdata:UnsupportedSerializationFormat", ...
            "ASCII R workspace save files are detected but not supported: %s.", filename)
    end
else
    fileType = "RDS";
    saveHeader = "";
    streamStart = 1;
end
end

function [header, payloadStart] = readSerializationHeader(bytes, streamStart, filename, limits, state)
lineEnd = find(bytes(streamStart:min(streamStart + 15, numel(bytes))) == uint8(10), 1);
if isempty(lineEnd)
    error("rdata:InvalidHeader", "File has a truncated R serialization header: %s.", filename)
end
lineEnd = streamStart + lineEnd - 1;
formatBytes = bytes(streamStart:lineEnd - 1);
formatText = string(native2unicode(formatBytes(formatBytes ~= uint8(13)), "US-ASCII"));
if formatText == "X"
    format = "XDR";
elseif formatText == "A"
    error("rdata:UnsupportedSerializationFormat", ...
        "ASCII R serialization streams are detected but not supported: %s.", filename)
elseif formatText == "B"
    format = "native";
else
    error("rdata:InvalidHeader", "File does not contain a supported R serialization header: %s.", filename)
end
reader = rdata.internal.SerializationReader(bytes, format);
reader.Position = lineEnd + 1;
version = double(reader.readInt32());
writerVersion = decodeRVersion(reader.readUInt32());
minReaderVersion = decodeRVersion(reader.readUInt32());
if version ~= 2 && version ~= 3
    error("rdata:UnsupportedSerializationVersion", ...
        "Unsupported R serialization version %g in %s.", version, filename)
end
nativeEncoding = "";
if version >= 3
    encodingLength = double(reader.readInt32());
    if encodingLength < 0
        error("rdata:InvalidLength", "Invalid native encoding length in %s.", filename)
    end
    if encodingLength > limits.MaxStringBytes
        error("rdata:StringTooLarge", "Native encoding name exceeds the configured string limit.")
    end
    reader.requireElements(encodingLength, 1);
    state.reserveAllocation(8*encodingLength + 256, limits, "native-encoding-header")
    encodingBytes = reader.readBytes(encodingLength);
    nativeEncoding = string(native2unicode(encodingBytes, "UTF-8"));
end
header = struct(Format=format, Version=version, WriterVersion=writerVersion, ...
    MinReaderVersion=minReaderVersion, NativeEncoding=nativeEncoding);
payloadStart = reader.Position;
end

function versionText = decodeRVersion(packedVersion)
major = floor(double(packedVersion)/65536);
minor = floor(mod(double(packedVersion), 65536)/256);
patch = mod(double(packedVersion), 256);
versionText = string(sprintf("%d.%d.%d", major, minor, patch));
end
