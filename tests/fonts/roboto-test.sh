#!/bin/bash
# SPDX-License-Identifier: MIT
# Which font sans-serif resolves to once google-roboto-fonts (required by nodejs-electron, so
# by Heroic) sits next to google-noto-sans-fonts, and whether settings/59-varanus-sans.conf
# keeps Noto Sans. Run in a throwaway container from the repo root:
#   docker run --rm --security-opt label=disable -v "$PWD/tests/fonts:/t:ro" -v "$PWD/settings:/s:ro" opensuse/tumbleweed bash /t/roboto-test.sh
# Cases: fontconfig alone; with fonts-config (xorg-x11-fonts-core requires it on Varanus),
# whose 60-family-prefer.conf lists Roboto first for sans-serif; then our file on top.
set -uo pipefail
fails=0
first() { fc-match -f '%{family[0]}' "$1"; }
check() {   # $1 case, $2 pattern, $3 expected family
  local got; got=$(first "$2")
  if [ "$got" = "$3" ]; then echo "[$1] $2 -> $got: PASS"; else echo "[$1] $2 -> $got (want $3): FAIL"; fails=$((fails + 1)); fi
}
langs() {   # $1 case: per-language picks the system-fonts spec relies on
  check "$1" "sans-serif:lang=ja" "Noto Sans CJK JP"
  check "$1" "sans-serif:lang=zh-cn" "Noto Sans CJK SC"
  check "$1" "sans-serif:lang=ar" "Noto Sans Arabic"
  check "$1" "sans-serif:lang=hi" "Noto Sans Devanagari"
}
zypper -q -n in fontconfig google-noto-sans-fonts google-roboto-fonts google-noto-sans-jp-fonts \
  google-noto-sans-sc-fonts google-noto-sans-arabic-fonts google-noto-sans-devanagari-fonts >/dev/null || exit 1
check "fontconfig only" sans-serif "Noto Sans"
zypper -q -n in fonts-config >/dev/null || exit 1
echo "[fonts-config] $(rpm -q fonts-config); sans-serif prefer list starts:" \
  "$(grep -A3 '<family>sans-serif</family>' /etc/fonts/conf.d/60-family-prefer.conf | grep -m2 -o 'Roboto\|Arial' | tr '\n' ' ')"
check "fonts-config" sans-serif "Roboto"
langs "fonts-config"
# As varanus-settings installs it: conf.avail file, linked from conf.d.
install -Dpm 0644 /s/59-varanus-sans.conf /usr/share/fontconfig/conf.avail/59-varanus-sans.conf
ln -s ../../../usr/share/fontconfig/conf.avail/59-varanus-sans.conf /etc/fonts/conf.d/59-varanus-sans.conf
check "fonts-config + varanus" sans-serif "Noto Sans"
check "fonts-config + varanus" "sans-serif:lang=en" "Noto Sans"
check "fonts-config + varanus" Roboto "Roboto"
langs "fonts-config + varanus"
echo "fails: $fails"
[ "$fails" = 0 ]
