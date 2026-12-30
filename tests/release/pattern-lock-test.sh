#!/bin/bash
# SPDX-License-Identifier: MIT
# What tests/release/ci-vm-test.sh step 5a sees (openspec/changes/archive/2026-12-27-add-heroic task 3.1): a
# `zypper --dry-run install -t pattern varanus_heroic` with and without a lock on
# heroic-games-launcher, in a throwaway Tumbleweed container, the pattern package from a
# local plaindir repo. Checks the exit codes, that step 5a's grep names the problem, and that
# the lock is gone after `zypper rl`.
# Input: build-out/patterns/patterns-varanus-heroic-*.noarch.rpm (`tools/local-build patterns`).
# Usage: tests/release/pattern-lock-test.sh   Results: docs/research/installer-app-selection.md "Heroic"
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
rpm=$(find build-out/patterns -maxdepth 1 -name 'patterns-varanus-heroic-*.noarch.rpm' 2>/dev/null | sort | tail -1)
[ -n "$rpm" ] || { echo "no patterns-varanus-heroic RPM; run tools/local-build patterns"; exit 1; }
repo=$(mktemp -d); trap 'rm -rf "$repo"' EXIT
cp "$rpm" "$repo/"
docker run --rm --security-opt label=disable -v "$repo:/repo:ro" opensuse/tumbleweed bash -c '
fails=0
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
dry() { zypper -n in --dry-run --no-recommends --auto-agree-with-licenses -t pattern varanus_heroic > "$1" 2>&1; }
zypper -n -q ar -G -t plaindir /repo local >/dev/null && zypper -n -q ref >/dev/null 2>&1
dry /tmp/free; rc=$?
[ "$rc" = 0 ] && ok "no lock: exit 0, $(grep -E "^[0-9]+ new packages? to install" /tmp/free)" || bad "no lock: exit $rc"
zypper -n -q al heroic-games-launcher
dry /tmp/locked; rc=$?
[ "$rc" != 0 ] && ok "locked: exit $rc" || bad "locked: exit 0"
# The grep of ci-vm-test.sh step 5a.
why=$(grep -E "^- |nothing provides|not found" /tmp/locked | head -3 | tr "\n" ";")
[[ $why == *"requires '"'"'heroic-games-launcher'"'"'"* ]] && ok "step 5a names the problem: $why" \
  || { bad "step 5a grep: $why"; cat /tmp/locked; }
grep -q "remove lock" /tmp/locked && ok "zypper offers removing the lock" || bad "no lock solution offered"
zypper -n -q rl heroic-games-launcher >/dev/null
[ -z "$(zypper -n ll 2>/dev/null | grep heroic)" ] && ok "lock removed" || bad "lock left: $(zypper -n ll)"
echo "zypper $(rpm -q --qf "%{VERSION}" zypper), heroic $(zypper -n --no-refresh info heroic-games-launcher | sed -n "s/^Version *: //p")"
echo "fails: $fails"; exit "$fails"'
