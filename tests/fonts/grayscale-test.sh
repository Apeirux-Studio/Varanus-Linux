#!/bin/bash
# SPDX-License-Identifier: MIT
# add-fonts task 1.2: settings/11-varanus-grayscale.conf makes fontconfig resolve rgba none, an
# admin's /etc/fonts/local.conf and a user's ~/.config/fontconfig/fonts.conf still win, and
# lang-tagged CJK picks the region's font. docs/research/fonts.md. Needs network.
# Run from the repo root:
#   docker run --rm --security-opt label=disable -v "$PWD/tests/fonts:/t:ro" -v "$PWD/settings:/s:ro" opensuse/tumbleweed bash /t/grayscale-test.sh
set -uo pipefail
pass=0 fail=0
check() { # name expected actual
  if [[ "$2" == "$3" ]]; then echo "[$1] -> PASS ($3)"; pass=$((pass + 1))
  else echo "[$1] -> FAIL (expected $2, got $3)"; fail=$((fail + 1)); fi
}
# First value of one element in fc-match -v, which is what apps read.
first() { # element pattern
  fc-match -v "$2" 2>&1 | sed -nE "s/^\s*$1: ([^ ]+).*/\1/p" | head -n1 | sed 's/(.*//; s/"//g'
}
values() { fc-match -v "$2" 2>&1 | sed -nE "s/^\s*$1: (.*)/\1/p"; }
errors() { fc-match sans-serif 2>&1 >/dev/null | grep -c 'Fontconfig' ; }

zypper -n -q refresh >/dev/null 2>&1
zypper -n -q install fonts-config fontconfig google-noto-sans-fonts \
  google-noto-sans-jp-fonts google-noto-sans-sc-fonts >/dev/null 2>&1
rpm -q fonts-config fontconfig google-noto-sans-jp-fonts google-noto-sans-sc-fonts
confavail=/usr/share/fontconfig/conf.avail
head -n2 "$confavail/10-sub-pixel-none.conf" | sed 's/^/  stock DTD line: /' | tail -n1

echo "== baseline: stock Tumbleweed"
check "baseline rgba" 1 "$(first rgba sans-serif)"
ja_hint_before=$(values hintstyle 'sans-serif:lang=ja')
echo "  sans-serif:lang=ja hintstyle: $ja_hint_before"

echo "== with 11-varanus-grayscale.conf linked as fontconfig links its own"
install -m 0644 /s/11-varanus-grayscale.conf "$confavail/"
ln -s "../../../usr/share/fontconfig/conf.avail/11-varanus-grayscale.conf" /etc/fonts/conf.d/
check "no Fontconfig errors" 0 "$(errors)"
check "family" "Noto Sans" "$(fc-match -f '%{family[0]}' sans-serif)"
check "rgba none first" 5 "$(first rgba sans-serif)"
echo "  rgba values: $(values rgba sans-serif)"
check "hinting on" True "$(first hinting sans-serif)"
check "hintstyle slight" 1 "$(first hintstyle sans-serif)"
check "lcdfilter default" 1 "$(first lcdfilter sans-serif)"
check "antialias" True "$(first antialias sans-serif)"
check "ja family" "Noto Sans CJK JP" "$(fc-match -f '%{family[0]}' 'sans-serif:lang=ja')"
check "zh-cn family" "Noto Sans CJK SC" "$(fc-match -f '%{family[0]}' 'sans-serif:lang=zh-cn')"
check "ja rgba none" 5 "$(first rgba 'sans-serif:lang=ja')"
check "ja hintstyle as stock" "$ja_hint_before" "$(values hintstyle 'sans-serif:lang=ja')"

rgb='<?xml version="1.0"?><!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd"><fontconfig><match target="pattern"><edit name="rgba" mode="assign"><const>rgb</const></edit></match></fontconfig>'
echo "== admin: rgb in /etc/fonts/local.conf"
cp /etc/fonts/local.conf /tmp/local.conf.orig
echo "$rgb" >/etc/fonts/local.conf
check "admin rgb wins" 1 "$(first rgba sans-serif)"
cp /tmp/local.conf.orig /etc/fonts/local.conf
check "back to none" 5 "$(first rgba sans-serif)"

echo "== user: rgb in ~/.config/fontconfig/fonts.conf"
export HOME=/tmp/user; unset XDG_CONFIG_HOME
mkdir -p "$HOME/.config/fontconfig"
echo "$rgb" >"$HOME/.config/fontconfig/fonts.conf"
check "user rgb wins" 1 "$(first rgba sans-serif)"
rm "$HOME/.config/fontconfig/fonts.conf"
check "user file gone, none" 5 "$(first rgba sans-serif)"

echo "result: $pass pass, $fail fail"
[[ $fail -eq 0 ]]
