#!/usr/bin/python3
# SPDX-License-Identifier: MIT
# Helpers for the desktop look checks of tests/installer/look-check.sh (openspec add-kde-look).
#   look_vm.py panels < plasma-org.kde.plasma.desktop-appletsrc
#       one line per panel: "<edge>: <widget> <widget> ...", in the panel's order, then
#       "launchers: <desktop file> ..." for each task manager with pins
#   look_vm.py colors <file.ppm> <half-width> <height>
#       how many colors the box at the bottom center has (2*half-width by height pixels)
#   look_vm.py pointer <qmp.sock> <width> <height> <x0> <y0> <x1> <y1> <seconds>
#       moves the absolute pointer (a USB tablet) from x0,y0 to x1,y1 in pixels, smoothly
import json
import re
import socket
import sys
import time

EDGES = {"3": "top", "4": "bottom", "5": "left", "6": "right"}


def panels(text):
    # KConfig groups look like [Containments][2][Applets][3]; keys follow until the next group.
    groups, cur = {}, None
    for line in text.splitlines():
        if line.startswith("["):
            cur = tuple(re.findall(r"\[([^\]]*)\]", line))
            groups.setdefault(cur, {})
        elif "=" in line and cur is not None:
            k, v = line.split("=", 1)
            groups[cur][k] = v
    for g, keys in sorted(groups.items()):
        if len(g) != 2 or g[0] != "Containments" or keys.get("plugin") != "org.kde.panel":
            continue
        order = groups.get(g + ("General",), {}).get("AppletOrder", "")
        ids = [i for i in order.split(";") if i]
        names = [groups.get(g + ("Applets", i), {}).get("plugin", "?") for i in ids]
        print(f"{EDGES.get(keys.get('location'), keys.get('location'))}: {' '.join(names)}")
        for i in ids:
            conf = groups.get(g + ("Applets", i, "Configuration", "General"), {})
            if "launchers" in conf:
                pins = [p.removeprefix("applications:") for p in conf["launchers"].split(",") if p]
                print(f"launchers: {' '.join(pins)}")


def colors(path, half_width, height):
    data = open(path, "rb").read()
    magic, w, h, _maxval, px = data.split(maxsplit=4)
    if magic != b"P6":
        sys.exit(f"{path}: not a binary PPM")
    w, h = int(w), int(h)
    seen = set()
    for y in range(h - height, h):
        row = y * w * 3
        for x in range(w // 2 - half_width, w // 2 + half_width):
            i = row + 3 * x
            seen.add(px[i:i + 3])
    print(len(seen))


def pointer(sock, w, h, x0, y0, x1, y1, secs):
    s = socket.socket(socket.AF_UNIX)
    s.connect(sock)
    f = s.makefile("rw")

    def cmd(**c):
        f.write(json.dumps(c) + "\n")
        f.flush()
        while True:
            r = json.loads(f.readline())
            if "return" in r or "error" in r:
                return r

    f.readline()
    cmd(execute="qmp_capabilities")
    steps = max(1, int(secs * 100))
    for i in range(steps + 1):
        x = x0 + (x1 - x0) * i // steps
        y = y0 + (y1 - y0) * i // steps
        cmd(execute="input-send-event", arguments={"events": [
            {"type": "abs", "data": {"axis": "x", "value": x * 32767 // (w - 1)}},
            {"type": "abs", "data": {"axis": "y", "value": y * 32767 // (h - 1)}}]})
        time.sleep(secs / steps)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["panels"]:
        panels(sys.stdin.read())
    elif a[:1] == ["colors"] and len(a) == 4:
        colors(a[1], int(a[2]), int(a[3]))
    elif a[:1] == ["pointer"] and len(a) == 9:
        pointer(a[1], *map(int, a[2:8]), float(a[8]))
    else:
        sys.exit("usage: see the header of tests/installer/look_vm.py")
