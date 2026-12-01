function bytes = decompressBytes(bytes, compression, limits, state)
%decompressBytes - Decode supported wrappers with bounded output
%   BYTES = decompressBytes(BYTES,COMPRESSION,LIMITS) decodes gzip members
%   using MATLAB operations and checks expansion before every output write.

% Copyright 2026 The MathWorks, Inc.

arguments
    bytes (1,:) uint8
    compression (1,1) string
    limits (1,1) struct
    state = []
end
limits = rdata.internal.validateLimits(limits);
if isempty(state)
    state = rdata.internal.ParseState;
    state.reserveAllocation(numel(bytes), limits)
end
if numel(bytes) > limits.MaxCompressedBytes
    error("rdata:FileTooLarge", "Input bytes exceed the configured file limit.")
end
switch compression
    case "none"
        if numel(bytes) > limits.MaxDecompressedBytes
            error("rdata:DecompressedDataTooLarge", "Uncompressed data exceeds the configured expanded-byte limit.")
        end
    case "gzip"
        decoder = rdata.internal.GzipDecoder(bytes, limits, state);
        bytes = decoder.decode();
    case {"bzip2", "xz", "zstd"}
        error("rdata:UnsupportedCompression", ...
            "Compression type '%s' is detected but is not decoded by this reader.", compression)
    otherwise
        error("rdata:UnknownCompression", "Unknown compression type '%s'.", compression)
end
end