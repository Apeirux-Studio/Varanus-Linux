#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Count colored edge pixels in a screenshot of dark text on white (design.md D4 of add-fonts).

Grayscale antialiasing gives edge pixels with R = G = B; RGB subpixel antialiasing gives
colored ones. Prints "inked=N colored=M ratio=R": inked pixels are the ones not near white,
colored ones are inked pixels whose channels differ by more than the threshold.

Usage: fringe-count.py SHOT.ppm [THRESHOLD] [SKIP_TOP]   (binary PPM, as QEMU's screendump
writes). SKIP_TOP rows at the top are left out: Brave's first-run notice bar (about 56 px at
1280x800) has a colored button and icon.
"""
import sys


def read_ppm(path):
    data = open(path, "rb").read()
    fields, pos = [], 0
    while len(fields) < 4:  # magic, width, height, maxval; skip comments
        while data[pos:pos + 1].isspace():
            pos += 1
        if data[pos:pos + 1] == b"#":
            pos = data.index(b"\n", pos) + 1
            continue
        end = pos
        while not data[end:end + 1].isspace():
            end += 1
        fields.append(data[pos:end])
        pos = end
    if fields[0] != b"P6" or int(fields[3]) != 255:
        sys.exit(f"{path}: not an 8-bit binary PPM")
    w, h = int(fields[1]), int(fields[2])
    return w, h, data[pos + 1:pos + 1 + w * h * 3]


def main():
    path = sys.argv[1]
    threshold = int(sys.argv[2]) if len(sys.argv) > 2 else 40
    skip_top = int(sys.argv[3]) if len(sys.argv) > 3 else 0
    w, h, px = read_ppm(path)
    inked = colored = 0
    for i in range(skip_top * w * 3, w * h * 3, 3):
        r, g, b = px[i], px[i + 1], px[i + 2]
        if min(r, g, b) > 235:
            continue
        inked += 1
        if max(r, g, b) - min(r, g, b) > threshold:
            colored += 1
    ratio = colored / inked if inked else 0.0
    print(f"inked={inked} colored={colored} ratio={ratio:.4f}")


if __name__ == "__main__":
    main()
