#!/bin/bash
# SPDX-License-Identifier: MIT
# add-release-package task 6.3: varanus-release's EFI fallback refresh (design D5, docs/decisions.md
# "EFI fallback refresh") with the real shim and update-bootloader, on a disk that
# tests/installer/agama-vm-test.sh installed and kept. tests/release/efi-fallback-test.sh covers
# the same in a container with a stub update-bootloader.
#   1. Stale: EFI/varanus/shim.efi and the firmware fallback EFI/boot/bootx64.efi become the other
#      openSUSE-signed shim binary of the installed package (shim.efi is the NX build, the package
#      also ships the non-NX one; both carry the CA string and boot), fallback.efi and
#      MokManager.efi get bytes appended. No older shim can be had: download.opensuse.org/history/
#      keeps about a month, and every snapshot in it has shim 16.1 with the same shim.efi.
#   2. `zypper -n in -f shim` (from repo-oss): shim's %posttrans `update-bootloader --reinit` must put the
#      package's shim back in EFI/varanus, and our trigger, running after it, must copy that to
#      the fallback, with fallback.efi and MokManager.efi from the package.
#   3. Every NVRAM boot entry deleted, reboot: the firmware finds only EFI/boot/bootx64.efi, shim
#      starts fallback.efi, which makes `varanus-secureboot` again from EFI/varanus/boot.csv; the
#      system comes up (Secure Boot still on, when on). Then `update-bootloader --reinit` brings
#      back the non-NX entry that fallback.efi doesn't make.
# Run with no VM running, from the repo root (about 6 min per disk):
#   [SECUREBOOT=0] tests/release/vm-fallback-test.sh > build-out/vm/fallback-test.out 2>&1
# SECUREBOOT=0 picks build-out/vm/agama-run-nosb, as agama-vm-test.sh does; the mirror
# (build-out/vm/varanus-mirror/) is served on MIRROR_PORT as the install used it. Needs network
# (zypper fetches shim). Results: docs/research/release-package.md "EFI fallback in a VM".
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0
SB=${SECUREBOOT:-1}
W=build-out/vm/agama-run; [ "$SB" = 1 ] || W=build-out/vm/agama-run-nosb
PORT=${PORT:-2223}
MIRROR_PORT=${MIRROR_PORT:-8089}
OVMF=${OVMF:-build-out/vm/ovmf}
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
[ -f "$W/disk.qcow2" ] && [ -f "$W/vars.bin" ] || { echo "no kept disk in $W"; exit 1; }
p=$(cat "$W/qemu.pid" 2>/dev/null)
[ -n "$p" ] && [ -e "/proc/$p" ] && { echo "a VM already runs in $W"; exit 1; }
if [ "$SB" = 1 ]; then code=$OVMF/ovmf-x86_64-ms-4m-code.bin; else code=$OVMF/ovmf-x86_64-4m-code.bin; fi
srv=""
# shellcheck disable=SC2329  # run by the EXIT trap
cleanup() { g "systemctl poweroff" >/dev/null 2>&1; sleep 10; stop_vm; [ -n "$srv" ] && kill "$srv" 2>/dev/null; }
trap cleanup EXIT
if ! grep -q ":$MIRROR_PORT " <<<"$(ss -ltn)"; then
  python3 -m http.server --bind 127.0.0.1 --directory build-out/vm/varanus-mirror "$MIRROR_PORT" \
    > "$W/fallback-test.mirror.log" 2>&1 & srv=$!
fi
qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 4 -m 6G \
  -drive if=pflash,format=raw,readonly=on,file="$code" \
  -drive if=pflash,format=raw,file="$W/vars.bin" -drive file="$W/disk.qcow2",if=virtio \
  -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
  -display none -vga std -serial file:"$W/serial.log" \
  -monitor unix:"$W/mon.sock",server,nowait -daemonize -pidfile "$W/qemu.pid" || exit 1
wait_ssh 2>/dev/null || wait_ssh || { echo "the kept disk didn't boot"; exit 1; }
echo "== booted the kept disk in $W (Secure Boot $SB): $(g uname -r), $(g "rpm -q shim varanus-release" | tr '\n' ' ')"

pkg=/usr/share/efi/x86_64
e=/boot/efi/EFI
# hash <guest file>: its sha256, or "missing".
hash() { g "sha256sum < $1 2>/dev/null | cut -c1-64" | grep . || echo missing; }
# same <guest file> <guest file>
same() { [ "$(hash "$1")" = "$(hash "$2")" ] && [ "$(hash "$1")" != missing ]; }
sbstate() { g "mokutil --sb-state 2>&1 | head -1"; }
sb0=$(sbstate)
want="SecureBoot enabled"; [ "$SB" = 1 ] || want="SecureBoot disabled"
[ "$sb0" = "$want" ] && ok "control: mokutil: $sb0" || bad "control: mokutil: '$sb0', want '$want'"

echo "== 1. a stale fallback"
same $e/varanus/shim.efi $pkg/shim.efi && ok "control: EFI/varanus/shim.efi is the package's shim.efi" \
  || bad "control: EFI/varanus/shim.efi is not the package's shim.efi"
same $e/boot/bootx64.efi $e/varanus/shim.efi && ok "control: the fallback is current after the install" \
  || bad "control: the fallback differs from EFI/varanus/shim.efi after the install"
old=$pkg/shim.non-nx.efi
g "test -f $old" && ! same $old $pkg/shim.efi && ok "control: $old differs from shim.efi" \
  || bad "control: no $old that differs from shim.efi"
g "cp $old $e/varanus/shim.efi && cp $old $e/boot/bootx64.efi &&
   for f in fallback.efi MokManager.efi; do echo stale >> $e/boot/\$f; done && sync" \
  && ok "made EFI/varanus/shim.efi and bootx64.efi the non-NX shim, fallback.efi and MokManager.efi stale" \
  || bad "making the fallback stale"
g "grep -qaF 'openSUSE Secure Boot CA1' $e/boot/bootx64.efi" && ! same $e/boot/bootx64.efi $pkg/shim.efi \
  && ok "control: the stale fallback carries openSUSE's CA and differs from the package's shim" \
  || bad "control: the stale fallback is not an openSUSE shim that differs"
t0=$(g "date +%s")

echo "== 2. zypper -n in -f shim"
# Only from repo-oss: agama-vm-test.sh's varanus-local is unsigned, and its refresh stops at that.
out=$(g "LC_ALL=C zypper -n in -f --repo openSUSE:repo-oss shim 2>&1"); rc=$?
echo "$out" > "$W/fallback-zypper.log"
grep -E 'Installing|update-bootloader|varanus-efi-fallback|warning|error' <<<"$out" | sed 's/^/    zypper: /'
[ "$rc" = 0 ] && ok "zypper -n in -f shim: exit 0" || bad "zypper -n in -f shim: exit $rc: $(tail -5 <<<"$out" | tr '\n' ' ')"
grep -q 'varanus-efi-fallback: refreshed' <<<"$out" && ok "the trigger said it refreshed the fallback" \
  || bad "no 'varanus-efi-fallback: refreshed' in zypper's output"
same $e/varanus/shim.efi $pkg/shim.efi && ok "update-bootloader --reinit put shim.efi back in EFI/varanus" \
  || bad "EFI/varanus/shim.efi is not the package's shim.efi after the update"
same $e/boot/bootx64.efi $pkg/shim.efi && ok "bootx64.efi is the package's shim.efi (trigger ran after the reinit)" \
  || bad "bootx64.efi is not the package's shim.efi ($(same $e/boot/bootx64.efi $old && echo 'still the stale one' || echo other))"
for f in fallback.efi MokManager.efi; do
  same $e/boot/$f $pkg/$f && ok "EFI/boot/$f is the package's" || bad "EFI/boot/$f is not the package's"
done
grep -q 'varanus-new' <<<"$(g "ls $e/boot")" && bad "a temporary .varanus-new file left in EFI/boot" || ok "no temporary file left in EFI/boot"
t=$(g "journalctl --no-pager -o cat --since @$t0 -t varanus-efi-fallback")
sed 's/^/    journal: /' <<<"$t"
grep -q 'refreshed' <<<"$t" && ok "journal: varanus-efi-fallback logged the refresh" || bad "journal: no refresh logged"

echo "== 3. no NVRAM boot entries, reboot through the fallback"
g "efibootmgr" > "$W/fallback-efibootmgr-before.txt"
# shellcheck disable=SC2016  # expanded in the guest
g 'for b in $(efibootmgr | sed -n "s/^Boot\([0-9A-F]\{4\}\).*/\1/p"); do efibootmgr -q -b $b -B || exit 1; done' \
  && ok "deleted every Boot#### entry" || bad "deleting the boot entries"
t=$(g "efibootmgr")
grep -Eq '^Boot[0-9A-F]{4}' <<<"$t" && bad "entries left: $(grep -E '^Boot[0-9A-F]{4}' <<<"$t" | tr '\n' ';')" \
  || ok "control: efibootmgr lists no Boot#### entry"
sz=$(stat -c %s "$W/serial.log")
reboot_vm || wait_ssh || { bad "no ssh after the reboot"; echo "fails: $fails"; exit "$fails"; }
tail -c +"$((sz + 1))" "$W/serial.log" | tr -d '\r' > "$W/fallback-serial.log"
grep -a 'BdsDxe: starting' "$W/fallback-serial.log" | sed 's/^/    serial: /'
first=$(grep -a -m1 'BdsDxe: starting' "$W/fallback-serial.log")
[ -n "$first" ] && ! grep -qi 'varanus' <<<"$first" && ok "the firmware started a device entry first, not a varanus one" \
  || bad "first start after the reboot: '$first'"
echo "== up again: $(g uname -r)"
boot=$(g "efibootmgr -v")
echo "$boot" | grep -E '^Boot(Current|Order|[0-9A-F]{4})' | sed 's/^/    efibootmgr: /'
grep -Eq '^Boot[0-9A-F]{4}\*? varanus-secureboot\s.*\\EFI\\varanus\\shim\.efi' <<<"$boot" \
  && ok "fallback.efi made the varanus-secureboot entry for \\EFI\\varanus\\shim.efi again" \
  || bad "no varanus-secureboot entry after the fallback boot"
sb1=$(sbstate)
[ "$sb1" = "$want" ] && ok "mokutil after the fallback boot: $sb1" || bad "mokutil after the fallback boot: '$sb1'"
grep -Eq 'running|degraded' <<<"$(g "systemctl is-system-running --wait")" && ok "system up: $(g 'systemctl is-system-running')" \
  || bad "system state: $(g 'systemctl is-system-running')"

echo "== restore: update-bootloader --reinit"
g "update-bootloader --reinit" >/dev/null 2>&1 && ok "update-bootloader --reinit: exit 0" || bad "update-bootloader --reinit failed"
boot=$(g "efibootmgr -v")
echo "$boot" | grep -E '^Boot(Order|[0-9A-F]{4}\*? varanus)' | sed 's/^/    efibootmgr: /'
grep -Eq '^Boot[0-9A-F]{4}\*? varanus-secureboot-non-nx\s' <<<"$boot" && ok "the non-NX entry is back" \
  || bad "no varanus-secureboot-non-nx entry after the reinit"
same $e/boot/bootx64.efi $pkg/shim.efi && ok "the fallback is still current" || bad "the fallback changed with the reinit"
echo "fails: $fails"
exit "$fails"
