#!/bin/bash
# SPDX-License-Identifier: MIT
# add-branding task 1.6 (docs/research/branding.md "Wallpaper and lock screen defaults"): does
# Plasma use `[Wallpaper]` and `[kscreenlockerrc]` from the Varanus global theme's
# contents/defaults for a new user? A throwaway KDE wallpaper package `VTest` (magenta) and a
# lock screen image (green) make the result plain in the screenshots.
# Needs the look VM running on a fresh overlay (build-out/vm/look/: reset disk.qcow2, then
# `. build-out/vm/look/env.sh && up && wait_ssh`). Run from the repo root:
#   tests/branding/vm-wallpaper-defaults.sh               CASE=lnf (default): both in the theme's defaults
#   CASE=vendor tests/branding/vm-wallpaper-defaults.sh   lock screen in /usr/etc/xdg/kscreenlockerrc
# shellcheck disable=SC2016  # check() evals its condition, so it is quoted on purpose
set -uo pipefail
# shellcheck disable=SC1091
. build-out/vm/look/env.sh
# shellcheck disable=SC1091
. build-out/vm/look/login.sh
CASE=${CASE:-lnf}
SHOTS=$W/shots/wallpaper; mkdir -p "$SHOTS"
LNF=/usr/share/plasma/look-and-feel/io.github.nwyfre.varanus.desktop/contents
pass=0 fail=0
check() { if eval "$2"; then echo "PASS $1"; pass=$((pass + 1)); else echo "FAIL $1"; fail=$((fail + 1)); fi; }
# color NAME: the center pixel of a screenshot as #RRGGBB
shotpng() { shot "$1"; magick "$W/$1.ppm" "$SHOTS/$1.png"; rm -f "$W/$1.ppm"; }
color() { magick "$SHOTS/$1.png" -format '#%[hex:p{640,600}]' info: | cut -c1-7; }

echo "== throwaway wallpaper package VTest and lock image"
magick -size 1920x1080 xc:'#ff00ff' "$W/vtest-1920x1080.png"
magick -size 1280x800 xc:'#ff00ff' "$W/vtest-1280x800.png"
magick -size 1280x800 xc:'#00c000' "$W/vtest-lock.png"
gput "$W/vtest-1920x1080.png" "$W/vtest-1280x800.png" "$W/vtest-lock.png"
g "set -e; d=/usr/share/wallpapers/VTest; mkdir -p \$d/contents/images /usr/share/vtest
   install -m644 /root/vtest-1920x1080.png \$d/contents/images/1920x1080.png
   install -m644 /root/vtest-1280x800.png \$d/contents/images/1280x800.png
   install -m644 /root/vtest-lock.png /usr/share/vtest/lock.png
   printf '%s\n' '{\"KPlugin\": {\"Id\": \"VTest\", \"Name\": \"VTest\", \"License\": \"MIT\",' \
     ' \"Authors\": [{\"Name\": \"Varanus OS\"}]}}' > \$d/metadata.json
   test -f $LNF/defaults.orig || cp $LNF/defaults $LNF/defaults.orig
   cp $LNF/defaults.orig $LNF/defaults
"

echo "== [Wallpaper] in the global theme's defaults"
g "cat >> $LNF/defaults <<'EOF'

[Wallpaper]
Image=VTest
EOF
rm -f /usr/etc/xdg/kscreenlockerrc"
LOCK='[Greeter][Wallpaper][org.kde.image][General]
Image=file:///usr/share/vtest/lock.png'
if [ "$CASE" = lnf ]; then
  echo "== lock screen in the global theme's defaults"
  g "printf '\n[kscreenlockerrc]%s\n' \"$LOCK\" >> $LNF/defaults"
  want_lock='#FF00FF'  # libklookandfeel copies no kscreenlockerrc: the lock screen shows the wallpaper
else
  echo "== lock screen in /usr/etc/xdg/kscreenlockerrc"
  g "printf '%s\n' \"$LOCK\" > /usr/etc/xdg/kscreenlockerrc"
  want_lock='#00C000'
fi

u=w$CASE
g "id $u >/dev/null 2>&1 && userdel -r $u 2>/dev/null; useradd -m $u; echo $u:varanustest | chpasswd"
loginas "$u"
shotpng "$CASE-desktop"
echo "  desktop center: $(color "$CASE-desktop")"
echo "  appletsrc wallpaper:"
g "grep -A3 -E '^\[Containments\]\[[0-9]+\]\[Wallpaper\]' /home/$u/.config/plasma-org.kde.plasma.desktop-appletsrc; grep -h -A2 Wallpaper /home/$u/.config/plasma-org.kde.plasma.desktop-appletsrc | grep -E '^(Image|wallpaperplugin)'" | sed 's/^/    /'
echo "  kdedefaults files: $(g "ls /home/$u/.config/kdedefaults/ | tr '\n' ' '")"
g "cat /home/$u/.config/kdedefaults/kscreenlockerrc 2>/dev/null" | sed 's/^/    /'
check "$CASE: desktop shows VTest (magenta)" '[ "$(color "$CASE-desktop")" = "#FF00FF" ]'

g "loginctl lock-session \$(loginctl list-sessions --no-legend | awk '\$3==\"$u\"{print \$1; exit}')"
sleep 6; click 640 400 none; sleep 2
shotpng "$CASE-lock"
echo "  lock screen center: $(color "$CASE-lock")"
check "$CASE: lock screen center is $want_lock" '[ "$(color "$CASE-lock")" = "$want_lock" ]'
echo "== $pass pass, $fail fail (screenshots in $SHOTS)"
[ "$fail" = 0 ]
