#!/bin/bash
# SPDX-License-Identifier: MIT
# Which fonts a Tumbleweed system gets per language with Recommends off, as on Varanus:
# English (nothing added) and, through `zypper addlocale`, Japanese, Simplified Chinese and
# Arabic (locale Supplements). docs/research/fonts.md. Needs network. Run from the repo root:
#   docker run --rm --security-opt label=disable -v "$PWD/tests/fonts:/t:ro" opensuse/tumbleweed bash /t/locale-test.sh
set -uo pipefail
fail=0
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called through check
not() { ! "$@"; }
# fc-list prints one line per font file that covers the language; empty = boxes.
covers() { [ -n "$(fc-list ":lang=$1" family 2>/dev/null)" ]; }

conf=$(cat /usr/etc/zypp/zypp.conf.d/*.conf /etc/zypp/zypp.conf.d/*.conf 2>/dev/null)
check "the image has Recommends off (solver.onlyRequires)" grep -Eq '^solver\.onlyRequires *= *true' <<<"$conf"
zypper -n -q refresh >/dev/null 2>&1
# What every Varanus desktop has today: fontconfig and Noto Sans (varanus-desktop-kde).
zypper -n -q install fontconfig google-noto-sans-fonts >/dev/null 2>&1

echo "== English only"
for l in en ja zh-cn ko ar he hi th; do
  if covers "$l"; then echo "  $l: covered"; else echo "  $l: no font"; fi
done
check "English is covered" covers en
check "no Japanese font without the locale" not covers ja
check "no Arabic font without the locale" not covers ar

for loc in ja zh_CN ar; do
  echo "== zypper addlocale $loc"
  before=$(rpm -qa --qf '%{NAME}\n' | sort)
  zypper -n addlocale "$loc" >/tmp/addlocale.log 2>&1
  echo "  zypper exit $?"
  after=$(rpm -qa --qf '%{NAME}\n' | sort)
  new=$(comm -13 <(echo "$before") <(echo "$after"))
  echo "  $(wc -l <<<"$new") new packages; fonts among them:"
  grep -i font <<<"$new" | sed 's/^/    /'
done
check "addlocale ja installs Noto Sans CJK JP" rpm -q google-noto-sans-jp-fonts
check "addlocale zh_CN installs Noto Sans CJK SC" rpm -q google-noto-sans-sc-fonts
check "Japanese is covered after addlocale ja" covers ja
if covers ar; then echo "  ar: covered after addlocale ar"; else echo "  ar: still no font after addlocale ar"; fi

exit $fail
