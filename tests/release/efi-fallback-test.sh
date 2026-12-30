#!/bin/bash
# SPDX-License-Identifier: MIT
# Test varanus-release's EFI fallback refresh (openspec/changes/archive/2026-12-24-add-release-package, task 2.7;
# design D5; docs/decisions.md "EFI fallback refresh"): the packaged efi-fallback script on fake
# ESP trees, then its %transfiletriggerin under zypper, which must run after shim's %posttrans.
# Run from the repo root after tools/local-build release (/boot/efi must be a mount point):
#   docker run --rm --security-opt label=disable --tmpfs /boot/efi -v "$PWD/build-out/release:/rpms:ro" \
#     -v "$PWD/tests/release:/t:ro" opensuse/tumbleweed bash /t/efi-fallback-test.sh
# The real update-bootloader can't run here: with no EFI variables it calls shim-install with
# --removable --no-nvram, and grub2-probe fails on tmpfs. A stub stands in for it and does what
# --reinit does under the name varanus: refresh EFI/varanus, leave EFI/boot alone. Task 6.3
# tests the real one in a VM.
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
not() { ! "$@"; }
# shellcheck disable=SC2329  # called indirectly via check
same() { cmp -s "$1" "$2"; }
# shellcheck disable=SC2329  # called indirectly via check
has() { test "$(cat "$1" 2>/dev/null)" = "$2"; }

zypper -n -q --gpg-auto-import-keys ref >/dev/null
zypper -n -q in -y --no-recommends shim update-bootloader rpm-build createrepo_c >/dev/null 2>&1 ||
  { echo "FAIL: tools"; exit 1; }
mkdir -p /repo /b/SPECS
cp /rpms/varanus-release-*.noarch.rpm /repo/
# after-shim: rpm installs it after shim in the same transaction (Requires(pre)), so a trigger
# fired at the end of shim's own rpm call would come before the deferred %posttrans.
printf '%s\n' 'Name: after-shim' 'Version: 1' 'Release: 0' 'Summary: test' 'License: MIT' \
  'BuildArch: noarch' 'Requires(pre): shim' '%description' 'test' '%files' > /b/SPECS/after-shim.spec
rpmbuild -bb --define '_topdir /b' /b/SPECS/after-shim.spec >/dev/null 2>&1 || { echo "FAIL: build after-shim"; exit 1; }
cp /b/RPMS/noarch/after-shim-1-0.noarch.rpm /repo/
createrepo_c -q /repo
zypper -n -q ar -G /repo local >/dev/null && zypper -n -q ref local >/dev/null
out=$(zypper -n in -y --no-recommends --force-resolution varanus-release after-shim 2>&1) ||
  { echo "FAIL: install varanus-release"; echo "$out" | tail -20; exit 1; }
fb=/usr/libexec/varanus-release/efi-fallback
check "efi-fallback is packaged and executable" test -x "$fb"
check "the trigger is on /usr/share/efi/x86_64" grep -q '^transfiletriggerin .* -- /usr/share/efi/x86_64$' \
  <(rpm -q --filetriggers varanus-release)
ca='openSUSE Secure Boot CA1'
check "control: Tumbleweed's shim.efi carries '$ca'" grep -qaF "$ca" /usr/share/efi/x86_64/shim.efi

# --- 1. The script on fake ESP trees (VARANUS_ESP, VARANUS_EFI_SRC).
src=/fake/src; mkdir -p "$src"
echo 'fallback v2' > "$src/fallback.efi"; echo 'mokmanager v2' > "$src/MokManager.efi"
new="shim v2 $ca"; old="shim v1 $ca"
# tree <name> <bootx64 content or -> [EFI/varanus/shim.efi content]: a fake ESP with the stale
# fallback.efi and MokManager.efi; - leaves out EFI/boot.
tree() {
  local e=/fake/$1; mkdir -p "$e/EFI/varanus"; printf '%s\n' "${3-$new}" > "$e/EFI/varanus/shim.efi"
  if [ "$2" != - ]; then mkdir -p "$e/EFI/boot"; printf '%s\n' "$2" > "$e/EFI/boot/bootx64.efi"
    echo 'fallback v1' > "$e/EFI/boot/fallback.efi"; echo 'mokmanager v1' > "$e/EFI/boot/MokManager.efi"; fi
}
# run <name>: the script on that tree; sets rc and out.
run() { out=$(VARANUS_ESP=/fake/$1 VARANUS_EFI_SRC=$src "$fb" 2>&1); rc=$?; }

tree stale "$old"; run stale; b=/fake/stale/EFI/boot
check "stale: exit 0" test "$rc" = 0
check "stale: says it refreshed" grep -q '^varanus-efi-fallback: refreshed ' <<<"$out"
check "stale: bootx64.efi is EFI/varanus/shim.efi" same "$b/bootx64.efi" /fake/stale/EFI/varanus/shim.efi
check "stale: fallback.efi from the shim package" has "$b/fallback.efi" 'fallback v2'
check "stale: MokManager.efi from the shim package" has "$b/MokManager.efi" 'mokmanager v2'
check "stale: no temporary file left" not compgen -G "$b/*.varanus-new"

tree current "$new"; run current; b=/fake/current/EFI/boot
check "current: exit 0, prints nothing" test "$rc:$out" = 0:
check "current: fallback.efi untouched" has "$b/fallback.efi" 'fallback v1'

tree foreign 'another system shim'; run foreign; b=/fake/foreign/EFI/boot
check "foreign: exit 0, prints nothing" test "$rc:$out" = 0:
check "foreign: bootx64.efi untouched" has "$b/bootx64.efi" 'another system shim'
check "foreign: fallback.efi untouched" has "$b/fallback.efi" 'fallback v1'

tree missing -; run missing
check "missing fallback: exit 0, prints nothing" test "$rc:$out" = 0:
check "missing fallback: EFI/boot not made (shim-install writes it)" test ! -e /fake/missing/EFI/boot

out=$(VARANUS_ESP=/fake/none VARANUS_EFI_SRC=$src "$fb" 2>&1); rc=$?
check "no ESP: exit 0, prints nothing" test "$rc:$out" = 0:
tree other "$old"; rm -r /fake/other/EFI/varanus; run other
check "ESP without EFI/varanus: exit 0, fallback untouched" test "$rc:$(cat /fake/other/EFI/boot/bootx64.efi)" = "0:$old"

# A failed copy: a directory where the temporary file goes makes the rename fail.
tree broken "$old"; mkdir /fake/broken/EFI/boot/bootx64.efi.varanus-new; run broken
check "failed copy: exit 0" test "$rc" = 0
check "failed copy: says it failed" grep -q '^varanus-efi-fallback: failed to refresh ' <<<"$out"
check "failed copy: bootx64.efi still the old one, whole" has /fake/broken/EFI/boot/bootx64.efi "$old"

# --- 2. The trigger under zypper, on the real /boot/efi (found as a mount point, no VARANUS_ESP).
check "control: /boot/efi is a mount point here" \
  test "$(stat -c %d /boot/efi)" != "$(stat -c %d /boot)"
printf 'LOADER_TYPE="grub2-efi"\nSECURE_BOOT="yes"\n' > /etc/sysconfig/bootloader
# The stub: shim's %posttrans runs it when %post flagged a reinit.
rm -f /sbin/update-bootloader
cat > /sbin/update-bootloader <<'EOF'
#!/bin/sh
echo "update-bootloader $*" >> /order
[ "$1" = --reinit ] && cp /usr/share/efi/x86_64/shim.efi /boot/efi/EFI/varanus/shim.efi
exit 0
EOF
chmod +x /sbin/update-bootloader
cur=/usr/share/efi/x86_64/shim.efi
e=/boot/efi/EFI; mkdir -p "$e/varanus" "$e/boot"
# stale: openSUSE's shim from before the update (still carries the CA string).
{ cat "$cur"; echo stale; } > /stale.efi
# reset <EFI/varanus content>: stale fallback files, a fresh order log.
reset() { cp "$1" "$e/varanus/shim.efi"; cp /stale.efi "$e/boot/bootx64.efi"
  echo 'fallback v1' > "$e/boot/fallback.efi"; rm -f /order; }

# zyp <description> <zypper args...>: run zypper, then check the reinit and the refreshed fallback.
zyp() {
  local d=$1; shift; reset /stale.efi
  out=$(zypper -n "$@" 2>&1); rc=$?
  check "$d: zypper exit $rc" test "$rc" = 0
  check "$d: shim's %posttrans ran update-bootloader --reinit" grep -qx 'update-bootloader --reinit' /order
  check "$d: the trigger refreshed the fallback (output)" grep -q 'varanus-efi-fallback: refreshed' <<<"$out"
  check "$d: bootx64.efi is the updated shim (trigger after the reinit)" same "$e/boot/bootx64.efi" "$cur"
  check "$d: fallback.efi from the shim package" same "$e/boot/fallback.efi" /usr/share/efi/x86_64/fallback.efi
  [ "$rc" = 0 ] || echo "$out" | tail -20
}
zyp "zypper in -f shim" in -f -y --no-recommends shim
ZYPP_SINGLE_RPMTRANS=1 zyp "single rpm transaction" in -f -y --no-recommends shim
zyp "shim with a package after it" in -f -y --no-recommends shim after-shim
# shellcheck disable=SC2329  # called indirectly via check
order() { awk '/Installing: shim-/ {s=NR} /Installing: after-shim-/ {a=NR} END {exit !(s && a && s < a)}' <<<"$out"; }
check "shim with a package after it: rpm installed shim first" order
[ "$fail" = 0 ] || grep -E 'Installing|script' <<<"$out"

# Control: a transaction without shim's files doesn't fire the trigger.
reset "$cur"; out=$(zypper -n in -f -y --no-recommends after-shim 2>&1); rc=$?
check "control: no shim in the transaction: zypper exit $rc" test "$rc" = 0
check "control: no shim in the transaction: fallback left stale" same "$e/boot/bootx64.efi" /stale.efi

[ "$fail" = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit "$fail"
