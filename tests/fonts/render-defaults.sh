#!/bin/bash
# SPDX-License-Identifier: MIT
# Tumbleweed's font rendering defaults: what fonts-config writes from its sysconfig template
# and what fontconfig then resolves for sans-serif. docs/research/fonts.md. Needs network.
# Run from the repo root:
#   docker run --rm --security-opt label=disable -v "$PWD/tests/fonts:/t:ro" opensuse/tumbleweed bash /t/render-defaults.sh
set -uo pipefail
zypper -n -q refresh >/dev/null 2>&1
zypper -n -q install fonts-config fontconfig google-noto-sans-fonts >/dev/null 2>&1
rpm -q fonts-config fontconfig
echo "== /etc/sysconfig/fonts-config (filled from fonts-config's template)"
grep -vE '^\s*(#|$)' /etc/sysconfig/fonts-config
echo "== fonts-config's files in /etc/fonts/conf.d"
rpm -ql fonts-config | grep '^/etc/fonts/conf.d/' | sed 's/^/  /'
echo "== /etc/fonts/conf.d/10-rendering-options.conf (generated)"
cat /etc/fonts/conf.d/10-rendering-options.conf
echo "== resolved for sans-serif (first value wins)"
fc-match -v sans-serif | grep -E '^\s*(family|antialias|hinting|hintstyle|autohint|rgba|lcdfilter|embeddedbitmap):'
echo "== /etc/fonts/conf.d load order (name order; 55-local and 56-user must come after every 1x file)"
shopt -s nullglob
confd=(/etc/fonts/conf.d/*)
printf '  %s\n' "${confd[@]##*/}"
ones=(/etc/fonts/conf.d/1[0-9]-*); fives=(/etc/fonts/conf.d/5[56]-*)
last1x=${ones[-1]##*/}; first5x=${fives[0]##*/}
echo "[order] last 1x file=$last1x, first of 55/56=$first5x -> $( [[ "$last1x" < "$first5x" ]] && echo 'user and admin load after 1x' || echo 'NOT after 1x')"
echo "== 55-local and 56-user: what they are (55-local is /etc/fonts/local.conf; 56-user includes the user's files)"
for f in 55-local.conf 56-user.conf; do echo "  $f -> $(readlink "/etc/fonts/conf.d/$f")"; done
grep -hoE '<include[^>]*>[^<]+</include>' /etc/fonts/conf.d/56-user.conf | sed 's/^/  /'
echo "== how fontconfig links its own snippets (the form 11-varanus-grayscale.conf follows)"
echo "  10-sub-pixel-none.conf -> $(readlink /etc/fonts/conf.d/10-sub-pixel-none.conf)"
echo "== does libfontconfig1 require fontconfig? (design.md D1 condition)"
reqs=$(rpm -q --requires libfontconfig1)
printf '  %s\n' "${reqs//$'\n'/$'\n'  }"
if grep -qE '^fontconfig( |$)' <<<"$reqs"; then
  echo "[libfontconfig1 requires fontconfig] -> yes"
else
  echo "[libfontconfig1 requires fontconfig] -> no"
fi
