#!/usr/bin/python3
# SPDX-License-Identifier: MIT
# Helpers for the desktop look checks of tests/installer/look-check.sh (openspec add-kde-look).
#   look_vm.py panels < plasma-org.kde.plasma.desktop-appletsrc
#       one line per panel: "<edge>: <widget> <widget> ...", in the panel's order, then
#       "launchers: <desktop file> ..." for each task manager with a launchers key (none for
#       "launchers: "), "icon: <widget> <icon>" for each widget with an icon key (the launcher's
#       button), and "desktop: <plugin>" for each desktop (a containment with an activity)
#   look_vm.py pills <file.ppm>
#       the top bar's pills: "row <y>", the first row from the top with a teal line of 10 px or
#       more (the pills' top border), then "pill <x0> <x1>" for each such line on it, and
#       "center <px>" for the one across the screen's middle: how far its middle is from the
#       screen's (negative: left). The line leaves out the rounded corners, so its middle is
#       the pill's middle.
#   look_vm.py colors <file.ppm> <half-width> <height>
#       how many colors the box at the bottom center has (2*half-width by height pixels)
#   look_vm.py frame <file.ppm>
#       a boot screenshot's class (splash: half the screen or more is the splash navy #060b12;
#       dark: 90% or more black; else other), the navy share, and the pixels of the splash's
#       password field fill (#1a2836) in the band from 70% to 95% of the height
#   look_vm.py pointer <qmp.sock> <width> <height> <x0> <y0> <x1> <y1> <seconds>
#       moves the absolute pointer (a USB tablet) from x0,y0 to x1,y1 in pixels, smoothly
#   look_vm.py click <qmp.sock> <width> <height> <x> <y>
#       moves the absolute pointer to x,y and clicks the left button there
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
        if len(g) == 2 and g[0] == "Containments" and keys.get("activityId"):
            print(f"desktop: {keys.get('plugin', '?')}")
        if len(g) != 2 or g[0] != "Containments" or keys.get("plugin") != "org.kde.panel":
            continue
        order = groups.get(g + ("General",), {}).get("AppletOrder", "")
        ids = [i for i in order.split(";") if i]
        names = [groups.get(g + ("Applets", i), {}).get("plugin", "?") for i in ids]
        print(f"{EDGES.get(keys.get('location'), keys.get('location'))}: {' '.join(names)}")
        icons = []
        for i in ids:
            conf = groups.get(g + ("Applets", i, "Configuration", "General"), {})
            if "launchers" in conf:
                pins = [p.removeprefix("applications:") for p in conf["launchers"].split(",") if p]
                print(f"launchers: {' '.join(pins)}")
            if "icon" in conf:
                icons.append(f"icon: {groups.get(g + ('Applets', i), {}).get('plugin', '?')} {conf['icon']}")
        # After the launchers line, which look-check.sh reads as the line after the panel's.
        for line in icons:
            print(line)


def ppm(path):
    data = open(path, "rb").read()
    magic, w, h, _maxval, px = data.split(maxsplit=4)
    if magic != b"P6":
        sys.exit(f"{path}: not a binary PPM")
    return int(w), int(h), px


def pills(path):
    w, _h, px = ppm(path)
    for y in range(40):
        row = px[y * w * 3:(y + 1) * w * 3]
        # Panel Colorizer's border, palette teal #12a4bc, and its antialiased shades.
        teal = [row[3 * x] < 80 and row[3 * x + 1] > 120 and row[3 * x + 2] > 140 for x in range(w)]
        runs, start = [], None
        for x in range(w + 1):
            if x < w and teal[x]:
                start = x if start is None else start
            elif start is not None:
                if x - start >= 10:
                    runs.append((start, x - 1))
                start = None
        if runs:
            print(f"row {y}")
            for a, b in runs:
                print(f"pill {a} {b}")
            for a, b in runs:
                if a <= w / 2 <= b:
                    print(f"center {(a + b) / 2 - (w - 1) / 2:.1f}")
            return


def colors(path, half_width, height):
    w, h, px = ppm(path)
    seen = set()
    for y in range(h - height, h):
        row = y * w * 3
        for x in range(w // 2 - half_width, w // 2 + half_width):
            i = row + 3 * x
            seen.add(px[i:i + 3])
    print(len(seen))


def frame(path):
    w, h, px = ppm(path)
    # bytes.count is fast at 4K; a misaligned match is possible but rare for these colors.
    navy = px.count(b"\x06\x0b\x12") / (w * h)
    black = px.count(b"\x00\x00\x00") / (w * h)
    band = px[int(h * 0.70) * w * 3:int(h * 0.95) * w * 3]
    cls = "splash" if navy >= 0.5 else "dark" if black >= 0.9 else "other"
    print(f"{cls} {navy:.2f} {band.count(bytes.fromhex('1a2836'))}")


def qmp(sock):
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
    return cmd


def pointer(sock, w, h, x0, y0, x1, y1, secs):
    cmd = qmp(sock)
    steps = max(1, int(secs * 100))
    for i in range(steps + 1):
        x = x0 + (x1 - x0) * i // steps
        y = y0 + (y1 - y0) * i // steps
        cmd(execute="input-send-event", arguments={"events": [
            {"type": "abs", "data": {"axis": "x", "value": x * 32767 // (w - 1)}},
            {"type": "abs", "data": {"axis": "y", "value": y * 32767 // (h - 1)}}]})
        time.sleep(secs / steps)


def click(sock, w, h, x, y):
    pointer(sock, w, h, x, y, x, y, 0.2)
    cmd = qmp(sock)
    for down in (True, False):
        cmd(execute="input-send-event", arguments={"events": [
            {"type": "btn", "data": {"down": down, "button": "left"}}]})
        time.sleep(0.1)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[:1] == ["panels"]:
        panels(sys.stdin.read())
    elif a[:1] == ["pills"] and len(a) == 2:
        pills(a[1])
    elif a[:1] == ["colors"] and len(a) == 4:
        colors(a[1], int(a[2]), int(a[3]))
    elif a[:1] == ["frame"] and len(a) == 2:
        frame(a[1])
    elif a[:1] == ["pointer"] and len(a) == 9:
        pointer(a[1], *map(int, a[2:8]), float(a[8]))
    elif a[:1] == ["click"] and len(a) == 6:
        click(a[1], *map(int, a[2:6]))
    else:
        sys.exit("usage: see the header of tests/installer/look_vm.py")
