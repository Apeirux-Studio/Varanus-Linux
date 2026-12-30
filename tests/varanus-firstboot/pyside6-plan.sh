#!/bin/bash
# SPDX-License-Identifier: MIT
# What does python313-pyside6 add to a Varanus KDE install (Recommends off), is there a smaller
# package for Qt Widgets only, and what do the alternatives (PyQt6, C++ Qt Widgets) add?
# (design add-first-boot-helper D1)
# Run: docker run --rm --security-opt label=disable -v "$PWD/tests/varanus-firstboot:/t:ro" opensuse/tumbleweed bash /t/pyside6-plan.sh
# Results: docs/research/packman.md "PySide6 on a KDE install". Takes minutes (about 1500 packages).
set -u
CORE=https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Core/x86_64_v3/
printf '[main]\nsolver.onlyRequires = true\n' > /etc/zypp/zypp.conf.d/50-varanus.conf
zypper -n -q ar "$CORE" varanus-core >/dev/null
zypper -n -q --gpg-auto-import-keys ref >/dev/null 2>&1
zypper -n -q in varanus-desktop-kde >/dev/null 2>&1 || { echo "!! varanus-desktop-kde install failed"; exit 1; }
echo "== base: $(rpm -q varanus-desktop-kde), $(rpm -qa | wc -l) packages"

# Dry run: new packages and the size zypper reports for installing <pkgs...>.
plan() {
  local out new; out=$(zypper -n in -D "$@" 2>&1)
  new=$(awk '/NEW package/{f=1; next} /^$/{f=0} f' <<<"$out" | tr -s ' \n' ' ')
  # Sum of the repo's "Installed Size" of the new packages (the dry run prints no total).
  local mib=0
  # shellcheck disable=SC2086
  [ -n "${new// }" ] && mib=$(zypper -n info $new 2>/dev/null | awk -F': ' '/^Installed Size/ {
      split($2, a, " "); m = a[2] == "GiB" ? 1024 : a[2] == "MiB" ? 1 : a[2] == "KiB" ? 1/1024 : 1/1048576
      s += a[1] * m } END { printf "%.1f", s }')
  echo "[plan $*] $(wc -w <<<"$new") new packages, ${mib} MiB installed"
  echo "   new: $new"
}
plan python313-PyQt6
plan libQt6Widgets6  # what a C++ Qt Widgets program needs at run time
plan python313-pyside6

# Installed size of package names on stdin, from the repo metadata (MiB).
size() { xargs -r rpm -q --qf '%{SIZE}\n' 2>/dev/null | awk '{s+=$1} END {printf "%.1f MiB", s/1048576}'; }
before=$(rpm -qa --qf '%{NAME}\n' | sort)
zypper -n -q in python313-pyside6 >/dev/null 2>&1 || { echo "!! pyside6 install failed"; exit 1; }
new=$(comm -13 <(echo "$before") <(rpm -qa --qf '%{NAME}\n' | sort))
echo "[new packages] $(wc -l <<<"$new"), $(size <<<"$new") installed"
while read -r p; do rpm -q --qf '   %{SIZE} %{NAME}\n' "$p"; done <<<"$new" | sort -rn |
  awk '{printf "   %7.1f MiB %s\n", $1/1048576, $2}'
for p in libclang-cpp23 libclang13 iio-sensor-proxy libpcsclite1 libassimp6; do
  echo "[why $p] $(rpm -q --whatrequires "$(rpm -q --provides "$p" | grep -m1 'lib.*\.so' | awk '{print $1}')" --qf '%{NAME} ' 2>/dev/null; rpm -q --whatrequires "$p" --qf '%{NAME} ' 2>/dev/null)"
done
echo "[Qt modules pulled in] $(grep -E '^(libQt6|qt6-)' <<<"$new" | tr '\n' ' ')"
echo "[pyside6 packages in Tumbleweed] $(zypper -n -q se 'python313-pyside6*' 2>/dev/null | awk -F'|' 'NR>2{gsub(/ /,"",$2); printf "%s ", $2}')"
# Does a Widgets-only import work with what the package needs (no display)?
echo "[import] $(QT_QPA_PLATFORM=offscreen python3.13 -c 'from PySide6.QtWidgets import QApplication; a=QApplication([]); print("QtWidgets ok")' 2>&1 | tail -1)"
