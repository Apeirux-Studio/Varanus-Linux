#!/bin/bash
# SPDX-License-Identifier: MIT
# add-branding task 5.1 (docs/research/branding.md "Look VM at four screen sizes"): the look VM
# booted at each screen size through a VGA device whose EDID prefers it. Per size: GRUB's menu
# and the boot splash (boot_check), the login screen and Plasma's splash (look_login), the
# desktop, then the lock screen and the About page (look_branding), and the boot time.
# Shots go to build-out/vm/look/sizes/<size>/. Needs the look VM with the build-out/ RPMs of
# varanus-branding, varanus-base and varanus-desktop-kde, and a user that SDDM preselects.
# Run from the repo root: tests/branding/vm-look-sizes.sh
#   SIZES="1920x1080 ..." (default: 1024x768 1920x1080 2560x1080 3840x2160), LOOK_USER=user (wsize).
# The sourced checks call these functions and read these variables:
# shellcheck disable=SC2329,SC2034
set -uo pipefail
# shellcheck disable=SC1091
. build-out/vm/look/env.sh
USERNAME=${LOOK_USER:-wsize} USERPW=varanustest ENCRYPT=0 fails=0
LOOK=$W
SIZES=${SIZES:-1024x768 1920x1080 2560x1080 3840x2160}

ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
wait_long_ssh() { wait_ssh 2>/dev/null || wait_ssh; }
as_user() { g "systemd-run --user -M $USERNAME@ --pipe --wait -q -- $*" </dev/null; }
greeter_up() { g "pgrep -u sddm -f greeter" >/dev/null 2>&1; }
plasma_up() { g "pgrep -u $USERNAME -x plasmashell" >/dev/null 2>&1; }
# shellcheck source=tests/installer/boot-check.sh
. tests/installer/boot-check.sh
# shellcheck source=tests/installer/look-check.sh
. tests/installer/look-check.sh

# up_res WIDTH HEIGHT: the look VM with a VGA device whose EDID prefers WIDTHxHEIGHT. The
# sockets and serial log stay in the look VM's folder; screenshots go to $W (per size).
up_res() {
  qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 8 -m 6G \
    -drive if=pflash,format=raw,readonly=on,file="$OVMF/ovmf-x86_64-4m-code.bin" \
    -drive if=pflash,format=raw,file="$LOOK/vars.bin" -drive file="$LOOK/disk.qcow2",if=virtio \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
    -display none -vga none -device VGA,edid=on,xres="$1",yres="$2",vgamem_mb=128 \
    -device qemu-xhci -device usb-tablet \
    -serial file:"$LOOK/serial.log" -monitor unix:"$LOOK/mon.sock",server,nowait \
    -qmp unix:"$LOOK/qmp.sock",server,nowait -daemonize -pidfile "$LOOK/qemu.pid"
}
# QEMU removes its pidfile when it exits.
running() { local p; p=$(cat "$LOOK/qemu.pid" 2>/dev/null); [ -n "$p" ] && [ -e "/proc/$p" ]; }
down() {
  W=$LOOK g "systemctl poweroff" 2>/dev/null
  for _ in $(seq 60); do running || return 0; sleep 1; done
  W=$LOOK stop_vm
}
# The sourced checks write to $W and talk to $W/mon.sock: link the sockets into each size's folder.
use_dir() {
  W=$LOOK/sizes/$1; rm -rf "$W"; mkdir -p "$W"
  local f
  for f in mon.sock qmp.sock serial.log key; do ln -s "$(realpath "$LOOK")/$f" "$W/$f"; done
}

running && down
for s in $SIZES; do
  [[ $s =~ ^[0-9]+x[0-9]+$ ]] || { echo "bad size $s"; exit 2; }
  echo "== $s"
  use_dir "$s"
  : > "$LOOK/serial.log"
  up_res "${s%x*}" "${s#*x}"
  timeout 60 bash -c "until grep -aq 'BdsDxe: starting' '$LOOK/serial.log'; do sleep 0.2; done"
  boot_check boot 0 || { bad "$s: no ssh after the boot"; down; continue; }
  g "cat /sys/class/drm/card*-*/modes 2>/dev/null | head -1; systemd-analyze 2>/dev/null | head -1;
     stat -c '%s %n' /boot/initrd-\$(uname -r)" > "$W/boot.txt"
  echo "    $(tr '\n' ';' < "$W/boot.txt")"
  if wait_for 120 greeter_up; then
    look_login "$s"
    if wait_for 180 plasma_up; then
      sleep 30; shot "$s-plasma"; magick "$W/$s-plasma.ppm" "$W/$s-plasma.png" 2>/dev/null
      panels=$(g "cat /home/$USERNAME/.config/plasma-org.kde.plasma.desktop-appletsrc" | python3 -I tests/installer/look_vm.py panels)
      look_branding "$s" "$panels"
    else
      bad "$s: no plasmashell for $USERNAME"; shot "$s-no-plasma"
    fi
  else
    bad "$s: no SDDM greeter"
  fi
  for f in "$W"/*.ppm; do [ -e "$f" ] && magick "$f" "${f%.ppm}.png" && rm -f "$f"; done
  reboot_installed reboot
  down
done
echo "== $fails failure(s); shots in $LOOK/sizes/"
exit $((fails > 0))
