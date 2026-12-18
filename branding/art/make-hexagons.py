#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Write branding/art/hexagons.svg: the hexagon field of the splash (design.md D2, task 2.3).

Regular flat-topped hexagons, side 30, in the pixel frame of the 1672x941 reference
(docs/branding/splash-2026-12.webp), the frame swoosh.png is drawn in. Lattice and fade were
measured on the reference (docs/research/branding.md "Hexagon field"): centers at
(1473.5 + 45 i, 108 + 26 i + 52 j), lines 2.6 wide in teal, brightest near (1525, 190) and
fading out over about 450 pixels, a little slower up and down than sideways.

    branding/art/make-hexagons.py            # writes hexagons.svg next to this script
    branding/art/make-hexagons.py -o FILE
"""

import argparse
import math
from pathlib import Path

SIDE = 30.0
H = SIDE * math.sqrt(3) / 2  # half the height of a flat-topped hexagon: 25.98
ORIGIN = (1473.5, 108.0)  # one hexagon center, measured
FIELD = (930.0, -60.0, 1740.0, 640.0)  # x0, y0, x1, y1: centers drawn inside this box
WIDTH, HEIGHT = 1672, 941
LINE = 2.6
COLOR = "#00c4e2"
GLOW = (1525.0, 190.0)  # center of the fade
RX = 480.0  # fade radius sideways; up and down it is RX * RY_SCALE
RY_SCALE = 1.1
# (offset, opacity) of the fade from GLOW outwards, fitted to the reference's line brightness
STOPS = [(0.0, 0.9), (0.12, 0.68), (0.26, 0.41), (0.45, 0.21), (0.64, 0.09), (0.82, 0.045),
         (1.0, 0.0)]


def corners(cx, cy):
    """Corners of a flat-topped hexagon, clockwise from the right one."""
    return [(cx + SIDE * math.cos(math.radians(a)), cy + SIDE * math.sin(math.radians(a)))
            for a in range(0, 360, 60)]


def edges():
    """Every edge of the field once, as rounded endpoint pairs."""
    seen = set()
    x0, y0, x1, y1 = FIELD
    ox, oy = ORIGIN
    i_lo = math.floor((x0 - ox) / (1.5 * SIDE)) - 1
    i_hi = math.ceil((x1 - ox) / (1.5 * SIDE)) + 1
    for i in range(i_lo, i_hi + 1):
        cx = ox + 1.5 * SIDE * i
        cy0 = oy + H * i
        j_lo = math.floor((y0 - cy0) / (2 * H)) - 1
        j_hi = math.ceil((y1 - cy0) / (2 * H)) + 1
        for j in range(j_lo, j_hi + 1):
            cy = cy0 + 2 * H * j
            if not (x0 <= cx <= x1 and y0 <= cy <= y1):
                continue
            pts = corners(cx, cy)
            for k in range(6):
                a = tuple(round(v, 2) for v in pts[k])
                b = tuple(round(v, 2) for v in pts[(k + 1) % 6])
                key = (min(a, b), max(a, b))
                if key not in seen:
                    seen.add(key)
                    yield key


def svg():
    def num(v):
        return f"{v:.2f}".rstrip("0").rstrip(".")

    path = " ".join(f"M{num(a[0])},{num(a[1])}L{num(b[0])},{num(b[1])}" for a, b in edges())
    stops = "\n".join(
        f'      <stop offset="{o}" stop-color="#fff" stop-opacity="{op}"/>' for o, op in STOPS)
    gx, gy = GLOW
    return f"""<?xml version="1.0" encoding="UTF-8"?>
<!-- SPDX-License-Identifier: CC-BY-SA-4.0 -->
<!-- Varanus OS hexagon field, made by branding/art/make-hexagons.py. Edit the script, not
     this file. Frame: the 1672x941 splash reference, as swoosh.png. -->
<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{HEIGHT}" viewBox="0 0 {WIDTH} {HEIGHT}">
  <defs>
    <radialGradient id="fade" gradientUnits="userSpaceOnUse" cx="{num(gx)}" cy="{num(gy)}" r="{num(RX)}"
                    gradientTransform="translate({num(gx)} {num(gy)}) scale(1 {RY_SCALE}) translate({num(-gx)} {num(-gy)})">
{stops}
    </radialGradient>
    <mask id="fade-mask" maskUnits="userSpaceOnUse" x="0" y="0" width="{WIDTH}" height="{HEIGHT}">
      <rect width="{WIDTH}" height="{HEIGHT}" fill="url(#fade)"/>
    </mask>
  </defs>
  <path mask="url(#fade-mask)" fill="none" stroke="{COLOR}" stroke-width="{LINE}" stroke-linejoin="round"
        d="{path}"/>
</svg>
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("-o", "--output", type=Path,
                        default=Path(__file__).resolve().parent / "hexagons.svg")
    args = parser.parse_args()
    args.output.write_text(svg())
    print(f"wrote {args.output}")


if __name__ == "__main__":
    main()
