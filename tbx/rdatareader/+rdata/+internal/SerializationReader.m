classdef SerializationReader < handle
    %SERIALIZATIONREADER Cursor over an R binary serialization byte stream.

% Copyright 2026 The MathWorks, Inc.

    properties (SetAccess = private)
        Bytes (1,:) uint8
        Format (1,1) string
        HostEndian (1,1) string
    end

    properties
        Position (1,1) double = 1
    end

    methods
        function reader = SerializationReader(bytes, format)
            arguments
                bytes (1,:) uint8
                format (1,1) string {mustBeMember(format, ["XDR", "native"])}
            end

            reader.Bytes = bytes;
            reader.Format = format;
            [~, ~, endian] = computer;
            reader.HostEndian = string(endian);
        end

        function tf = hasBytes(reader, n)
            arguments
                reader (1,1) rdata.internal.SerializationReader
                n
            end
            reader.validateCount(n)
            reader.validatePosition()
            tf = n <= numel(reader.Bytes) - reader.Position + 1;
        end

        function count = requireElements(reader, n, width)
            %requireElements - Check available bytes before vector allocation
            %   COUNT = requireElements(READER,N,WIDTH) validates N elements
            %   of WIDTH bytes and returns their exact byte count.
            reader.validateCount(n)
            reader.validateCount(width)
            reader.validatePosition()
            if width == 0 || n > floor((numel(reader.Bytes) - reader.Position + 1)/width)
                error("rdata:UnexpectedEndOfFile", ...
                    "R vector exceeds remaining bytes at position %d.", reader.Position)
            end
            count = double(n)*double(width);
        end

        function value = readUInt8(reader)
            bytes = reader.readBytes(1);
            value = bytes(1);
        end

        function bytes = readBytes(reader, n)
            arguments
                reader (1,1) rdata.internal.SerializationReader
                n
            end

            if ~reader.hasBytes(n)
                error("rdata:UnexpectedEndOfFile", ...
                    "Unexpected end of R serialization stream at byte position %d.", reader.Position)
            end

            firstIndex = reader.Position;
            lastIndex = reader.Position + double(n) - 1;
            bytes = reader.Bytes(firstIndex:lastIndex);
            reader.Position = lastIndex + 1;
        end

        function value = readInt32(reader)
            value = reader.readInt32Array(1);
        end

        function values = readInt32Array(reader, n)
            unsignedValues = reader.readUInt32Array(n);
            values = reshape(typecast(unsignedValues, "int32"), [], 1);
        end

        function value = readUInt32(reader)
            value = reader.readUInt32Array(1);
        end

        function words = readUInt64Array(reader, n)
            %readUInt64Array - Read endian-correct words without floating point
            %   WORDS = readUInt64Array(READER,N) reads N uint64 words.
            arguments
                reader (1,1) rdata.internal.SerializationReader
                n
            end
            bytes = reader.readBytes(reader.requireElements(n, 8));
            words = typecast(bytes, "uint64");
            if reader.Format == "XDR" && reader.HostEndian == "L"
                words = swapbytes(words);
            end
            words = words(:);
        end

        function values = readUInt32Array(reader, n)
            bytes = reader.readBytes(reader.requireElements(n, 4));
            values = typecast(bytes, "uint32");
            if reader.Format == "XDR" && reader.HostEndian == "L"
                values = swapbytes(values);
            end
            values = values(:);
        end

        function [value, rawBytes] = readDouble(reader)
            [value, rawByteColumns] = reader.readDoubleArray(1);
            rawBytes = rawByteColumns(:, 1).';
        end

        function [values, rawBytes] = readDoubleArray(reader, n)
            rawBytes = reshape(reader.readBytes(reader.requireElements(n, 8)), 8, []);
            machineBytes = reshape(rawBytes, 1, []);
            values = typecast(machineBytes, "double");
            if reader.Format == "XDR" && reader.HostEndian == "L"
                values = swapbytes(values);
            end
            values = values(:);
        end
    end

    methods (Access = private)
        function validateCount(~, n)
            %validateCount - Reject invalid counts before index arithmetic
            if ~isnumeric(n) || ~isreal(n) || ~isscalar(n) || ~isfinite(n) || ...
                    n < 0 || fix(n) ~= n || n > flintmax
                error("rdata:InvalidLength", "R byte/element counts must be exact finite nonnegative integers.")
            end
        end

        function validatePosition(reader)
            %validatePosition - Reject invalid cursor coordinates
            position = reader.Position;
            if ~isreal(position) || ~isfinite(position) || fix(position) ~= position || ...
                    position < 1 || position > numel(reader.Bytes) + 1
                error("rdata:InvalidOffset", "R reader cursor is outside the byte stream.")
            end
        end
    end
end
