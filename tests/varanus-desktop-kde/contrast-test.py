#!/usr/bin/python3
# SPDX-License-Identifier: MIT
"""Check that every text color of a KDE color scheme reaches 4.5:1 against its background.

usage: python3 -I tests/varanus-desktop-kde/contrast-test.py [desktop-kde/Varanus.colors]
Spec: openspec "desktop-kde-look", requirement "Readable text". Contrast is WCAG 2's ratio.
Pairs: in each [Colors:*] set, every Foreground* key on BackgroundNormal and on
BackgroundAlternate; in [WM], the active and the inactive title text on their backgrounds.
Disabled controls are exempt, so [ColorEffects:Disabled] is not checked. The inactive-window
effect must be off: with it on, Plasma changes the colors of inactive windows, which this
test can't see. A missing set or key fails, so nothing passes by being left out.
"""
import pathlib
import sys

MIN = 4.5
SETS = ["Button", "Complementary", "Header", "Header][Inactive", "Selection", "Tooltip",
        "View", "Window"]
FOREGROUNDS = ["Normal", "Inactive", "Active", "Link", "Visited", "Negative", "Neutral",
               "Positive"]
BACKGROUNDS = ["Normal", "Alternate"]
WM = [("activeForeground", "activeBackground"), ("inactiveForeground", "inactiveBackground")]


def parse(path):
    sections, cur = {}, None
    for line in pathlib.Path(path).read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            cur = sections.setdefault(line[1:-1], {})
        elif "=" in line and cur is not None:
            key, value = line.split("=", 1)
            cur[key.strip()] = value.strip()
    return sections


def rgb(value):
    """'r,g,b' or 'r,g,b,255' to a tuple; anything else (alpha, names) is an error."""
    parts = [int(p) for p in value.split(",")]
    if len(parts) == 4 and parts[3] == 255:
        parts = parts[:3]
    if len(parts) != 3 or not all(0 <= p <= 255 for p in parts):
        raise ValueError(f"not an opaque r,g,b color: {value}")
    return tuple(parts)


def luminance(color):
    def channel(c):
        c /= 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (channel(c) for c in color)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    la, lb = sorted((luminance(a), luminance(b)), reverse=True)
    return (la + 0.05) / (lb + 0.05)


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "desktop-kde/Varanus.colors"
    scheme = parse(path)
    pairs, errors = [], []

    def get(section, key):
        value = scheme.get(section, {}).get(key)
        if value is None:
            errors.append(f"missing [{section}] {key}")
            return None
        try:
            return rgb(value)
        except ValueError as e:
            errors.append(f"[{section}] {key}: {e}")
            return None

    for s in SETS:
        section = "Colors:" + s
        for bg in BACKGROUNDS:
            for fg in FOREGROUNDS:
                pairs.append((section, "Foreground" + fg, "Background" + bg))
    pairs += [("WM", fg, bg) for fg, bg in WM]

    if scheme.get("ColorEffects:Inactive", {}).get("Enable", "false").lower() != "false":
        errors.append("[ColorEffects:Inactive] Enable must be false")

    fails = 0
    for section, fg_key, bg_key in pairs:
        fg, bg = get(section, fg_key), get(section, bg_key)
        if fg is None or bg is None:
            continue
        ratio = contrast(fg, bg)
        ok = ratio >= MIN
        fails += not ok
        print(f"{'PASS' if ok else 'FAIL'}: [{section}] {fg_key} on {bg_key}: {ratio:.2f}:1")
    for e in errors:
        print(f"FAIL: {e}")
    total = fails + len(errors)
    print(f"{len(pairs)} pairs, {total} failures (minimum {MIN}:1)")
    return 1 if total else 0


if __name__ == "__main__":
    sys.exit(main())
