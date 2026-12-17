#!/bin/bash
# SPDX-License-Identifier: MIT
# Test tools/vendor-keys-check (add-brave task 3.7) against the live vendor servers:
# it passes on installer/vendor-repos/ as shipped, and fails, naming the problem, on a copy
# with the expiry window moved past a shipped key's expiry, with a shipped key file removed,
# and with a changed line in the .repo copy. Needs gpg and network.
#   tests/installer/vendor-keys-test.sh
set -uo pipefail

repo=$(cd "$(dirname "$0")/../.." && pwd)
tool="$repo/tools/vendor-keys-check"
src="$repo/installer/vendor-repos"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
pass=0 fail=0

ok() { echo "PASS: $*"; pass=$((pass + 1)); }
bad() { echo "FAIL: $*"; fail=$((fail + 1)); }

# run NAME WANT_EXIT PATTERN ARGS...: the tool exits WANT_EXIT and its output matches PATTERN.
run() {
  local name=$1 want=$2 pat=$3 out rc
  shift 3
  out=$("$tool" "$@" 2>&1)
  rc=$?
  printf '%s\n' "$out" | sed 's/^/    /'
  if [ "$rc" -ne "$want" ]; then
    bad "$name: exit $rc, wanted $want"
  elif ! grep -qE -- "$pat" <<<"$out"; then
    bad "$name: output lacks /$pat/"
  else
    ok "$name"
  fi
}

fresh() { rm -rf "$work/v"; cp -R "$src" "$work/v"; }

run "shipped folder passes" 0 '^ok brave-browser$'

# DBF1...8257 expires 2032-12-24; 3000 days from 2026-12 reach past it.
run "90-day window moved past a key's expiry" 1 \
  'FAIL brave-browser: shipped key DBF1A116C220B8C7164F98230686B78420038257 expires 2032-' \
  --days 3000

fresh
rm "$work/v/brave-browser/keys/DBF1A116C220B8C7164F98230686B78420038257.asc"
run "shipped key file removed" 1 \
  "brave-core.asc has key DBF1A116C220B8C7164F98230686B78420038257, which we don't ship" \
  --dir "$work/v"
run "removed key: repo signed by an unshipped key" 1 \
  "repomd.xml is signed by key 0686B78420038257, which we don't ship" --dir "$work/v"
run "removed key: pin without a key file" 1 \
  'pinned key DBF1A116C220B8C7164F98230686B78420038257 has no key file' --dir "$work/v"

fresh
sed -i 's/^enabled=1$/enabled=0/' "$work/v/brave-browser/brave-browser.repo"
run "changed line in the .repo copy" 1 \
  'published https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo differs' \
  --dir "$work/v"

fresh
mkdir "$work/v/unknown-vendor"
run "folder with no URLs in the tool" 1 'FAIL unknown-vendor: no published key' --dir "$work/v"

echo "vendor-keys-test: $pass pass, $fail fail"
[ "$fail" -eq 0 ]
