#!/bin/bash
# SPDX-License-Identifier: MIT
# Upgrade path (openspec/changes/archive/2026-12-29-add-hwcaps-tool task 5.1; spec optimized-libraries "Copies
# already installed stay installed"): varanus-base 0.9.1 from :Release with the copies its
# conditional Requires bring, then `zypper dup` to the local varanus-base without them and
# varanus-update. Every copy installed before must still be installed. Also prints what
# `zypper packages --unneeded` says about the copies (design.md Risks). Run from the repo
# root after tools/local-build base and update:
#   docker run --rm --security-opt label=disable -v "$PWD/build-out:/rpms:ro" \
#     -v "$PWD/tests/varanus-update:/t:ro" opensuse/tumbleweed bash /t/upgrade-test.sh
# The image already sets solver.onlyRequires, as Varanus does.
set -uo pipefail
fail=0
res() { echo "[$1] -> $2"; [[ $2 == "$3" ]] || { echo "  FAIL: want $3"; fail=1; }; }
copies() { rpm -qa --qf '%{NAME}\n' | grep -E -- '-x86-64-v[0-9]$' | sort; }
rel=https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Release/x86_64_v3/

zypper -n -q ref >/dev/null
{ zypper -n -q ar -G "$rel" release >/dev/null && zypper -n -q ref release >/dev/null; } ||
  { echo "FAIL: add :Release"; exit 1; }
# The one-time switch to varanus-release (Conflicts only, so --force-resolution), then the
# old varanus-base, as on a system installed before this change.
zypper -n -q in -y --force-resolution varanus-release >/dev/null ||
  { echo "FAIL: switch to varanus-release"; exit 1; }
zypper -n -q in -y 'varanus-base = 0.9.1' >/dev/null || { echo "FAIL: install varanus-base 0.9.1"; exit 1; }
# The service varanus-repos adds would ask for our key; :Release is already here as "release".
zypper -n -q mr -d varanus:release >/dev/null 2>&1
res "old: varanus-base" "$(rpm -q --qf '%{VERSION}' varanus-base)" "0.9.1"
copies > before
res "old: copies installed (some)" "$([[ -s before ]] && echo yes)" "yes"
echo "  $(wc -l < before) copies: $(xargs < before)"

# The new varanus-base and varanus-update as a local repo above :Release, then dup.
zypper -n -q ar -G -p 90 -t plaindir /rpms/base local-base >/dev/null
zypper -n -q ar -G -p 90 -t plaindir /rpms/update local-update >/dev/null
zypper -n -q ref >/dev/null
zypper -n dup -y --allow-vendor-change > dup.out 2>&1; rc=$?
res "dup: exit" "$rc" "0"; [[ $rc -eq 0 ]] || tail -20 dup.out
res "new: varanus-base" "$(rpm -q --qf '%{VERSION}' varanus-base)" "0.10.0"
res "new: varanus-update installed" "$(rpm -q varanus-update >/dev/null && echo yes)" "yes"
copies > after
gone=$(comm -23 before after | xargs)
res "copies removed by dup${gone:+: $gone}" "$gone" ""
res "copies after" "$(wc -l < after)" "$(wc -l < before)"

# What zypper thinks of them now (recorded in docs/research/hwcaps.md, not judged here).
unneeded=$(zypper -n -q packages --unneeded | awk -F'|' 'NR>2{gsub(/ /,"",$3); print $3}' | sort -u)
echo "[unneeded copies] -> $(comm -12 after <(echo "$unneeded") | wc -l) of $(wc -l < after)"
echo "[unneeded, other] -> $(comm -13 after <(echo "$unneeded") | xargs)"
# Does installing an installed copy again clear the mark? Plain, then forced.
isun() { if grep -q "| $1 *|" <<<"$(zypper -n -q packages --unneeded)"; then echo unneeded; else echo needed; fi; }
a=$(sed -n 1p after); b=$(sed -n 2p after)
zypper -n -q in "$a" >/dev/null 2>&1
echo "[zypper in, already installed: $a] -> $(isun "$a")"
zypper -n -q in -f "$b" >/dev/null 2>&1
echo "[zypper in -f: $b] -> $(isun "$b")"
echo "[upgrade test] -> $([[ $fail -eq 0 ]] && echo PASS || echo FAIL)"
exit "$fail"
