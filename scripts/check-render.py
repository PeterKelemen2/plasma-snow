#!/usr/bin/env python3
"""Check a harness screenshot: the shader ran and snow is visible.

    scripts/check-render.py shot.png [--min-flake-pixels N]

Expects the default scene without a background image: a dark blue background
(#0b1a2e) with white flakes. It fails when:
  - the background color is missing (the shader did not run), or
  - there are too few bright pixels (no flakes were drawn, e.g. SVGs failed to load).
Uses only the Python standard library, so CI needs no extra packages.
"""
import argparse
import struct
import sys
import zlib


def read_png(path):
    data = open(path, "rb").read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError("not a PNG file")
    pos, idat, w = 8, b"", None
    while pos < len(data):
        length, tag = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if tag == b"IHDR":
            w, h, depth, ctype, _, _, interlace = struct.unpack(">IIBBBBB", body)
            if depth != 8 or ctype not in (2, 6) or interlace:
                raise ValueError(f"unsupported PNG (depth {depth}, color type {ctype}, interlace {interlace})")
            bpp = 4 if ctype == 6 else 3
        elif tag == b"IDAT":
            idat += body
        elif tag == b"IEND":
            break
    raw = zlib.decompress(idat)
    stride = w * bpp
    rows, prev = [], bytearray(stride)
    for y in range(h):
        f = raw[y * (stride + 1)]
        line = bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for i in range(stride):
            a = line[i - bpp] if i >= bpp else 0
            b = prev[i]
            c = prev[i - bpp] if i >= bpp else 0
            if f == 1:
                line[i] = (line[i] + a) & 255
            elif f == 2:
                line[i] = (line[i] + b) & 255
            elif f == 3:
                line[i] = (line[i] + (a + b) // 2) & 255
            elif f == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append(line)
        prev = line
    return w, h, bpp, rows


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("png")
    ap.add_argument("--min-flake-pixels", type=int, default=500)
    args = ap.parse_args()

    w, h, bpp, rows = read_png(args.png)
    background = bright = 0
    for line in rows:
        for x in range(0, w * bpp, bpp):
            r, g, b = line[x], line[x + 1], line[x + 2]
            if abs(r - 0x0b) <= 3 and abs(g - 0x1a) <= 3 and abs(b - 0x2e) <= 3:
                background += 1
            elif min(r, g, b) >= 170:
                bright += 1
    total = w * h
    print(f"{args.png}: {w}x{h}, background {100 * background / total:.1f} %, flake pixels {bright}")

    ok = True
    if background < total * 0.5:
        print("FAIL: background color missing; the shader probably did not run", file=sys.stderr)
        ok = False
    if bright < args.min_flake_pixels:
        print(f"FAIL: only {bright} flake pixels (need {args.min_flake_pixels}); no snow drawn", file=sys.stderr)
        ok = False
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
