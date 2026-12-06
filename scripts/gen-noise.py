#!/usr/bin/env python3
"""Generate package/contents/images/noise.png: 256x256 opaque RGB white noise.

The shader reads it with texelFetch as a cheap random-number table. Alpha is kept
at 255, so Qt's premultiplication never changes the RGB values. Fixed seed, so
the output is reproducible.
"""
import random, struct, zlib, pathlib

N = 256
rng = random.Random(0x5EED)
raw = b"".join(b"\x00" + bytes(rng.getrandbits(8) for _ in range(N * 3)) for _ in range(N))

def chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 2, 0, 0, 0)) \
    + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")
out = pathlib.Path(__file__).resolve().parent.parent / "package/contents/images/noise.png"
out.write_bytes(png)
print(f"wrote {out} ({len(png)} bytes)")
