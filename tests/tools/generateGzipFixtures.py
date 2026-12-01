"""Generate deterministic development-only gzip reference streams."""
# Copyright 2026 The MathWorks, Inc.

import gzip
import pathlib
import random
import struct
import sys
import zlib

root = pathlib.Path(sys.argv[1])
root.mkdir(parents=True, exist_ok=True)
rng = random.Random(1729)

def member(data, level=6, strategy=zlib.Z_DEFAULT_STRATEGY, header=None):
    compressor = zlib.compressobj(level, zlib.DEFLATED, -15, 8, strategy)
    body = compressor.compress(data) + compressor.flush()
    header = header or bytes.fromhex("1f8b0800000000000003")
    return header + body + struct.pack("<II", zlib.crc32(data), len(data) & 0xffffffff)

cases = {
    "empty": (b"", 6, zlib.Z_DEFAULT_STRATEGY),
    "stored": (bytes(rng.randrange(256) for _ in range(70000)), 0, zlib.Z_DEFAULT_STRATEGY),
    "fixed": (b"abracadabra" * 3000, 6, zlib.Z_FIXED),
    "dynamic": ((b"Financial data: 1234567890;" * 3000) + bytes(range(256)) * 7, 9, zlib.Z_DEFAULT_STRATEGY),
    "binary": (bytes(rng.randrange(256) for _ in range(4096)), 6, zlib.Z_DEFAULT_STRATEGY),
    "overlap": (b"x" * 100000, 9, zlib.Z_DEFAULT_STRATEGY),
}
for name, (data, level, strategy) in cases.items():
    (root / (name + ".bin")).write_bytes(data)
    (root / (name + ".gz")).write_bytes(member(data, level, strategy))

header = bytes.fromhex("1f8b081e000000000003") + struct.pack("<H", 3) + b"abc" + b"prices.bin\0" + b"fixture\0"
header += struct.pack("<H", zlib.crc32(header) & 0xffff)
data = b"Optional gzip fields and header CRC"
(root / "header.bin").write_bytes(data)
(root / "header.gz").write_bytes(member(data, header=header))
data = b"first member\0second member"
(root / "concat.bin").write_bytes(data)
(root / "concat.gz").write_bytes(member(b"first member\0") + member(b"second member"))

plain = member(b"expanded" * 2000)
bad = bytearray(plain)
bad[-8] ^= 1
(root / "bad_crc.gz").write_bytes(bad)
bad = bytearray(plain)
bad[-4] ^= 1
(root / "bad_size.gz").write_bytes(bad)
bad = bytearray((root / "header.gz").read_bytes())
bad[len(header) - 2] ^= 1
(root / "bad_header_crc.gz").write_bytes(bad)
(root / "truncated.gz").write_bytes(plain[:-3])
(root / "reserved_block.gz").write_bytes(bytes.fromhex("1f8b0800000000000003070000000000000000"))
(root / "bad_stored.gz").write_bytes(bytes.fromhex("1f8b08000000000000030101000100410000000001000000"))
(root / "reserved_flags.gz").write_bytes(bytes.fromhex("1f8b0820000000000003") + plain[10:])
(root / "wrong_method.gz").write_bytes(bytes.fromhex("1f8b0900000000000003") + plain[10:])

def bits(fields):
    value = 0
    count = 0
    out = bytearray()
    for number, width in fields:
        value |= number << count
        count += width
        while count >= 8:
            out.append(value & 255)
            value >>= 8
            count -= 8
    if count:
        out.append(value & 255)
    return bytes(out)

def bad_block(name, fields):
    (root / (name + ".gz")).write_bytes(bytes.fromhex("1f8b0800000000000003") + bits(fields) + bytes(8))

dynamic_prefix = [(1, 1), (2, 2), (0, 5), (0, 5), (0, 4)]
bad_block("bad_alphabet_count", [(1, 1), (2, 2), (31, 5), (0, 5), (0, 4)])
bad_block("oversubscribed", dynamic_prefix + [(1, 3)] * 4)
bad_block("incomplete", dynamic_prefix + [(0, 3), (0, 3), (0, 3), (2, 3)])
bad_block("repeat_without_previous", dynamic_prefix + [(1, 3), (0, 3), (0, 3), (1, 3), (1, 1), (0, 2)])
zero_codes = dynamic_prefix + [(0, 3), (0, 3), (1, 3), (1, 3)]
bad_block("missing_end_code", zero_codes + [(1, 1), (127, 7), (1, 1), (109, 7)])
bad_block("repeat_overflow", zero_codes + [(1, 1), (127, 7), (1, 1), (127, 7)])
bad_block("reserved_length", [(1, 1), (1, 2), (99, 8)])
bad_block("reserved_distance", [(1, 1), (1, 2), (64, 7), (15, 5)])
bad_block("missing_history", [(1, 1), (1, 2), (64, 7), (0, 5)])
bad_block("empty_code_alphabet", dynamic_prefix + [(0, 3)] * 4)

# A valid dynamic literal alphabet can have no distance codes if no match is
# emitted. Code-length codes: 18 -> 0, 0 -> 10, 1 -> 11 (canonical MSB codes).
code_order = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1]
length_map = {18: 1, 0: 2, 1: 2}
prefix = [(1, 1), (2, 2), (0, 5), (0, 5), (14, 4)]
prefix += [(length_map.get(code, 0), 3) for code in code_order]
lengths = [(0, 1), (54, 7), (3, 2), (0, 1), (127, 7), (0, 1), (41, 7), (3, 2), (1, 2)]
data = b"A"
encoded = bytes.fromhex("1f8b0800000000000003") + bits(prefix + lengths + [(0, 1), (1, 1)])
encoded += struct.pack("<II", zlib.crc32(data), len(data))
assert gzip.decompress(encoded) == data
(root / "empty_distance.gz").write_bytes(encoded)
(root / "empty_distance.bin").write_bytes(data)
bad_prefix = [(1, 1), (2, 2), (1, 5), (0, 5), (14, 4)]
bad_prefix += [(length_map.get(code, 0), 3) for code in code_order]
bad_lengths = [(0, 1), (127, 7), (0, 1), (107, 7), (3, 2), (3, 2), (1, 2)]
bad_block("empty_distance_match", bad_prefix + bad_lengths + [(1, 1)])

for k in range(50):
    count = rng.choice([0, 1, 2, 3, 8, 31, 257, 4096, 32768, 65536])
    if k % 4 == 0:
        data = bytes(rng.randrange(256) for _ in range(count))
    elif k % 4 == 1:
        data = bytes([k]) * count
    elif k % 4 == 2:
        data = (b"prices,dates,values\n" * (count // 20 + 2))[:count]
    else:
        data = bytes(range(256)) * (count // 256) + bytes(range(count % 256))
    strategy = [zlib.Z_DEFAULT_STRATEGY, zlib.Z_FIXED, zlib.Z_HUFFMAN_ONLY, zlib.Z_RLE][k % 4]
    level = k % 10
    encoded = member(data, level, strategy)
    if k % 5 == 0:
        split = len(data) // 2
        encoded = member(data[:split], level, strategy) + member(data[split:], level, strategy)
    name = f"fuzz_{k:03d}"
    (root / (name + ".gz")).write_bytes(encoded)
    (root / (name + ".bin")).write_bytes(data)
empty_fixed = []
for count in [31, 32, 33, 32767, 32768, 32769, 65278, 65279, 65535, 65536, 65537, 131073]:
    for kind in ["random", "overlap"]:
        data = bytes(rng.randrange(256) for _ in range(count)) if kind == "random" else (b"abcdefg" * (count // 7 + 1))[:count]
        encoded = member(data, 6, zlib.Z_FIXED if count % 2 else zlib.Z_DEFAULT_STRATEGY)
        assert gzip.decompress(encoded) == data
        name = f"kernel_{kind}_{count}"
        (root / (name + ".gz")).write_bytes(encoded)
        (root / (name + ".bin")).write_bytes(data)
for k in range(256):
    empty_fixed.extend([(int(k == 255), 1), (1, 2), (0, 7)])
fixed_member = bytes.fromhex("1f8b0800000000000003") + bits(empty_fixed) + bytes(8)
stored_body = b"\x00\x00\x00\xff\xff" * 255 + b"\x01\x00\x00\xff\xff"
stored_member = bytes.fromhex("1f8b0800000000000003") + stored_body + bytes(8)
for name, encoded in [("many_empty_fixed", fixed_member), ("many_empty_stored", stored_member),
                      ("many_empty_concat", fixed_member + stored_member)]:
    assert gzip.decompress(encoded) == b""
    (root / (name + ".gz")).write_bytes(encoded)
    (root / (name + ".bin")).write_bytes(b"")
(root / "source-copy.py").write_bytes(pathlib.Path(__file__).read_bytes())
