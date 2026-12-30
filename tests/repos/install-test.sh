#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test the local varanus-repos in a throwaway Tumbleweed container
# (openspec/changes/archive/2026-12-26-add-release-flow task 4.2, design D6; spec update-repos; first written for
# openspec/changes/archive/2026-12-24-add-release-package task 4.3).
# The key and refresh cases use the real OBS repos (network). While :Release has no metadata
# yet (before its first release), the refreshes go to :Core with the same gpgkey line (same
# signing key: docs/research/release-flow.md "OBS probe") and a NOTE says so. The update case
# rebuilds the local source RPM one version up (<version>.1) with Release moved and a repo
# "extra" added. The move case updates from 0.1.1 (three repos), built from git.
# Run from the repo root after tools/local-build repos:
#   rm -rf build-out/repos-0.1.1 && mkdir -p build-out/repos-0.1.1 &&
#     git archive dbf17d2 repos | tar -x -C build-out/repos-0.1.1 --strip-components=1
#   docker run --rm --security-opt label=disable -v "$PWD/build-out/repos:/rpms:ro" -v "$PWD/build-out/repos-0.1.1:/old:ro" \
#     -v "$PWD/tests/repos:/t:ro" opensuse/tumbleweed bash /t/install-test.sh
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
not() { ! "$@"; }
# shellcheck disable=SC2329  # called indirectly via check
installed() { rpm -q "$1" >/dev/null 2>&1; }
# url <alias>: the repo's URL as zypper uses it (variables expanded).
url() { zypper -n --no-refresh lr -u "$1" 2>/dev/null | sed -n 's/^URI *: *//p'; }
# shellcheck disable=SC2329  # called indirectly via check
enabled() { grep -q '^Enabled *: *Yes' <<<"$(zypper -n --no-refresh lr "$1" 2>/dev/null)"; }
# shellcheck disable=SC2329  # called indirectly via check
has_repo() { grep -q "| $1 " <<<"$(zypper -n --no-refresh lr 2>/dev/null)"; }
# count <alias>: how many lr rows have that alias.
count() { zypper -n --no-refresh lr 2>/dev/null | grep -c "| $1 "; }
# shellcheck disable=SC2329  # called indirectly via check
no_key_question() { not grep -qi 'trust\|signing key' <<<"$1"; }

obs=https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:
key=gpg-pubkey-017f0948-6b11fde0
keyfile=/usr/lib/rpm/gnupg/keys/$key.asc
old3="varanus:core varanus:gaming varanus:kernel"

zypper -n -q --gpg-auto-import-keys ref >/dev/null
zypper -n -q in -y --no-recommends rpm-build createrepo_c gpg2 >/dev/null 2>&1 ||
  { echo "FAIL: tools"; exit 1; }
# From here on, the stock repos are out of the way: every refresh below is a Varanus one.
zypper -n -q mr -d --all >/dev/null
check "control: OBS key not in the rpm database at start" not installed "$key"
release_live=0
curl -sfI -o /dev/null "$obs/Release/x86_64_v3/repodata/repomd.xml" && release_live=1
[ "$release_live" = 1 ] ||
  echo "NOTE: :Release has no metadata yet (no release); refreshes use :Core as its stand-in"
# keyrepo: the alias the refresh checks use, varanus:release or its :Core stand-in.
keyrepo=varanus:release
standin() {
  [ "$release_live" = 1 ] && return
  sed -e 's/^\[varanus:release\]/[standin]/' -e 's|/Release/|/Core/|' -e '/^service=/d' \
    /etc/zypp/repos.d/varanus:release.repo > /etc/zypp/repos.d/standin.repo
  keyrepo=standin
}

# The builds: 0.1.1 from git (/r0), the version as built (/r1), and <version>.1 (/r2) with
# Release at another project and a repo "extra" added.
obs_vendor=obs://build.opensuse.org/home:johnny_swingdice
build() {
  rpmbuild -bb --define '_topdir /s' --define "vendor $obs_vendor" "$2" \
    >/dev/null 2>&1 || { echo "FAIL: rebuild varanus-repos $1"; exit 1; }
  mkdir -p "/r$1" && mv /s/RPMS/noarch/varanus-repos-*.rpm "/r$1/" && createrepo_c -q "/r$1"
}
mkdir -p /s/SOURCES
cp /old/* /s/SOURCES/ || { echo "FAIL: /old (0.1.1 sources)"; exit 1; }
build 0 /s/SOURCES/varanus-repos.spec
check "control: /r0 is 0.1.1" test -f /r0/varanus-repos-0.1.1-0.noarch.rpm
rm -rf /s
rpm -i --define '_topdir /s' /rpms/varanus-repos-*.src.rpm 2>/dev/null || { echo "FAIL: src.rpm"; exit 1; }
build 1 /s/SPECS/varanus-repos.spec
next=$(sed -n 's/^Version: *//p' /s/SPECS/varanus-repos.spec).1
sed -i "s/^Version: .*/Version:        $next/" /s/SPECS/varanus-repos.spec
# Its %check counts two repos.
sed -i "/grep -c '<repo '/s/= 1\$/= 2/" /s/SPECS/varanus-repos.spec
python3 - /s/SOURCES/repoindex.xml <<'EOF' || { echo "FAIL: repoindex for $next"; exit 1; }
import sys
p = sys.argv[1]; s = open(p).read()
start = s.index("<repo "); end = s.index("/>", start) + 2
rel = s[start:end]
extra = (rel.replace("/Release/", "/Extra/").replace('alias="release"', 'alias="extra"')
         .replace("Varanus Release", "Varanus Extra"))
s = s[:start] + rel.replace("/Release/", "/Release:/Next/") + "\n\n" + extra + s[end:]
open(p, "w").write(s)
EOF
build 2 /s/SPECS/varanus-repos.spec

# The plain files Agama writes: varanus-release now, the three before (as read off the
# Build6.2 install, add-release-package task 4.1).
plain="varanus-release varanus-core varanus-gaming varanus-kernel"
for a in $plain; do
  p=${a#varanus-} on=1
  # Before the first release zypper fails to build its cache: the takeover is the same.
  [ "$a" = varanus-release ] && [ "$release_live" = 0 ] && on=0
  printf '[%s]\nenabled=%s\nautorefresh=1\nbaseurl=%s/%s/x86_64_v3/\n' "$a" "$on" "$obs" "${p^}" \
    > "/etc/zypp/repos.d/$a.repo"
done
check "control: plain varanus-release.repo listed before" has_repo varanus-release
stock=$(ls /etc/zypp/repos.d/repo-*.repo)

# Phase 1, an Agama install: plain files, and the key trusted (the profile's gpgFingerprints).
rpm --import "/s/SOURCES/$key.asc" || echo "FAIL: import the key"
check "phase 1: key trusted before the install" installed "$key"
zypper -n -q ar -G /r1 local1 >/dev/null && zypper -n -q ref local1 >/dev/null
out=$(zypper -n in -y --no-recommends varanus-repos 2>&1); rc=$?
check "zypper in varanus-repos (exit $rc)" test "$rc" = 0
[ "$rc" = 0 ] || echo "$out" | tail -20
check "zypper ls lists the varanus service" grep -q '| varanus *| ' <<<"$(zypper -n --no-refresh ls 2>/dev/null)"
check "varanus:release listed once" test "$(count varanus:release)" = 1
check "one varanus: repo in all" test "$(count 'varanus:[a-z]*')" = 1
for a in $plain; do
  check "$a.repo moved to .rpmsave" test -f "/etc/zypp/repos.d/$a.repo.rpmsave"
  check "$a.repo gone, its repo not listed" not has_repo "$a"
done
check "control: the stock repo files are untouched" test "$(ls /etc/zypp/repos.d/repo-*.repo)" = "$stock"
check "varanus:release URL" test "$(url varanus:release)" = "$obs/Release/x86_64_v3/"
# shellcheck disable=SC2016  # the literal variable name
check "the .repo file keeps the variable" grep -q '^baseurl=.*/Release/${varanus_repo_dir}/' /etc/zypp/repos.d/varanus:release.repo
# zypp writes file:/// as file:/.
check "varanus:release gpgkey is the packaged file" grep -Eqx "gpgkey=file:/+${keyfile#/}" /etc/zypp/repos.d/varanus:release.repo

# Phase 2, a system whose rpm database lacks the key (a converted Tumbleweed): erase, drop
# the key, install again. The base image has the importer's trigger file already: our %post
# must make it again.
zypper -n -q --no-refresh rm -y varanus-repos >/dev/null 2>&1 && rpm -e "$key" ||
  echo "FAIL: phase 2 setup"
rm -f /var/lib/openSUSE-build-key/imported
out=$(zypper -n --no-refresh in -y --no-recommends varanus-repos 2>&1); rc=$?
check "phase 2: zypper in varanus-repos (exit $rc)" test "$rc" = 0
[ "$rc" = 0 ] || echo "$out" | tail -20
check "phase 2: one varanus: repo listed" test "$(count 'varanus:[a-z]*')" = 1
check "%post armed the build-key importer" test -e /var/lib/openSUSE-build-key/imported
check "the key is not in the rpm database after the install" not installed "$key"
standin

# Untrusted, the first refresh asks and -n rejects (control for the importer).
out=$(zypper -n ref "$keyrepo" 2>&1); rc=$?
check "control: refresh of $keyrepo before the import fails with the key question (exit $rc)" \
  bash -c "[ $rc != 0 ] && grep -qi 'signing key received' <<<\"\$1\"" _ "$out"

# What the timer runs once zypper has finished (systemd and the timer: VM, vm-release-check.sh).
out=$(/usr/sbin/import-openSUSE-build-key 2>&1); rc=$?
check "the importer runs (exit $rc)" test "$rc" = 0
check "the importer imports our key" grep -q "Importing $key" <<<"$out"
[ "$rc" = 0 ] || echo "$out"
check "the key is in the rpm database" installed "$key"
out=$(zypper -n ref "$keyrepo" 2>&1); rc=$?
check "zypper -n ref $keyrepo (exit $rc)" test "$rc" = 0
check "the refresh asks no key question" no_key_question "$out"
[ "$rc" = 0 ] || echo "$out" | tail -20
check "$keyrepo: repo GPG check on, (r )" grep -q "| $keyrepo .*| (r ) Yes" <<<"$(zypper -n --no-refresh lr 2>/dev/null)"
[ "$keyrepo" = standin ] && zypper -n -q rr standin >/dev/null

# Wrong signature: a repo signed by another key, with the same gpgkey line.
export GNUPGHOME=/g; mkdir -m700 /g
gpg -q --batch --passphrase '' --quick-gen-key 'other <other@example.invalid>' rsa2048 sign never 2>/dev/null
mkdir -p /foreign && cp /r1/*.rpm /foreign/ && createrepo_c -q /foreign &&
  gpg -q --batch -u other --armor --detach-sign -o /foreign/repodata/repomd.xml.asc /foreign/repodata/repomd.xml &&
  gpg --armor --export other > /foreign/repodata/repomd.xml.key || echo "FAIL: foreign repo"
printf '[foreign]\nenabled=1\nautorefresh=1\nbaseurl=dir:/foreign\ngpgkey=file://%s\n' "$keyfile" \
  > /etc/zypp/repos.d/foreign.repo
out=$(zypper -n ref foreign 2>&1); rc=$?
check "a repo signed by another key fails to refresh (exit $rc)" test "$rc" != 0
check "the other key is not imported" not grep -q other <<<"$(rpm -qa gpg-pubkey --qf '%{SUMMARY}\n')"
zypper -n -q rr foreign >/dev/null

# Another CPU target: the variable moves the repo.
echo x86_64_v4 > /etc/zypp/vars.d/varanus_repo_dir
check "variable x86_64_v4: varanus:release points at x86_64_v4" grep -q '/x86_64_v4/$' <<<"$(url varanus:release)"
echo x86_64_v3 > /etc/zypp/vars.d/varanus_repo_dir

# The user turns Release off; then the package updates (its URL moves, a repo is added).
zypper -n -q mr -d varanus:release >/dev/null
check "control: varanus:release disabled by the user" not enabled varanus:release
zypper -n -q ar -G /r2 local2 >/dev/null && zypper -n -q ref local2 >/dev/null
out=$(zypper -n up -y --no-recommends varanus-repos 2>&1); rc=$?
check "zypper up varanus-repos (exit $rc)" test "$rc" = 0
[ "$rc" = 0 ] || echo "$out" | tail -20
check "varanus-repos $next installed" test "$(rpm -q --qf '%{VERSION}' varanus-repos)" = "$next"
check "update: varanus:release moved" test "$(url varanus:release)" = "$obs/Release:/Next/x86_64_v3/"
check "update: varanus:extra added" test "$(url varanus:extra)" = "$obs/Extra/x86_64_v3/"
check "update: varanus:release still disabled" not enabled varanus:release
check "update: varanus:extra enabled" enabled varanus:extra
check "update: varanus_repo_dir unchanged" test "$(cat /etc/zypp/vars.d/varanus_repo_dir)" = x86_64_v3

# Erase. --no-refresh: the moved and added URLs don't exist.
out=$(zypper -n --no-refresh rm -y varanus-repos 2>&1); rc=$?
check "zypper rm varanus-repos (exit $rc)" test "$rc" = 0
[ "$rc" = 0 ] || echo "$out" | tail -20
check "erase: no varanus service" not grep -q '| varanus *| ' <<<"$(zypper -n --no-refresh ls 2>/dev/null)"
check "erase: no varanus: repo listed" not grep -q '| varanus:' <<<"$(zypper -n --no-refresh lr 2>/dev/null)"
check "erase: no varanus: repo file" test -z "$(ls /etc/zypp/repos.d/varanus:* 2>/dev/null)"
check "erase: service file gone" test ! -e /etc/zypp/services.d/varanus.service
check "erase: variable file gone" test ! -e /etc/zypp/vars.d/varanus_repo_dir
check "erase: key file gone" test ! -e "$keyfile"
installed "$key" && echo "INFO: the imported key stays in the rpm database after the erase"
zypper -n -q rr local2 >/dev/null

# Phase 3, the move: a 0.1.1 system (three repos, the key trusted) gets 0.2.0 with its next
# plain `zypper up`.
zypper -n -q rr local1 >/dev/null
zypper -n -q ar -G /r0 local0 >/dev/null && zypper -n -q ref local0 >/dev/null
out=$(zypper -n --no-refresh in -y --no-recommends varanus-repos 2>&1); rc=$?
check "move: zypper in varanus-repos 0.1.1 (exit $rc)" test "$rc" = 0
[ "$rc" = 0 ] || echo "$out" | tail -20
for r in $old3; do
  check "control: move: $r listed before" has_repo "$r"
done
zypper -n -q rr local0 >/dev/null
zypper -n -q ar -G /r1 local1 >/dev/null
out=$(zypper -n up -y --no-recommends 2>&1); rc=$?
check "move: zypper -n up (exit $rc)" test "$rc" = 0
check "move: zypper up asks no key question" no_key_question "$out"
[ "$rc" = 0 ] || echo "$out" | tail -20
check "move: varanus-repos $(rpm -q --qf '%{VERSION}' /r1/*.rpm) installed" \
  test "$(rpm -q --qf '%{VERSION}' varanus-repos)" = "$(rpm -q --qf '%{VERSION}' /r1/*.rpm)"
for r in $old3; do
  check "move: $r gone" not has_repo "$r"
  check "move: $r.repo gone" test ! -e "/etc/zypp/repos.d/$r.repo"
done
check "move: varanus:release listed once" test "$(count varanus:release)" = 1
check "move: varanus:release URL" test "$(url varanus:release)" = "$obs/Release/x86_64_v3/"
check "move: varanus:release enabled" enabled varanus:release
if [ "$release_live" = 1 ]; then
  out=$(zypper -n ref 2>&1); rc=$?
  check "move: zypper -n ref after the move (exit $rc)" test "$rc" = 0
  check "move: the refresh asks no key question" no_key_question "$out"
  [ "$rc" = 0 ] || echo "$out" | tail -20
else
  echo "NOTE: move: no refresh of varanus:release (no metadata yet)"
fi

[ "$fail" = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit "$fail"
