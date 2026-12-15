#!/usr/bin/python3
# SPDX-License-Identifier: MIT
"""Recolor a Plasma theme's SVG files from a color map, and check the result.

usage: python3 -I recolor.py <colormap> <theme-dir>            recolor in place
       python3 -I recolor.py --verify <colormap> <theme-dir>   check a recolored tree

Every color in every .svg and .svgz file below <theme-dir> must be known: listed in the
map, or a gray (channels within 16 of each other), which is left as it is. Anything else
fails, and then nothing is written, so a new upstream color can't slip through.
The map (format in its header) names a palette and gives each listed color a palette name
or "keep". A blue or violet color (hue 195 to 290) can't be kept.
--verify fails if a color is left that is not a gray, a palette color or a kept color.
Design: openspec add-kde-look design.md D6.
"""
import colorsys
import gzip
import pathlib
import re
import sys

HEX6 = r"#[0-9a-fA-F]{6}"
HEX3 = r"#[0-9a-fA-F]{3}"
# Not after url( or href=" (references to element ids), and not followed by more of a name.
COLOR = re.compile(r"(?<!url\()(?<!href=\")(" + HEX6 + "|" + HEX3 + r")(?![\w-])"
                   r"|rgb\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*\)")
OTHER_FORMAT = re.compile(r"\b(?:rgba|hsla?)\(")
NAMED = re.compile(r"(?:fill|stroke|stop-color|flood-color|lighting-color|color)"
                   r"\s*[:=]\s*\"?([A-Za-z]+)\b(?!\s*\()")
NAMED_OK = {"none", "currentcolor", "inherit", "transparent", "white", "black", "url"}
GRAY_SPREAD = 16


def norm(token):
    token = token.lower()
    if len(token) == 4:
        return "#" + "".join(ch * 2 for ch in token[1:])
    return token


def channels(color):
    return tuple(int(color[i:i + 2], 16) for i in (1, 3, 5))


def is_gray(color):
    c = channels(color)
    return max(c) - min(c) <= GRAY_SPREAD


def is_blue(color):
    if is_gray(color):
        return False
    h, _, _ = colorsys.rgb_to_hls(*(v / 255 for v in channels(color)))
    return 195 <= h * 360 <= 290


def load_map(path):
    palette, entries, errors = {}, {}, []
    for n, raw in enumerate(pathlib.Path(path).read_text(encoding="utf-8").splitlines(), 1):
        # A comment starts with "# " or is a lone "#"; text after "  # " is a remark.
        if raw.startswith("# ") or raw.strip() in ("", "#"):
            continue
        line = raw.split("  # ", 1)[0].strip()
        fields = line.split()
        if fields[0] == "palette" and len(fields) == 3 and re.fullmatch(HEX6, fields[2]):
            palette[fields[1]] = fields[2].lower()
        elif len(fields) == 2 and re.fullmatch(HEX6, fields[0]) and fields[0] == fields[0].lower():
            src, dst = fields
            if src in entries:
                errors.append(f"{path}:{n}: {src} listed twice")
            elif dst != "keep" and dst not in palette:
                errors.append(f"{path}:{n}: unknown palette name {dst}")
            elif dst == "keep" and is_blue(src):
                errors.append(f"{path}:{n}: {src} is blue or violet and can't be kept")
            entries[src] = src if dst == "keep" else palette[dst]
        else:
            errors.append(f"{path}:{n}: can't read: {raw}")
    return palette, entries, errors


def svg_files(base):
    return sorted(p for p in pathlib.Path(base).rglob("*") if p.suffix in (".svg", ".svgz"))


def read_svg(p):
    data = p.read_bytes()
    gz = data[:2] == b"\x1f\x8b"
    return (gzip.decompress(data) if gz else data).decode("utf-8"), gz


def scan(text, where, errors):
    """Yield (match, normalized color); record formats and names this script can't map."""
    for m in OTHER_FORMAT.finditer(text):
        errors.append(f"{where}: unsupported color format {text[m.start():m.start() + 24]!r}")
    for m in NAMED.finditer(text):
        if m.group(1).lower() not in NAMED_OK:
            errors.append(f"{where}: named color {m.group(1)!r}")
    for m in COLOR.finditer(text):
        if m.group(1):
            yield m, norm(m.group(1))
        else:
            rgb = tuple(int(v) for v in m.group(2, 3, 4))
            if max(rgb) > 255:
                errors.append(f"{where}: bad color {m.group(0)}")
                continue
            yield m, "#%02x%02x%02x" % rgb


def recolor(mapfile, base):
    _, entries, errors = load_map(mapfile)
    out, unknown = {}, {}
    for p in svg_files(base):
        text, gz = read_svg(p)
        where = str(p.relative_to(base))

        def repl(m, color):
            if color in entries:
                return entries[color]
            if is_gray(color):
                return m.group(0)
            unknown.setdefault(color, set()).add(where)
            return m.group(0)
        pieces, last = [], 0
        for m, color in scan(text, where, errors):
            pieces += [text[last:m.start()], repl(m, color)]
            last = m.end()
        pieces.append(text[last:])
        out[p] = ("".join(pieces), gz)
    for color, files in sorted(unknown.items()):
        errors.append(f"unknown color {color} in {', '.join(sorted(files)[:4])}")
    if errors:
        errors = list(dict.fromkeys(errors))
        print("\n".join(errors), file=sys.stderr)
        print(f"{len(errors)} errors: nothing written", file=sys.stderr)
        return 1
    for p, (text, gz) in out.items():
        data = text.encode("utf-8")
        p.write_bytes(gzip.compress(data, mtime=0) if gz else data)
    print(f"recolored {len(out)} files")
    return 0


def verify(mapfile, base):
    palette, entries, errors = load_map(mapfile)
    allowed = set(palette.values()) | {c for c, t in entries.items() if c == t}
    seen = 0
    for p in svg_files(base):
        text, _ = read_svg(p)
        where = str(p.relative_to(base))
        for _, color in scan(text, where, errors):
            seen += 1
            if not (is_gray(color) or color in allowed):
                errors.append(f"{where}: {color} is not a gray, palette or kept color")
    if errors:
        errors = list(dict.fromkeys(errors))
        print("\n".join(errors), file=sys.stderr)
        print(f"{len(errors)} errors", file=sys.stderr)
        return 1
    print(f"verified {seen} colors in {len(svg_files(base))} files")
    return 0


def main(argv):
    if len(argv) == 4 and argv[1] == "--verify":
        return verify(argv[2], argv[3])
    if len(argv) == 3:
        return recolor(argv[1], argv[2])
    print(__doc__.split("\n\n")[1], file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
