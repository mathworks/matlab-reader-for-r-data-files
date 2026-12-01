classdef GzipDecoder < handle
    %GzipDecoder - Decode bounded gzip members using MATLAB operations
    %   DECODER = GzipDecoder(BYTES,LIMITS,STATE) reads gzip/DEFLATE bytes.
    %   Output size is checked before every literal, match, or stored block.

    % Copyright 2026 The MathWorks, Inc.

    properties (Access = private)
        Bytes (1,:) uint8
        Cursor (1,1) double = 1
        BitBuffer (1,1) uint32 = uint32(0)
        BitCount (1,1) double = 0
        History (1,:) uint8 = uint8.empty(1, 0)
        Buffer (1,:) uint8 = uint8.empty(1, 0)
        BufferCount (1,1) double = 0
        Chunks cell = cell(0, 1)
        TotalBytes (1,1) double = 0
        MemberBytes (1,1) double = 0
        Crc (1,1) uint32 = intmax("uint32")
        CrcTable (:,:) uint32
        Limits (1,1) struct
        State (1,1) rdata.internal.ParseState
        BlockCount (1,1) double = 0
        FixedLiterals (1,1) struct = struct()
        FixedDistances (1,1) struct = struct()
    end

    methods
        function decoder = GzipDecoder(bytes, limits, state)
            decoder.Bytes = bytes;
            decoder.Limits = limits;
            decoder.State = state;
            state.reserveAllocation(1024^2, limits)
            decoder.History = zeros(1, 32768, "uint8");
            decoder.Buffer = zeros(1, 65536, "uint8");
            decoder.CrcTable = makeCrcTable();
        end

        function bytes = decode(decoder)
            %decode - Return validated bytes from all bounded gzip members
            %   BYTES = decode(DECODER) checks headers, DEFLATE, CRC and size.
            memberCount = 0;
            while decoder.position() <= numel(decoder.Bytes)
                memberCount = memberCount + 1;
                if memberCount > decoder.Limits.MaxGzipMembers
                    error("rdata:AllocationLimitExceeded", "Gzip member count exceeds the configured work limit.")
                end
                decoder.MemberBytes = 0;
                decoder.Crc = intmax("uint32");
                decoder.readHeader()
                decoder.inflate()
                decoder.align()
                decoder.flush()
                expectedCrc = decoder.readLittleWord();
                expectedSize = decoder.readLittleWord();
                if expectedCrc ~= bitcmp(decoder.Crc) || ...
                        expectedSize ~= uint32(mod(decoder.MemberBytes, 2^32))
                    invalidGzip("Gzip CRC or uncompressed size is inconsistent.")
                end
            end
            if memberCount == 0
                invalidGzip("Gzip input is empty.")
            end
            decoder.State.reserveAllocation(decoder.TotalBytes, decoder.Limits)
            bytes = [decoder.Chunks{:}];
            bytes = reshape(uint8(bytes), 1, []);
        end
    end

    methods (Access = private)
        function readHeader(decoder)
            %readHeader - Validate and skip optional gzip header fields
            first = decoder.position();
            fixed = decoder.readSpan(10);
            if fixed(1) ~= 31 || fixed(2) ~= 139 || fixed(3) ~= 8 || bitand(fixed(4), 224) ~= 0
                invalidGzip("Invalid gzip signature, method, or reserved flags.")
            end
            flags = fixed(4);
            if bitand(flags, 4) ~= 0
                count = double(decoder.readBits(16));
                decoder.readSpan(count);
            end
            if bitand(flags, 8) ~= 0
                decoder.skipText(first)
            end
            if bitand(flags, 16) ~= 0
                decoder.skipText(first)
            end
            if bitand(flags, 2) ~= 0
                last = decoder.position() - 1;
                decoder.State.reserveAllocation(3*(last - first + 1) + 8192, decoder.Limits,"gzip-crc")
                headerCrc = bitcmp(updateCrc(decoder.Bytes(first:last), intmax("uint32"), decoder.CrcTable));
                expected = decoder.readBits(16);
                if bitand(headerCrc, uint32(65535)) ~= expected
                    invalidGzip("Gzip header CRC is inconsistent.")
                end
            end
        end

        function skipText(decoder, first)
            %skipText - Consume a bounded zero-terminated header field
            while decoder.readBits(8) ~= 0
                if decoder.position() - first > decoder.Limits.MaxStringBytes
                    error("rdata:StringTooLarge", "Gzip header text exceeds the configured limit.")
                end
            end
        end

        function inflate(decoder)
            %inflate - Read stored, fixed, or dynamic DEFLATE blocks
            lastBlock = false;
            while ~lastBlock
                decoder.BlockCount = decoder.BlockCount + 1;
                if decoder.BlockCount > decoder.Limits.MaxGzipBlocks
                    error("rdata:GzipWorkLimitExceeded", "Total DEFLATE blocks exceed the configured gzip work limit.")
                end
                lastBlock = decoder.readBits(1) ~= 0;
                blockType = double(decoder.readBits(2));
                if blockType == 0
                    decoder.align()
                    count = double(decoder.readBits(16));
                    complement = double(decoder.readBits(16));
                    if count + complement ~= 65535
                        invalidGzip("Stored DEFLATE lengths are inconsistent.")
                    end
                    decoder.checkOutput(count)
                    decoder.append(decoder.readSpan(count))
                elseif blockType == 1 || blockType == 2
                    if blockType == 1
                        if isempty(fieldnames(decoder.FixedLiterals))
                            literalLengths = [8*ones(1, 144), 9*ones(1, 112), 7*ones(1, 24), 8*ones(1, 8)];
                            decoder.FixedLiterals = makeHuffman(literalLengths,false);
                            decoder.FixedDistances = makeHuffman(5*ones(1,32),true);
                        end
                        literals = decoder.FixedLiterals;
                        distances = decoder.FixedDistances;
                    else
                        [literalLengths, distanceLengths] = decoder.dynamicLengths();
                        literals = makeHuffman(literalLengths, false);
                        distances = makeHuffman(distanceLengths, true);
                    end
                    decoder.inflateCodes(literals, distances)
                else
                    invalidGzip("Reserved DEFLATE block type.")
                end
            end
        end

        function [literalLengths, distanceLengths] = dynamicLengths(decoder)
            %dynamicLengths - Validate the dynamic Huffman length alphabet
            numLiterals = double(decoder.readBits(5)) + 257;
            numDistances = double(decoder.readBits(5)) + 1;
            numCodes = double(decoder.readBits(4)) + 4;
            if numLiterals > 286
                invalidGzip("Invalid DEFLATE literal alphabet size.")
            end
            order = [16 17 18 0 8 7 9 6 10 5 11 4 12 3 13 2 14 1 15];
            codeLengths = zeros(1, 19);
            for k = 1:numCodes
                codeLengths(order(k) + 1) = double(decoder.readBits(3));
            end
            codes = makeHuffman(codeLengths, false, true);
            lengths = zeros(1, numLiterals + numDistances);
            k = 1;
            while k <= numel(lengths)
                value = decoder.decodeSymbol(codes);
                if value <= 15
                    lengths(k) = value;
                    k = k + 1;
                else
                    if value == 16
                        if k == 1
                            invalidGzip("DEFLATE repeats a missing previous length.")
                        end
                        repeated = lengths(k - 1);
                        count = double(decoder.readBits(2)) + 3;
                    elseif value == 17
                        repeated = 0;
                        count = double(decoder.readBits(3)) + 3;
                    else
                        repeated = 0;
                        count = double(decoder.readBits(7)) + 11;
                    end
                    if count > numel(lengths) - k + 1
                        invalidGzip("DEFLATE code-length repeat exceeds its alphabet.")
                    end
                    lengths(k:k + count - 1) = repeated;
                    k = k + count;
                end
            end
            literalLengths = lengths(1:numLiterals);
            distanceLengths = lengths(numLiterals + 1:end);
            if literalLengths(257) == 0
                invalidGzip("DEFLATE literal alphabet has no end-of-block code.")
            end
        end

        function inflateCodes(decoder, literals, distances)
            %inflateCodes - Emit bounded literals and validated history matches
            ended = false;
            while ~ended
                capacity = min(65536,max(1,decoder.Limits.MaxDecompressedBytes - decoder.TotalBytes));
                decoder.State.reserveAllocation(2*capacity + 4096,decoder.Limits,"gzip-kernel");
                state = struct(Cursor=decoder.Cursor,BitBuffer=double(decoder.BitBuffer), ...
                    BitCount=decoder.BitCount,MemberBytes=decoder.MemberBytes,TotalBytes=decoder.TotalBytes, ...
                    MaxBytes=decoder.Limits.MaxDecompressedBytes,ParseState=decoder.State);
                [chunk,state,ended] = inflateChunk(decoder.Bytes,literals,distances,decoder.History,state,capacity);
                decoder.Cursor = state.Cursor;
                decoder.BitBuffer = uint32(state.BitBuffer);
                decoder.BitCount = state.BitCount;
                decoder.append(chunk)
            end
        end

        function symbol = decodeSymbol(decoder, tree)
            %decodeSymbol - Resolve one canonical LSB-indexed Huffman code
            index = double(decoder.peekBits(tree.MaxBits)) + 1;
            count = double(tree.Lengths(index));
            if count == 0
                invalidGzip("Invalid or incomplete DEFLATE Huffman code.")
            end
            decoder.readBits(count);
            symbol = double(tree.Symbols(index)) - 1;
        end

        function append(decoder, values)
            %append - Check the output bound before touching output storage
            count = numel(values);
            decoder.checkOutput(count)
            consumed = 0;
            while consumed < count
                take = min(count - consumed, numel(decoder.Buffer) - decoder.BufferCount);
                part = values(consumed + 1:consumed + take);
                decoder.Buffer(decoder.BufferCount + 1:decoder.BufferCount + take) = part;
                retained = min(take, 32768);
                positions = mod(decoder.MemberBytes + take - retained + (0:retained - 1), 32768) + 1;
                decoder.History(positions) = part(end - retained + 1:end);
                decoder.BufferCount = decoder.BufferCount + take;
                decoder.MemberBytes = decoder.MemberBytes + take;
                decoder.TotalBytes = decoder.TotalBytes + take;
                decoder.State.recordExpansion(decoder.TotalBytes)
                consumed = consumed + take;
                if decoder.BufferCount == numel(decoder.Buffer)
                    decoder.flush()
                end
            end
        end

        function checkOutput(decoder, count)
            %checkOutput - Reject an expansion before any output allocation
            if count > decoder.Limits.MaxDecompressedBytes - decoder.TotalBytes
                error("rdata:DecompressedDataTooLarge", "Gzip expansion exceeds the configured byte limit.")
            end
        end

        function flush(decoder)
            %flush - Store a bounded output chunk and update member CRC
            if decoder.BufferCount == 0
                return
            end
            decoder.State.reserveAllocation(decoder.BufferCount + 8, decoder.Limits)
            decoder.State.reserveAllocation(2*decoder.BufferCount + 8192,decoder.Limits,"gzip-crc")
            chunk = decoder.Buffer(1:decoder.BufferCount);
            decoder.Crc = updateCrc(chunk, decoder.Crc, decoder.CrcTable);
            decoder.Chunks{end + 1, 1} = chunk;
            decoder.BufferCount = 0;
        end

        function value = peekBits(decoder, count)
            %peekBits - Read ahead without consuming the selected bits
            while decoder.BitCount < count
                if decoder.Cursor > numel(decoder.Bytes)
                    invalidGzip("Truncated gzip/DEFLATE data.")
                end
                decoder.BitBuffer = bitor(decoder.BitBuffer, ...
                    bitshift(uint32(decoder.Bytes(decoder.Cursor)), decoder.BitCount));
                decoder.Cursor = decoder.Cursor + 1;
                decoder.BitCount = decoder.BitCount + 8;
            end
            value = bitand(decoder.BitBuffer, bitshift(uint32(1), count) - uint32(1));
        end

        function value = readBits(decoder, count)
            %readBits - Consume up to sixteen validated bitstream bits
            value = decoder.peekBits(count);
            decoder.BitBuffer = bitshift(decoder.BitBuffer, -count);
            decoder.BitCount = decoder.BitCount - count;
        end

        function align(decoder)
            %align - Discard padding to the next byte boundary
            decoder.readBits(mod(decoder.BitCount, 8));
        end

        function position = position(decoder)
            %position - Return the logical byte position including read-ahead
            position = decoder.Cursor - floor(decoder.BitCount/8);
        end

        function bytes = readSpan(decoder, count)
            %readSpan - Read aligned bytes without allocating from a false count
            first = decoder.position();
            if mod(decoder.BitCount, 8) ~= 0 || count > numel(decoder.Bytes) - first + 1
                invalidGzip("Truncated or unaligned gzip byte record.")
            end
            bytes = decoder.Bytes(first:first + count - 1);
            decoder.Cursor = first + count;
            decoder.BitBuffer = uint32(0);
            decoder.BitCount = 0;
        end

        function value = readLittleWord(decoder)
            %readLittleWord - Read an aligned little-endian uint32 trailer
            bytes = decoder.readSpan(4);
            value = bitor(bitor(uint32(bytes(1)), bitshift(uint32(bytes(2)), 8)), ...
                bitor(bitshift(uint32(bytes(3)), 16), bitshift(uint32(bytes(4)), 24)));
        end
    end
end

function [output,state,ended] = inflateChunk(bytes,literals,distances,history,state,capacity)
%inflateChunk - Decode into fixed scratch storage using local numeric state
cursor = state.Cursor;
buffer = state.BitBuffer;
bitCount = state.BitCount;
memberBytes = state.MemberBytes;
remaining = state.MaxBytes - state.TotalBytes;
powers = 2.^(0:32);
literalSymbols = literals.Symbols;
literalLengths = literals.Lengths;
literalBits = literals.MaxBits;
distanceSymbols = distances.Symbols;
distanceLengths = distances.Lengths;
distanceBits = distances.MaxBits;
lengthBase = [3:10,11 13 15 17 19 23 27 31 35 43 51 59 67 83 99 115 131 163 195 227 258];
lengthExtra = [zeros(1,8),repelem(1:5,4),0];
distanceBase = [1 2 3 4 5 7 9 13 17 25 33 49 65 97 129 193 257 385 ...
    513 769 1025 1537 2049 3073 4097 6145 8193 12289 16385 24577];
distanceExtra = [zeros(1,4),repelem(1:13,2)];
output = zeros(1,capacity,"uint8");
written = 0;
ended = false;
while true
    % Return before a token could cross scratch storage (max match 258).
    if written > 0 && written > capacity - 258
        break
    end
    while bitCount < literalBits
        if cursor > numel(bytes)
            invalidGzip("Truncated gzip/DEFLATE data.")
        end
        buffer = buffer + double(bytes(cursor))*powers(bitCount+1);
        cursor = cursor + 1;
        bitCount = bitCount + 8;
    end
    index = mod(buffer,powers(literalBits+1)) + 1;
    countBits = double(literalLengths(index));
    if countBits == 0
        invalidGzip("Invalid or incomplete DEFLATE Huffman code.")
    end
    symbol = double(literalSymbols(index)) - 1;
    buffer = floor(buffer/powers(countBits+1));
    bitCount = bitCount - countBits;
    if symbol < 256
        if written >= remaining
            state.ParseState.recordExpansion(state.TotalBytes+written)
            error("rdata:DecompressedDataTooLarge","Gzip expansion exceeds the configured byte limit.")
        end
        written = written + 1;
        output(written) = uint8(symbol);
    elseif symbol == 256
        ended = true;
        break
    else
        if symbol > 285
            invalidGzip("Reserved DEFLATE length code.")
        end
        index = symbol - 256;
        extra = lengthExtra(index);
        while bitCount < extra
            if cursor > numel(bytes)
                invalidGzip("Truncated gzip/DEFLATE data.")
            end
            buffer = buffer + double(bytes(cursor))*powers(bitCount+1);
            cursor = cursor + 1;
            bitCount = bitCount + 8;
        end
        count = lengthBase(index) + mod(buffer,powers(extra+1));
        buffer = floor(buffer/powers(extra+1));
        bitCount = bitCount - extra;
        while bitCount < distanceBits
            if cursor > numel(bytes)
                invalidGzip("Truncated gzip/DEFLATE data.")
            end
            buffer = buffer + double(bytes(cursor))*powers(bitCount+1);
            cursor = cursor + 1;
            bitCount = bitCount + 8;
        end
        index = mod(buffer,powers(distanceBits+1)) + 1;
        countBits = double(distanceLengths(index));
        if countBits == 0
            invalidGzip("Invalid or incomplete DEFLATE Huffman code.")
        end
        symbol = double(distanceSymbols(index)) - 1;
        buffer = floor(buffer/powers(countBits+1));
        bitCount = bitCount - countBits;
        if symbol > 29
            invalidGzip("Reserved DEFLATE distance code.")
        end
        extra = distanceExtra(symbol+1);
        while bitCount < extra
            if cursor > numel(bytes)
                invalidGzip("Truncated gzip/DEFLATE data.")
            end
            buffer = buffer + double(bytes(cursor))*powers(bitCount+1);
            cursor = cursor + 1;
            bitCount = bitCount + 8;
        end
        distance = distanceBase(symbol+1) + mod(buffer,powers(extra+1));
        buffer = floor(buffer/powers(extra+1));
        bitCount = bitCount - extra;
        if distance > min(memberBytes+written,32768)
            invalidGzip("DEFLATE match references unavailable history.")
        end
        if count > remaining - written
            state.ParseState.recordExpansion(state.TotalBytes+written)
            error("rdata:DecompressedDataTooLarge","Gzip expansion exceeds the configured byte limit.")
        end
        patternCount = min(distance,count);
        first = written - distance + 1;
        priorCount = min(patternCount,max(0,1-first));
        pattern = zeros(1,patternCount,"uint8");
        if priorCount > 0
            positions = mod(memberBytes+first-1+(0:priorCount-1),32768)+1;
            pattern(1:priorCount) = history(positions);
        end
        pattern(priorCount+1:end) = output(first+priorCount:first+patternCount-1);
        output(written+1:written+count) = pattern(mod(0:count-1,patternCount)+1);
        written = written + count;
    end
end
output = output(1:written);
state.Cursor = cursor;
state.BitBuffer = buffer;
state.BitCount = bitCount;
end

function tree = makeHuffman(lengths, allowEmpty, requireComplete)
if nargin < 3
    requireComplete = false;
end
maxBits = max(lengths);
if maxBits == 0
    if ~allowEmpty
        invalidGzip("DEFLATE Huffman alphabet is empty.")
    end
    tree = struct(MaxBits=1, Symbols=zeros(1, 2, "uint16"), Lengths=zeros(1, 2, "uint8"));
    return
end
counts = accumarray(lengths(lengths > 0).', 1, [maxBits, 1]).';
remaining = 1;
for bits = 1:maxBits
    remaining = 2*remaining - counts(bits);
    if remaining < 0
        invalidGzip("DEFLATE Huffman alphabet is oversubscribed.")
    end
end
if remaining > 0 && (maxBits ~= 1 || requireComplete)
    invalidGzip("DEFLATE Huffman alphabet is incomplete.")
end
next = zeros(1, maxBits);
for bits = 2:maxBits
    next(bits) = 2*(next(bits - 1) + counts(bits - 1));
end
symbols = zeros(1, 2^maxBits, "uint16");
codeLengths = zeros(1, 2^maxBits, "uint8");
for symbol = 0:numel(lengths) - 1
    bits = lengths(symbol + 1);
    if bits > 0
        code = next(bits);
        next(bits) = code + 1;
        reversed = 0;
        for k = 1:bits
            reversed = 2*reversed + mod(code, 2);
            code = floor(code/2);
        end
        indices = reversed + 1:2^bits:numel(symbols);
        symbols(indices) = uint16(symbol + 1);
        codeLengths(indices) = uint8(bits);
    end
end
tree = struct(MaxBits=maxBits, Symbols=symbols, Lengths=codeLengths);
end

function crcTable = makeCrcTable()
crcTable = zeros(256, 32, "uint32");
polynomial = uint32(hex2dec("EDB88320"));
for k = 0:255
    crc = uint32(k);
    for bit = 1:8
        if bitand(crc, uint32(1)) ~= 0
            crc = bitxor(bitshift(crc, -1), polynomial);
        else
            crc = bitshift(crc, -1);
        end
    end
    crcTable(k + 1, 1) = crc;
end
for column = 2:32
    for k = 1:256
        previous = crcTable(k, column - 1);
        crcTable(k, column) = bitxor(bitshift(previous, -8), crcTable(double(bitand(previous, 255)) + 1, 1));
    end
end
end

function crc = updateCrc(bytes, crc, crcTable)
% CRC is linear: compute each 32-byte input contribution in batches, then
% advance the prior state by 32 zero bytes and combine the contribution.
whole = floor(numel(bytes)/32)*32;
groups = reshape(bytes(1:whole),32,[]);
contributions = zeros(1,size(groups,2),"uint32");
for k = 1:32
    terms = crcTable(double(groups(k,:))+1,33-k).';
    contributions = bitxor(contributions,terms);
end
for k = 1:numel(contributions)
    advanced = bitxor(crcTable(double(bitand(crc,255))+1,32), ...
        crcTable(double(bitand(bitshift(crc,-8),255))+1,31));
    advanced = bitxor(advanced,crcTable(double(bitand(bitshift(crc,-16),255))+1,30));
    advanced = bitxor(advanced,crcTable(double(bitshift(crc,-24))+1,29));
    crc = bitxor(advanced,contributions(k));
end
for k = whole + 1:numel(bytes)
    crc = bitxor(bitshift(crc, -8), crcTable(double(bitand(bitxor(crc, uint32(bytes(k))), 255)) + 1, 1));
end
end

function invalidGzip(message)
error("rdata:InvalidHeader", "%s", message)
end
