#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test the KDE edition's extra Plasma widgets in a throwaway Tumbleweed container,
# Requires only (the image sets solver.onlyRequires, as Varanus does). For each widget:
# every QML module it imports is installed (qt6qmlimport() provided, its qmldir on disk),
# its plugin libraries resolve, and the plasmoid is where Plasma looks for it.
# openspec/changes/add-window-applets (tasks 1.3, 2.2). Run from the repo root after
# tools/local-build for cpu-check, applet-window-buttons6 and plasma6-window-title-applet:
#   docker run --rm --security-opt label=disable -v "$PWD/build-out:/rpms:ro" \
#     -v "$PWD/tests/desktop-kde-widgets:/t:ro" opensuse/tumbleweed bash /t/install-test.sh
# A widget whose RPM isn't built is skipped with a note.
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null 2>&1; }
# shellcheck disable=SC2329  # called indirectly via check
not() { ! "$@"; }

qmldir=/usr/lib64/qt6/qml
plasmoids=/usr/share/plasma/plasmoids
# package -> plasmoid ID
declare -A widgets=(
  [applet-window-buttons6]=org.kde.windowbuttons
  [plasma6-window-title-applet]=org.kde.windowtitle
)
rpms=()
for p in "${!widgets[@]}"; do
  f=$(compgen -G "/rpms/$p/$p-[0-9]*.rpm" | grep -v '\.src\.rpm$' | head -1)
  if [ -n "$f" ]; then rpms+=("$f"); else echo "SKIP: $p (no RPM in build-out/$p)"; unset "widgets[$p]"; fi
done
[ ${#rpms[@]} -gt 0 ] || { echo "FAIL: no widget RPMs"; exit 1; }

zypper -n -q ref >/dev/null
zypper -n -q --no-gpg-checks in --no-recommends /rpms/cpu-check/varanus-cpu-check-[0-9]*.noarch.rpm \
  "${rpms[@]}" >/dev/null || { echo "FAIL: install"; exit 1; }
echo "PASS: installed $(rpm -q "${!widgets[@]}" | tr '\n' ' ')"

# imports_ok <package>: every qt6qmlimport() it requires is provided and has a qmldir.
# "QtQuick.2 >= 7" is module QtQuick, version 2.7: drop the trailing number segment.
# shellcheck disable=SC2329  # called indirectly via check
imports_ok() {
  local p=$1 ok=0 req mod
  while read -r req; do
    mod=${req#qt6qmlimport(}; mod=${mod%%)*}
    rpm -q --whatprovides "qt6qmlimport($mod)" >/dev/null 2>&1 || { echo "  not provided: $req"; ok=1; }
    [[ $mod =~ \.[0-9]+$ ]] && mod=${mod%.*}
    [ -f "$qmldir/${mod//.//}/qmldir" ] || { echo "  no qmldir: $mod"; ok=1; }
  done < <(rpm -q --requires "$p" | grep '^qt6qmlimport(')
  return "$ok"
}
# libs_ok <package>: no "not found" in ldd of its shared objects.
# shellcheck disable=SC2329  # called indirectly via check
libs_ok() {
  local p=$1 so missing=0
  while read -r so; do
    if grep -q 'not found' < <(ldd "$so"); then echo "  unresolved: $so"; missing=1; fi
  done < <(rpm -ql "$p" | grep '\.so$')
  return "$missing"
}
# shellcheck disable=SC2329  # called indirectly via check
id_ok() { grep -q "\"Id\": \"$2\"" "$plasmoids/$2/metadata.json"; }

for p in "${!widgets[@]}"; do
  id=${widgets[$p]}
  check "$p: plasmoid $id in $plasmoids" id_ok "$p" "$id"
  n=$(grep -c '^qt6qmlimport(' < <(rpm -q --requires "$p"))
  check "$p: requires its QML imports ($n)" test "$n" -gt 0
  check "$p: every imported QML module installed" imports_ok "$p"
  check "$p: plugin libraries resolve" libs_ok "$p"
done
if [ -n "${widgets[applet-window-buttons6]:-}" ]; then
  check "applet-window-buttons6: QML plugin org.kde.appletdecoration" \
    test -f "$qmldir/org/kde/appletdecoration/qmldir"
fi
if [ -n "${widgets[plasma6-window-title-applet]:-}" ]; then
  # Plasma 6.6 removed this module; the widget doesn't load with the import (PR #41).
  check "plasma6-window-title-applet: no org.kde.plasma.private.appmenu import" \
    not grep -rq 'org.kde.plasma.private.appmenu' "$plasmoids/org.kde.windowtitle"
fi
exit $fail
