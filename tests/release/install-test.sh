#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test the local varanus-release in a throwaway Tumbleweed container that starts with
# openSUSE-release (openspec/changes/archive/2026-12-24-add-release-package, tasks 2.4 to 2.6; design D1 to D3).
# Run from the repo root after tools/local-build release:
#   docker run --rm --security-opt label=disable -v "$PWD/build-out/release:/rpms:ro" -v "$PWD/tests/release:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
not() { ! "$@"; }
# shellcheck disable=SC2329  # called indirectly via check
installed() { rpm -q "$1" >/dev/null 2>&1; }
# shellcheck disable=SC2329,SC1091  # called indirectly via check; the target's os-release
osr() { (. /etc/os-release; eval "test \"\${$1-}\" = \"\$2\""); }
# shellcheck disable=SC2329  # called indirectly via check
evr() { test "$(rpm -q --qf '%{VERSION}' "$1")" = "$2"; }

zypper -n -q --gpg-auto-import-keys ref >/dev/null
zypper -n -q in -y --no-recommends rpm-build createrepo_c >/dev/null 2>&1 || { echo "FAIL: tools"; exit 1; }
check "control: openSUSE-release installed at start" installed openSUSE-release

# varanus-release rebuilt from the local source RPM with our OBS vendor, as OBS builds it: the
# vendor decides how zypper treats the swap and the installed product.
obs_vendor=obs://build.opensuse.org/home:johnny_swingdice
if ! { rpm -i --define '_topdir /s' /rpms/varanus-release-*.src.rpm 2>/dev/null &&
  rpmbuild -bb --define '_topdir /s' --define "vendor $obs_vendor" /s/SPECS/varanus-release.spec \
    >/dev/null 2>&1; }; then echo "FAIL: rebuild varanus-release"; exit 1; fi

# Dummy packages (rpmbuild, unsigned): needs-release stands in for varanus-base (1 before
# this change, 2 Requires varanus-release), and the vendor cases.
mkdir -p /b/SPECS /repo /repo1 /old
# dummy <name> <version> <vendor> [spec lines...]
dummy() {
  local n=$1 v=$2 vendor=$3; shift 3
  { printf 'Name: %s\nVersion: %s\nRelease: 0\nSummary: test\nLicense: MIT\nBuildArch: noarch\n' "$n" "$v"
    printf '%s\n' "$@"; printf '%%description\ntest\n%%files\n'; } > "/b/SPECS/$n-$v.spec"
  rpmbuild -bb --define '_topdir /b' --define "vendor $vendor" "/b/SPECS/$n-$v.spec" >/dev/null 2>&1 ||
    { echo "FAIL: build $n $v"; exit 1; }
}
dummy needs-release 1 "$obs_vendor"
# Dropped packages (task 2.6): one named on Tumbleweed's list, one not (control).
dummy boost-license1_56_0 1 openSUSE
dummy orphan-keep 1 openSUSE
mv /b/RPMS/noarch/{needs-release,boost-license1_56_0,orphan-keep}-1-0.noarch.rpm /repo1/
dummy needs-release 2 "$obs_vendor" 'Requires: varanus-release'
# Vendor group (D3): 1.0 from vendor openSUSE is installed by rpm; 2.0 comes from the repo.
dummy vtest-factory 1.0 openSUSE
dummy vtest-ours 1.0 openSUSE
mv /b/RPMS/noarch/vtest-*-1.0-0.noarch.rpm /old/
dummy vtest-factory 2.0 obs://build.opensuse.org/openSUSE:Factory
# Control: our OBS vendor is not in the group, so up keeps 1.0.
dummy vtest-ours 2.0 "$obs_vendor"
cp /b/RPMS/noarch/*.rpm /s/RPMS/noarch/varanus-release-*.noarch.rpm /repo/
createrepo_c -q /repo1; createrepo_c -q /repo
# A system from before this change: needs-release 1 from a Varanus repo, then the repo moves on.
zypper -n -q ar -G /repo1 old >/dev/null && zypper -n -q ref old >/dev/null &&
  zypper -n -q in -y needs-release boost-license1_56_0 orphan-keep >/dev/null && zypper -n -q rr old >/dev/null
check "control: needs-release 1 installed" evr needs-release 1
check "control: boost-license1_56_0 (on the list) installed, its repo gone" installed boost-license1_56_0
zypper -n -q ar -G /repo local >/dev/null && zypper -n -q ref local >/dev/null

# The swap (design D1, task 2.5, user's choice 2026-12-23). A plain dup -n can't do it: the
# installed product:openSUSE belongs to openSUSE-release and dup keeps it, with Conflicts only
# and with Obsoletes: openSUSE-release (docs/research/release-package.md "Install and swap").
out=$(zypper -n dup -D --no-recommends 2>&1); rc=$?
echo "INFO: plain 'zypper -n dup' (dry run) exit $rc$(grep -q 'deinstallation of product:openSUSE' <<<"$out" && echo ', stops at product:openSUSE')"
# The one-time switch: one install, one removal, no question.
out=$(zypper -n in -y --no-recommends --force-resolution varanus-release 2>&1); rc=$?
check "zypper -n in --force-resolution varanus-release (exit $rc)" test "$rc" = 0
check "the switch installs 1 and removes 1 package" grep -q '^1 new package to install, 1 to remove' <<<"$out"
[ "$rc" = 0 ] || echo "$out" | tail -20
check "varanus-release installed" installed varanus-release
check "openSUSE-release removed" not installed openSUSE-release
check "the switch itself removed nothing on the list" installed boost-license1_56_0
check "varanus-release has the OBS vendor" test "$(rpm -q --qf '%{VENDOR}' varanus-release)" = "$obs_vendor"
# After it, plain dup works: the installed product matches the repo's (vendor, arch).
out=$(zypper -n dup -y --no-recommends 2>&1); rc=$?
check "then plain zypper -n dup (exit $rc)" test "$rc" = 0
[ "$rc" = 0 ] || echo "$out" | sed -n '/Problem/,/Choose/p'
check "dup took needs-release 2 (Requires varanus-release)" evr needs-release 2
check "dup did not bring openSUSE-release back" not installed openSUSE-release
check "dup removed boost-license1_56_0 (weakremover in varanus-release)" not installed boost-license1_56_0
check "control: dup kept orphan-keep (not on the list)" installed orphan-keep

# os-release (D2), read the way scripts do (no hostnamectl in a container).
check "/etc/os-release is a symlink to ../usr/lib/os-release" \
  test "$(readlink /etc/os-release)" = ../usr/lib/os-release
check "/etc/os-release owned by varanus-release" \
  test "$(rpm -qf --qf '%{NAME}' /etc/os-release)" = varanus-release
ver=$(rpm -q --qf '%{VERSION}' varanus-release)
for kv in 'NAME=Varanus OS' 'ID=varanus' 'ID_LIKE=opensuse-tumbleweed opensuse suse' \
          "VERSION_ID=$ver" 'PRETTY_NAME=Varanus OS' 'ANSI_COLOR=0;36' \
          "CPE_NAME=cpe:/o:varanus:varanus:$ver" 'HOME_URL=https://github.com/Apeirux-Studio/Varanus-Linux' \
          'BUG_REPORT_URL=https://github.com/Apeirux-Studio/Varanus-Linux/issues' 'LOGO=distributor-logo-varanus'; do
  check "os-release ${kv%%=*}=\"${kv#*=}\"" osr "${kv%%=*}" "${kv#*=}"
done
check "os-release has no VERSION" osr VERSION ""
# The spec allows the name only in ID_LIKE (and CPE names, which carry none).
check "no login text or os-release field but ID_LIKE says Tumbleweed" not grep -rqi tumbleweed \
  /usr/lib/issue.d /etc/issue.net /usr/lib/motd.d <(grep -v '^ID_LIKE=' /usr/lib/os-release)
check "control: the check sees ID_LIKE's opensuse-tumbleweed" grep -qi tumbleweed /usr/lib/os-release
check "issue greets with Varanus OS" grep -q '^Welcome to Varanus OS' /usr/lib/issue.d/10-varanus.issue

# Product (D1).
check "baseproduct survived the erase of openSUSE-release" test -L /etc/products.d/baseproduct
check "baseproduct links to Varanus.prod" test "$(readlink /etc/products.d/baseproduct)" = Varanus.prod
check "openSUSE.prod gone" test ! -e /etc/products.d/openSUSE.prod
check "Varanus.prod vendor is the package's" grep -qxF "  <vendor>$obs_vendor</vendor>" /etc/products.d/Varanus.prod
check "Varanus.prod arch is noarch, as the package" grep -qx '  <arch>noarch</arch>' /etc/products.d/Varanus.prod
px=$(zypper -n -x products -i 2>/dev/null)
check "zypper products -i: Varanus is the base product" grep -qE '<product [^>]*name="Varanus"[^>]*isbase="(true|1)"' <<<"$px"
check "zypper products -i: one product only" test "$(grep -c '<product ' <<<"$px")" = 1
check "zypper products -i: no openSUSE product" not grep -q 'name="openSUSE"' <<<"$px"
[ "$fail" = 0 ] || echo "$px"

# Vendors file (D3): same content, one owner.
check "00-openSUSE.conf content" test "$(cat /etc/zypp/vendors.d/00-openSUSE.conf)" = \
  "$(printf '[main]\nvendors=openSUSE,obs://build.opensuse.org/openSUSE:Factory,SUSE,SUSE LLC <https://www.suse.com/>')"
check "00-openSUSE.conf owned by varanus-release only" \
  test "$(rpm -qf --qf '%{NAME}\n' /etc/zypp/vendors.d/00-openSUSE.conf)" = varanus-release

# dkms's distro path: its own two functions, run on this os-release.
zypper -n -q in -y --no-recommends dkms >/dev/null 2>&1 || echo "FAIL: install dkms"
dkms_fns=$(sed -n -e '/^distro_version()/,/^}/p' -e '/^override_dest_module_location()/,/^}/p' /usr/sbin/dkms)
# dkms_dest <distribution or empty>: dkms's module directory for /kernel (empty: read os-release).
# shellcheck disable=SC2329  # called indirectly via check
dkms_dest() { (set +u; eval "$dkms_fns"; export running_distribution=${1:-$(distro_version)}
  override_dest_module_location /kernel); }
dist=$( (set +u; eval "$dkms_fns"; distro_version) )
check "dkms reads distribution '$dist' (opensuse-tumbleweed first)" test "${dist%% *}" = opensuse-tumbleweed
check "dkms installs modules to /updates" test "$(dkms_dest)" = /updates
check "control: dkms with ID only would use /kernel" test "$(dkms_dest varanus)" = /kernel

# Release consumers resolve without openSUSE-release.
out=$(zypper -n in -f -y --no-recommends aaa_base 2>&1); rc=$?
check "aaa_base (distribution-release) reinstalls (exit $rc)" test "$rc" = 0
out=$(zypper -n in -y --no-recommends openSUSE-repos-Tumbleweed 2>&1); rc=$?
check "openSUSE-repos-Tumbleweed (suse-release) installs (exit $rc)" test "$rc" = 0
[ "$rc" = 0 ] || echo "$out" | tail -20
check "openSUSE-release still not installed" not installed openSUSE-release
check "varanus-release still installed" installed varanus-release

# Vendor group update (D3).
rpm -i --nodeps --nosignature /old/vtest-*.rpm || echo "FAIL: rpm -i vtest 1.0"
out=$(zypper -n up -y --no-recommends -r local 2>&1); rc=$?
check "zypper up exits 0 (exit $rc)" test "$rc" = 0
check "vtest-factory: openSUSE -> openSUSE:Factory taken by up" evr vtest-factory 2.0
check "control: vtest-ours: openSUSE -> our OBS vendor not taken by up" evr vtest-ours 1.0
grep -qi 'vendor' <<<"$out" && { echo "-- zypper up output:"; echo "$out" | tail -15; }

[ "$fail" = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit "$fail"
