#!/bin/bash
# SPDX-License-Identifier: MIT
# add-branding task 1.7 (docs/research/branding.md "SDDM theme with links to Breeze"): an SDDM
# theme `vtest` with its own metadata.desktop and theme.conf (an orange background) and
# relative links to Breeze's QML files. Does SDDM load it, and does System Settings > Login
# Screen list it? Needs the look VM running (build-out/vm/look/: reset disk.qcow2, then
# `. build-out/vm/look/env.sh && up && wait_ssh`). Run from the repo root:
#   tests/branding/vm-sddm-theme.sh
# shellcheck disable=SC2016  # check() evals its condition, so it is quoted on purpose
set -uo pipefail
# shellcheck disable=SC1091
. build-out/vm/look/env.sh
# shellcheck disable=SC1091
. build-out/vm/look/login.sh
SHOTS=$W/shots/sddm; mkdir -p "$SHOTS"
T=/usr/share/sddm/themes/vtest
CONF=/usr/lib/sddm/sddm.conf.d/50-varanus-theme.conf
pass=0 fail=0
check() { if eval "$2"; then echo "PASS $1"; pass=$((pass + 1)); else echo "FAIL $1"; fail=$((fail + 1)); fi; }
shotpng() { shot "$1"; magick "$W/$1.ppm" "$SHOTS/$1.png"; rm -f "$W/$1.ppm"; }
color() { magick "$SHOTS/$1.png" -format "#%[hex:p{$2}]" info: | cut -c1-7; }

echo "== theme $T"
magick -size 1920x1080 xc:'#ff8000' "$W/vtest-sddm.png"
gput "$W/vtest-sddm.png"
g "set -e; mkdir -p /usr/share/vtest $T; install -m644 /root/vtest-sddm.png /usr/share/vtest/sddm.png
   cd $T; rm -f ./*
   for f in Main.qml Login.qml Background.qml KeyboardButton.qml SessionButton.qml faces; do
     ln -sfn ../breeze/\$f \$f; done
   cat > metadata.desktop <<'EOF'
[SddmGreeterTheme]
Name=VTest
Description=Breeze's login form on a test background
Author=Varanus OS
License=MIT
Type=sddm-theme
Version=0.1
MainScript=Main.qml
ConfigFile=theme.conf
Theme-Id=vtest
Theme-API=2.0
QtVersion=6
EOF
   cat > theme.conf <<'EOF'
[General]
showlogo=hidden
# Main.qml reads logo even when hidden: without it Breeze logs that it cannot assign undefined to a QUrl
logo=/usr/share/sddm/themes/breeze/default-logo.svg
showClock=true
type=image
color=#060b12
fontSize=10
background=/usr/share/vtest/sddm.png
needsFullUserModel=false
EOF
   # The copy stays out of sddm.conf.d: SDDM reads every file there, in name order.
   rm -f $CONF.orig; test -f /root/sddm-theme.conf.orig || cp $CONF /root/sddm-theme.conf.orig
   sed 's/^Current=.*/Current=vtest/' /root/sddm-theme.conf.orig > $CONF
   ls -l $T"  | sed 's/^/  /'
check "every link resolves" '[ -z "$(g "find $T -xtype l")" ]'

echo "== greeter"
g "systemctl stop display-manager; for u in \$(ls /home); do loginctl terminate-user \$u 2>/dev/null; done
   sleep 2; systemctl start display-manager"
wait_for 60 g 'pgrep -f sddm-greeter' >/dev/null; sleep 10
click 640 400 none; sleep 1
shotpng greeter
echo "  corner pixels: $(color greeter 40,760) $(color greeter 1240,40)"
# Breeze dims the background behind the form to 75 %: #FF8000 -> #BF5500
check "greeter shows the orange background" '[ "$(color greeter 40,760)" = "#BF5500" ]'
g "journalctl -b --since -1min | grep sddm-greeter | grep -iE 'vtest|qml|error'" | sed 's/^/  /'
check "no QML warning from the greeter but Breeze's own (Main.qml:241)" \
  '[ -z "$(g "journalctl -b --since -1min" | grep "themes/vtest/.*qml:" | grep -v "qml:241:")" ]'
check "greeter loaded vtest/Main.qml" \
  'g "journalctl -b --since -1min" | grep "Loading file:///usr/share/sddm/themes/vtest/Main.qml" >/dev/null'

echo "== System Settings > Login Screen (SDDM), as a new user"
g "id wsddm >/dev/null 2>&1 || useradd -m wsddm; echo wsddm:varanustest | chpasswd"
loginas wsddm
bg wsddm kcm kcmshell6 kcm_sddm; sleep 12
shotpng kcm
echo "  look in $SHOTS/kcm.png for a VTest entry"
echo "== $pass pass, $fail fail (screenshots in $SHOTS)"
[ "$fail" = 0 ]
