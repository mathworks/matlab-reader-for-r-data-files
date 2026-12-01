function bytes = readFileBytes(filename, maxBytes, options)
%READFILEBYTES Read a file into a uint8 row vector with size checks.

% Copyright 2026 The MathWorks, Inc.

arguments
    filename (1,1) string {mustBeFile}
    maxBytes (1,1) double = rdata.internal.defaultLimits().MaxCompressedBytes;
    options.State = []
    options.Limits (1,1) struct = rdata.internal.defaultLimits()
    options.SizeError (1,1) string = "rdata:FileTooLarge"
end
if ~isreal(maxBytes) || ~isfinite(maxBytes) || maxBytes < 0 || fix(maxBytes) ~= maxBytes || maxBytes > flintmax
    error("rdata:InvalidLimit", "File byte limit must be an exact finite nonnegative integer.")
end

fileId = fopen(filename, "rb");
if fileId < 0
    error("rdata:FileOpenError", "Unable to open file for reading: %s.", filename)
end
cleanup = onCleanup(@() fclose(fileId));
if fseek(fileId, 0, "eof") ~= 0
    error("rdata:FileOpenError", "Unable to determine file size: %s.", filename)
end
fileBytes = ftell(fileId);
if fileBytes < 0 || fileBytes > maxBytes
    error(options.SizeError, "File bytes exceed the configured limit: %s.", filename)
end
if fseek(fileId, 0, "bof") ~= 0
    error("rdata:FileOpenError", "Unable to seek file: %s.", filename)
end
if ~isempty(options.State)
    options.State.reserveAllocation(fileBytes, options.Limits)
end
[bytes, actualCount] = fread(fileId, fileBytes, "uint8=>uint8");
bytes = reshape(bytes, 1, []);
[~, errorNumber] = ferror(fileId);
if errorNumber ~= 0
    error("rdata:FileOpenError", "Unable to read file: %s.", filename)
end
if actualCount ~= fileBytes || ~isempty(fread(fileId, 1, "uint8=>uint8"))
    error("rdata:FileOpenError", "Unable to read all bytes from file: %s.", filename)
end
end
