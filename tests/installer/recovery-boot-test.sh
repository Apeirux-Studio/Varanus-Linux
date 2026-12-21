#!/bin/bash
# SPDX-License-Identifier: MIT
# Boot a recovery entry of a system that tests/installer/agama-vm-test.sh installed (openspec
# change add-flat-boot-menu, task 3.2): the entry under the highlighted one in GRUB's flat menu.
# Checks that the kernel gets `single nomodeset`, takes screenshots of the text output, and
# records what single-user mode does with the installer's locked root account.
# Works on an overlay of the finished run's disk and a copy of its UEFI vars, so that run's
# files stay as they are. Run from the repo root, after the install test has ended:
#   [SECUREBOOT=0] tests/installer/recovery-boot-test.sh
# Logs and screenshots: build-out/vm/recovery-run[-nosb]/. Results: docs/research/boot-default.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
fails=0
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }

SB=${SECUREBOOT:-1}
PORT=${PORT:-2224}
SRC=build-out/vm/agama-run W=build-out/vm/recovery-run
[ "$SB" = 1 ] || { SRC=$SRC-nosb; W=$W-nosb; }
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
[ -f "$SRC/disk.qcow2" ] || { echo "no $SRC/disk.qcow2: run tests/installer/agama-vm-test.sh first"; exit 1; }
[ -e "$SRC/qemu.pid" ] && { echo "$SRC/qemu.pid exists: the install test is still using the disk"; exit 1; }
code=$OVMF/ovmf-x86_64-4m-code.bin; [ "$SB" = 1 ] && code=$OVMF/ovmf-x86_64-ms-4m-code.bin

rm -rf "$W"; mkdir -p "$W"
cp "$SRC/vars.bin" "$SRC/key" "$W/" || exit 1
qemu-img create -q -f qcow2 -b "$(realpath "$SRC/disk.qcow2")" -F qcow2 "$W/disk.qcow2" || exit 1
png() { shot "$1"; magick "$W/$1.ppm" "$W/$1.png" && rm -f "$W/$1.ppm"; }
wait_menu() {   # $1: how many GRUB menus the serial console must have shown
  timeout 180 bash -c "until [ \$(grep -ac \"press 't'\" '$W/serial.log') -ge $1 ]; do sleep 0.3; done" \
    || { bad "no GRUB menu on the serial console in 180 s"; png no-grub; exit 1; }
  sleep 2
}

qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 4 -m 6G \
  -drive if=pflash,format=raw,readonly=on,file="$code" \
  -drive if=pflash,format=raw,file="$W/vars.bin" -drive file="$W/disk.qcow2",if=virtio \
  -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
  -display none -vga std -serial file:"$W/serial.log" \
  -monitor unix:"$W/mon.sock",server,nowait -daemonize -pidfile "$W/qemu.pid" || exit 1
trap stop_vm EXIT

echo "== recovery entry (Secure Boot: $SB)"
wait_menu 1
png grub-default
keys down; png grub-recovery
keys ret
for t in 5 10 20 30 45 60; do sleep $((t - ${last:-0})); last=$t; png "recovery-${t}s"; done
echo "  CHECK $W/grub-recovery.png (a recovery entry highlighted) and $W/recovery-*s.png (text output)"
g true 2>/dev/null && echo "  60 s after Enter in GRUB: ssh is up, so the boot didn't stop in single-user mode" \
  || echo "  60 s after Enter in GRUB: no ssh"

# With root locked, sulogin may only offer "Press Enter to continue".
echo "== Enter at the console"
keys ret
for _ in $(seq 40); do g true 2>/dev/null && break; sleep 3; done
png after-enter
if g true 2>/dev/null; then
  echo "  ssh is up after Enter: the boot went on"
  sleep 20; png after-enter-20s
  boot=0
else
  echo "  no ssh 2 min after Enter: the boot stays in single-user mode; reset, normal boot, then its journal"
  n=$(grep -ac "press 't'" "$W/serial.log")
  mon system_reset; wait_menu $((n + 1)); wait_ssh || { bad "no ssh on the normal boot after it"; exit 1; }
  boot=-1
fi
cmdline=$(g "journalctl -k -b $boot -o cat --no-pager | grep -m1 '^Command line:'")
echo "  $cmdline"
[[ " $cmdline " == *" single "* ]] && ok "the command line has single" || bad "no single on the command line"
[[ " $cmdline " == *" nomodeset "* ]] && ok "the command line has nomodeset" || bad "no nomodeset on the command line"
g "journalctl -b $boot --no-pager" > "$W/recovery-journal.log" 2>&1
echo "  root's password state: $(g "passwd -S root")"
echo "  rescue mode in the journal:"
grep -iE 'rescue|sulogin|single-user|root account is locked' "$W/recovery-journal.log" | head -20 | sed 's/^/    /'
echo "  display drivers in the journal:"
grep -E 'kernel: .*(simpledrm|efifb|fb0|\[drm\] Initialized)' "$W/recovery-journal.log" | head -10 | sed 's/^/    /'
if [ "$boot" = 0 ]; then
  echo "  kernel $(g uname -r), system $(g "systemctl is-system-running"), graphical.target $(g "systemctl is-active graphical.target"), display-manager $(g "systemctl is-active display-manager.service")"
fi
echo "fails: $fails (logs and screenshots in $W)"
exit "$fails"
