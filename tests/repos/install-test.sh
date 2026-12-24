#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test the local varanus-repos in a throwaway Tumbleweed container
# (openspec/changes/archive/2026-12-24-add-release-package task 4.3; design D6; spec update-repos).
# The key and refresh cases use the real OBS repos (network). The update case rebuilds the
# local source RPM one version up (<version>.1) with Core moved, Kernel dropped and a repo "extra" added.
# Run from the repo root after tools/local-build repos:
#   docker run --rm -v "$PWD/build-out/repos:/rpms:ro" -v "$PWD/tests/repos:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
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

obs=https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:
key=gpg-pubkey-017f0948-6b11fde0
keyfile=/usr/lib/rpm/gnupg/keys/$key.asc
repos="varanus:core varanus:gaming varanus:kernel"

zypper -n -q --gpg-auto-import-keys ref >/dev/null
zypper -n -q in -y --no-recommends rpm-build createrepo_c gpg2 >/dev/null 2>&1 ||
  { echo "FAIL: tools"; exit 1; }
# From here on, the stock repos are out of the way: every refresh below is a Varanus one.
zypper -n -q mr -d --all >/dev/null
check "control: OBS key not in the rpm database at start" not installed "$key"

# The version as built, and <version>.1: Core at another project, Kernel replaced by "extra".
obs_vendor=obs://build.opensuse.org/home:johnny_swingdice
rpm -i --define '_topdir /s' /rpms/varanus-repos-*.src.rpm 2>/dev/null || { echo "FAIL: src.rpm"; exit 1; }
build() {
  rpmbuild -bb --define '_topdir /s' --define "vendor $obs_vendor" /s/SPECS/varanus-repos.spec \
    >/dev/null 2>&1 || { echo "FAIL: rebuild varanus-repos $1"; exit 1; }
  mkdir -p "/r$1" && mv /s/RPMS/noarch/varanus-repos-*.rpm "/r$1/" && createrepo_c -q "/r$1"
}
build 1
next=$(sed -n 's/^Version: *//p' /s/SPECS/varanus-repos.spec).1
sed -i "s/^Version: .*/Version:        $next/" /s/SPECS/varanus-repos.spec
sed -i -e 's|%{obsurl}/Core/|%{obsurl}/Core:/Next/|' -e 's|/Kernel/|/Extra/|' \
  -e 's/alias="kernel"/alias="extra"/' -e 's/Varanus Kernel/Varanus Extra/' \
  /s/SOURCES/repoindex.xml
build 2

# The plain files Agama writes (as read off the Build6.2 install, task 4.1).
for p in Core Gaming Kernel; do
  a=varanus-${p,,}
  printf '[%s]\nenabled=1\nautorefresh=1\nbaseurl=%s/%s/x86_64_v3/\n' "$a" "$obs" "$p" \
    > "/etc/zypp/repos.d/$a.repo"
done
check "control: plain varanus-core.repo listed before" has_repo varanus-core
stock=$(ls /etc/zypp/repos.d/repo-*.repo)

# Phase 1, an Agama install: plain files, and the key trusted (the profile's gpgFingerprints).
rpm --import "/s/SOURCES/$key.asc" || echo "FAIL: import the key"
check "phase 1: key trusted before the install" installed "$key"
zypper -n -q ar -G /r1 local1 >/dev/null && zypper -n -q ref local1 >/dev/null
out=$(zypper -n in -y --no-recommends varanus-repos 2>&1); rc=$?
check "zypper in varanus-repos (exit $rc)" test "$rc" = 0
[ "$rc" = 0 ] || echo "$out" | tail -20
check "zypper ls lists the varanus service" grep -q '| varanus *| ' <<<"$(zypper -n --no-refresh ls 2>/dev/null)"
for r in $repos; do
  check "$r listed once" test "$(count "$r")" = 1
done
for a in varanus-core varanus-gaming varanus-kernel; do
  check "$a.repo moved to .rpmsave" test -f "/etc/zypp/repos.d/$a.repo.rpmsave"
  check "$a.repo gone, its repo not listed" not has_repo "$a"
done
check "control: the stock repo files are untouched" test "$(ls /etc/zypp/repos.d/repo-*.repo)" = "$stock"
check "varanus:core URL" test "$(url varanus:core)" = "$obs/Core/x86_64_v3/"
check "varanus:gaming URL" test "$(url varanus:gaming)" = "$obs/Gaming/x86_64_v3/"
check "varanus:kernel URL" test "$(url varanus:kernel)" = "$obs/Kernel/x86_64_v3/"
# shellcheck disable=SC2016  # the literal variable name
check "the .repo file keeps the variable" grep -q '^baseurl=.*/Core/${varanus_repo_dir}/' /etc/zypp/repos.d/varanus:core.repo
# zypp writes file:/// as file:/.
check "varanus:core gpgkey is the packaged file" grep -Eqx "gpgkey=file:/+${keyfile#/}" /etc/zypp/repos.d/varanus:core.repo

# Phase 2, a system whose rpm database lacks the key (a converted Tumbleweed): erase, drop
# the key, install again. The base image has the importer's trigger file already: our %post
# must make it again.
zypper -n -q --no-refresh rm -y varanus-repos >/dev/null 2>&1 && rpm -e "$key" ||
  echo "FAIL: phase 2 setup"
rm -f /var/lib/openSUSE-build-key/imported
out=$(zypper -n --no-refresh in -y --no-recommends varanus-repos 2>&1); rc=$?
check "phase 2: zypper in varanus-repos (exit $rc)" test "$rc" = 0
[ "$rc" = 0 ] || echo "$out" | tail -20
check "phase 2: the three repos listed once" test "$(count 'varanus:[a-z]*')" = 3
check "%post armed the build-key importer" test -e /var/lib/openSUSE-build-key/imported
check "the key is not in the rpm database after the install" not installed "$key"

# Untrusted, the first refresh asks and -n rejects (control for the importer).
out=$(zypper -n ref varanus:core 2>&1); rc=$?
check "control: refresh before the import fails with the key question (exit $rc)" \
  bash -c "[ $rc != 0 ] && grep -qi 'signing key received' <<<\"\$1\"" _ "$out"

# What the timer runs once zypper has finished (systemd and the timer: VM, task 6.1).
out=$(/usr/sbin/import-openSUSE-build-key 2>&1); rc=$?
check "the importer runs (exit $rc)" test "$rc" = 0
check "the importer imports our key" grep -q "Importing $key" <<<"$out"
[ "$rc" = 0 ] || echo "$out"
check "the key is in the rpm database" installed "$key"
# shellcheck disable=SC2086  # $repos is a list of aliases
out=$(zypper -n ref $repos 2>&1); rc=$?
check "zypper -n ref of the three repos (exit $rc)" test "$rc" = 0
check "the refresh asks no key question" not grep -qi 'trust\|signing key' <<<"$out"
[ "$rc" = 0 ] || echo "$out" | tail -20
for r in $repos; do
  check "$r: repo GPG check on, (r )" grep -q "| $r .*| (r ) Yes" <<<"$(zypper -n --no-refresh lr 2>/dev/null)"
done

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

# Another CPU target: the variable moves all three at once.
echo x86_64_v4 > /etc/zypp/vars.d/varanus_repo_dir
for r in $repos; do
  check "variable x86_64_v4: $r points at x86_64_v4" grep -q '/x86_64_v4/$' <<<"$(url "$r")"
done
echo x86_64_v3 > /etc/zypp/vars.d/varanus_repo_dir

# The user turns Gaming off; then the package updates.
zypper -n -q mr -d varanus:gaming >/dev/null
check "control: varanus:gaming disabled by the user" not enabled varanus:gaming
zypper -n -q ar -G /r2 local2 >/dev/null && zypper -n -q ref local2 >/dev/null
out=$(zypper -n up -y --no-recommends varanus-repos 2>&1); rc=$?
check "zypper up varanus-repos (exit $rc)" test "$rc" = 0
[ "$rc" = 0 ] || echo "$out" | tail -20
check "varanus-repos $next installed" test "$(rpm -q --qf '%{VERSION}' varanus-repos)" = "$next"
check "update: varanus:core moved" test "$(url varanus:core)" = "$obs/Core:/Next/x86_64_v3/"
check "update: varanus:kernel removed" not has_repo varanus:kernel
check "update: varanus:kernel.repo removed" test ! -e /etc/zypp/repos.d/varanus:kernel.repo
check "update: varanus:extra added" test "$(url varanus:extra)" = "$obs/Extra/x86_64_v3/"
check "update: varanus:gaming still disabled" not enabled varanus:gaming
check "update: varanus:core still enabled" enabled varanus:core
check "update: varanus_repo_dir unchanged" test "$(cat /etc/zypp/vars.d/varanus_repo_dir)" = x86_64_v3

# Erase. --no-refresh: the moved Core URL doesn't exist.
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

[ "$fail" = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit "$fail"
