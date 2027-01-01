#!/bin/bash
# SPDX-License-Identifier: MIT
# Test tools/vendor-keys-check (add-brave task 3.7, add-first-boot-helper task 2.2) against
# the live vendor servers: it passes on installer/vendor-repos/ and firstboot/vendor-repos/
# as shipped, and fails, naming the problem, with the expiry window moved past a shipped
# key's expiry, with a shipped key file removed (Brave's, NVIDIA's), and with a changed line
# in the .repo copy. Also our own OBS key, which varanus-repos ships (add-release-package
# task 4.4): it passes as shipped, and fails with the window past its expiry, under a name rpm
# wouldn't give it, and with another key in its place. Needs gpg and network.
# Brave's Tumbleweed dependencies (retry-vendor-install task 2.2): the shipped marker in
# patterns/patterns-varanus.spec passes (live, in the first case), and offline cases fail
# when the newest brave-browser names a package the marker lacks.
# A vendor key the vendor hasn't renewed is a warning (exit 3) until --fail-days (30) before
# it expires; our OBS key fails at --days. Packman's key expires 2027-03-31: the shipped
# cases accept exit 3 from 2026-12-31, and fail from 2027-03-01 until Packman extends the
# key and firstboot/vendor-repos/packman/ has the refreshed key file.
#   tests/installer/vendor-keys-test.sh
set -uo pipefail

repo=$(cd "$(dirname "$0")/../.." && pwd)
tool="$repo/tools/vendor-keys-check"
src="$repo/installer/vendor-repos"
fbsrc="$repo/firstboot/vendor-repos"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
pass=0 fail=0

ok() { echo "PASS: $*"; pass=$((pass + 1)); }
bad() { echo "FAIL: $*"; fail=$((fail + 1)); }

# run NAME WANT_EXIT PATTERN ARGS...: the tool exits WANT_EXIT (one code, or codes as a|b) and
# its output matches PATTERN.
run() {
  local name=$1 want=$2 pat=$3 out rc
  shift 3
  out=$("$tool" "$@" 2>&1)
  rc=$?
  printf '%s\n' "$out" | sed 's/^/    /'
  if ! [[ $rc =~ ^($want)$ ]]; then
    bad "$name: exit $rc, wanted $want"
  elif ! grep -qE -- "$pat" <<<"$out"; then
    bad "$name: output lacks /$pat/"
  else
    ok "$name"
  fi
}

fresh() { rm -rf "$work/v"; cp -R "$src" "$work/v"; }

run "shipped folders pass: brave-browser" "0|3" '^ok brave-browser$'
run "shipped folders pass: packman" "0|3" '^ok packman$'
run "shipped folders pass: nvidia" "0|3" '^ok nvidia$'
run "our OBS key passes: varanus-repos" "0|3" '^ok varanus-repos$'

# Packman's F887...1AFB expires 2027-03-31, within 120 days of 2026-12-22. Packman's copy
# has the same expiry: a warning while outside --fail-days, a failure inside it.
run "120-day window: Packman's unrenewed key warns" 3 \
  "WARN packman: shipped key F8875B880D518B6B8C530D1345A1D0671ABD1AFB expires 2027-03-31 \\(within 120 days\\); the vendor hasn't renewed it yet, so this fails from 2027-03-31 \\(0 days before\\)" \
  --days 120 --fail-days 0
run "120-day window: Packman's key inside --fail-days fails" 1 \
  '^FAIL packman: shipped key F8875B880D518B6B8C530D1345A1D0671ABD1AFB expires 2027-03-31 \(within 120 days\)$' \
  --days 120 --fail-days 120

# DBF1...8257 expires 2032-12-24; 3000 days from 2026-12 reach past it.
run "90-day window moved past a key's expiry" 1 \
  'FAIL brave-browser: shipped key DBF1A116C220B8C7164F98230686B78420038257 expires 2032-' \
  --days 3000 --fail-days 3000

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

rm -rf "$work/fb"
cp -R "$fbsrc" "$work/fb"
rm "$work/fb/nvidia/keys/2FB03195DECD49492BD1C17AB1D0D788DB27FD5A.asc"
run "NVIDIA key file removed: vendor key not shipped" 1 \
  "repomd.xml.key has key 2FB03195DECD49492BD1C17AB1D0D788DB27FD5A, which we don't ship" \
  --dir "$work/fb"
run "NVIDIA key file removed: repo signed by an unshipped key" 1 \
  "FAIL nvidia: repomd.xml is signed by key B1D0D788DB27FD5A, which we don't ship" \
  --dir "$work/fb"
run "NVIDIA key file removed: pin without a key file" 1 \
  'FAIL nvidia: pinned key 2FB03195DECD49492BD1C17AB1D0D788DB27FD5A has no key file' \
  --dir "$work/fb"

# Our OBS key 0D98...0948 expires 2029-02-10; 3000 days reach past it. --fail-days (default
# 30) doesn't apply to it: it fails at --days.
run "90-day window moved past our OBS key's expiry" 1 \
  'FAIL varanus-repos: shipped key 0D985E0046888A1368D57B7092F2ED99017F0948 expires 2029-02-10' \
  --days 3000

own="$repo/repos/gpg-pubkey-017f0948-6b11fde0.asc"
cp "$own" "$work/gpg-pubkey-017f0948-00000000.asc"
run "our OBS key under a name rpm wouldn't give it" 1 \
  'FAIL varanus-repos: gpg-pubkey-017f0948-00000000.asc is not named as rpm names its key \(gpg-pubkey-017f0948-6b11fde0.asc\)' \
  --own "varanus-repos=$work/gpg-pubkey-017f0948-00000000.asc"

cp "$src/brave-browser/keys/DBF1A116C220B8C7164F98230686B78420038257.asc" \
  "$work/gpg-pubkey-017f0948-6b11fde0.asc"
run "another key in our OBS key's file: not the pinned key" 1 \
  "FAIL varanus-repos: gpg-pubkey-017f0948-6b11fde0.asc doesn't hold the pinned key 0D985E0046888A1368D57B7092F2ED99017F0948" \
  --own "varanus-repos=$work/gpg-pubkey-017f0948-6b11fde0.asc"
run "another key in our OBS key's file: OBS's key not shipped" 1 \
  "repomd.xml.key has key 0D985E0046888A1368D57B7092F2ED99017F0948, which we don't ship" \
  --own "varanus-repos=$work/gpg-pubkey-017f0948-6b11fde0.asc"
run "another key in our OBS key's file: Core signed by an unshipped key" 1 \
  "FAIL varanus-repos: repomd.xml is signed by key 92F2ED99017F0948, which we don't ship" \
  --own "varanus-repos=$work/gpg-pubkey-017f0948-6b11fde0.asc"

# Brave's Tumbleweed dependencies (retry-vendor-install task 2.2, design D3), offline: a
# primary.xml with two brave-browser versions. The newest, 1.10.0 (1.9.0 sorts above it as
# text), names the four Tumbleweed packages the marker requires, brave-keyring (from Brave's
# repo), a soname, a file and a rich dependency; 1.9.0 names old-dep.
primary() { # primary NEWEST_EXTRA_REQUIRE...
  local r
  cat <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<metadata xmlns="http://linux.duke.edu/metadata/common" xmlns:rpm="http://linux.duke.edu/metadata/rpm" packages="3">
<package type="rpm"><name>brave-browser</name><arch>x86_64</arch><version epoch="0" ver="1.9.0" rel="1"/>
<format><rpm:requires><rpm:entry name="old-dep"/></rpm:requires></format></package>
<package type="rpm"><name>brave-keyring</name><arch>noarch</arch><version epoch="0" ver="1.20" rel="1"/>
<format><rpm:provides><rpm:entry name="brave-keyring" flags="EQ" epoch="0" ver="1.20" rel="1"/></rpm:provides></format></package>
<package type="rpm"><name>brave-browser</name><arch>x86_64</arch><version epoch="0" ver="1.10.0" rel="1"/>
<format><rpm:requires>
<rpm:entry name="brave-keyring"/><rpm:entry name="ca-certificates"/><rpm:entry name="liberation-fonts"/>
<rpm:entry name="wget"/><rpm:entry name="xdg-utils"/><rpm:entry name="libnss3.so()(64bit)"/>
<rpm:entry name="/bin/sh"/><rpm:entry name="(libqt5-qtbase or libqt6-qtbase)"/>
<rpm:entry name="rpmlib(PayloadIsXz)" flags="LE" epoch="0" ver="5.2" rel="1"/>
XML
  for r in "$@"; do echo "<rpm:entry name=\"$r\"/>"; done
  echo '</rpm:requires></format></package></metadata>'
}
primary >"$work/primary.xml"
run "deps: marker has the newest brave-browser's Tumbleweed packages" 0 \
  '^ok brave-browser$' --deps-only --primary "brave-browser=$work/primary.xml"
run "deps: newest picked by version, not text (1.10.0 over 1.9.0)" 0 \
  'brave-browser 1.10.0-1: Tumbleweed packages ca-certificates, liberation-fonts, wget, xdg-utils; 4 library' \
  --deps-only --primary "brave-browser=$work/primary.xml"
primary new-dep | gzip >"$work/primary.xml.gz"
run "deps: newest requires a package the marker lacks (gzipped primary)" 1 \
  "FAIL brave-browser: newest brave-browser 1.10.0-1 requires new-dep, which brave-browser's repo doesn't provide and patterns-varanus-brave doesn't require" \
  --deps-only --primary "brave-browser=$work/primary.xml.gz"
sed '/^Requires: *liberation-fonts$/d' "$repo/patterns/patterns-varanus.spec" >"$work/patterns.spec"
run "deps: marker without liberation-fonts" 1 \
  'FAIL brave-browser: newest brave-browser 1.10.0-1 requires liberation-fonts,' \
  --deps-only --primary "brave-browser=$work/primary.xml" --patterns-spec "$work/patterns.spec"
sed 's/^%package brave$/%package browser/' "$repo/patterns/patterns-varanus.spec" >"$work/patterns.spec"
run "deps: spec without the marker subpackage" 1 \
  'FAIL brave-browser: patterns.spec has no %package brave' \
  --deps-only --primary "brave-browser=$work/primary.xml" --patterns-spec "$work/patterns.spec"

fresh
mkdir "$work/v/unknown-vendor"
run "folder with no URLs in the tool" 1 'FAIL unknown-vendor: no published key' --dir "$work/v"

echo "vendor-keys-test: $pass pass, $fail fail"
[ "$fail" -eq 0 ]
