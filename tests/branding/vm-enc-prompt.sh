#!/bin/bash
# SPDX-License-Identifier: MIT
# Experiment (roadmap "Encrypted boot look"): can GRUB's disk-password prompt be themed from the
# EFI partition, and what rewrites the EFI partition's grub.cfg?
# On an encrypted install (Agama's layout, /boot inside the LUKS2 root), shim-install writes a
# small grub.cfg next to grub.efi that runs `cryptomount` and then sources /boot/grub2/grub.cfg;
# the theme lives inside the encrypted root, so the prompt is plain text. This script:
#   1. baseline: boots the installed disk, screenshot of the prompt, dumps the EFI grub.cfg files,
#      /etc/default/grub's crypto and distributor lines, the boot entries and what calls
#      shim-install in the shim and grub2 scriptlets;
#   2. themed: copies the theme's background next to each EFI grub.cfg and puts gfxterm lines
#      in front of cryptomount (GRUB's built-in Unifont: the signed GRUB refuses font files with
#      Secure Boot on, docs/research/branding.md task 1.5); screenshot with Secure Boot on;
#   3. the same with Secure Boot off (fresh firmware vars: the fallback EFI/BOOT path);
#      Result 2026-12-27: Tumbleweed's grub.efi lacks gfxterm_background, so the screenshot shows
#      "can't find command `background_image'" on black (no `clear`, so the error stays visible);
#   4. rewrites: after update-bootloader --refresh, --reinit and forced reinstalls of shim and
#      grub2-x86_64-efi, are our lines and files still there?
# Input: an ENCRYPT=1 run of tests/installer/agama-vm-test.sh (Secure Boot on), which leaves
# build-out/vm/agama-run-enc/{disk.qcow2,vars.bin,key}; that disk is used through an overlay and
# stays unchanged. Needs network for the reinstalls.
# Usage: tests/branding/vm-enc-prompt.sh      Logs and screenshots: build-out/vm/enc-prompt/
# Results: docs/research/branding.md "Themed disk password prompt".
{
set -uo pipefail
SRC=${SRC:-build-out/vm/agama-run-enc}
W=build-out/vm/enc-prompt
PORT=${PORT:-2224}
OVMF=${OVMF:-build-out/vm/ovmf}
USERPW=varanustest   # agama-vm-test.sh's throwaway user and disk password
for f in disk.qcow2 vars.bin key; do
  [ -f "$SRC/$f" ] || { echo "missing $SRC/$f: run ENCRYPT=1 tests/installer/agama-vm-test.sh"; exit 1; }
done
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
rm -rf "$W"; mkdir -p "$W"
qemu-img create -q -f qcow2 -b "$(realpath "$SRC/disk.qcow2")" -F qcow2 "$W/disk.qcow2"
cp "$SRC/key" "$W/key"; chmod 600 "$W/key"

up() {   # $1: 1 = Secure Boot (the install's vars, MOK enrolled), 0 = plain OVMF, fresh vars
  local code
  if [ "$1" = 1 ]; then code=$OVMF/ovmf-x86_64-ms-4m-code.bin; cp "$SRC/vars.bin" "$W/vars.bin"
  else code=$OVMF/ovmf-x86_64-4m-code.bin; cp "$OVMF/ovmf-x86_64-4m-vars.bin" "$W/vars.bin"; fi
  : > "$W/serial.log"
  qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 4 -m 4G \
    -drive if=pflash,format=raw,readonly=on,file="$code" \
    -drive if=pflash,format=raw,file="$W/vars.bin" \
    -drive file="$W/disk.qcow2",if=virtio \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
    -display none -vga std -serial file:"$W/serial.log" \
    -monitor unix:"$W/mon.sock",server,nowait -daemonize -pidfile "$W/qemu.pid" || exit 1
  trap stop_vm EXIT
}
down() { g systemctl poweroff 2>/dev/null; for _ in $(seq 60); do [ -e "/proc/$(cat "$W/qemu.pid" 2>/dev/null)" ] || break; sleep 1; done; stop_vm; }
# answer <name>: wait for the prompt, screenshot it, type the password, wait for ssh.
# The plain prompt shows on the serial console; under gfxterm nothing does, so after 20 s
# the password is typed anyway (shim and GRUB take about 3 s).
answer() {
  local n=$1 off=${2:-0} i
  for ((i = 0; i < 40; i++)); do
    grep -aq 'Enter passphrase for' <<<"$(tail -c +"$((off + 1))" "$W/serial.log" | tr -d '\0')" && break
    sleep 0.5
  done
  echo "  [$n] serial shows the prompt: $([ "$i" -lt 40 ] && echo yes || echo no)"
  sleep 2; shot "$n-prompt"; magick "$W/$n-prompt.ppm" "$W/$n-prompt.png" && rm -f "$W/$n-prompt.ppm"
  typetext "$USERPW"; keys ret
  sleep 3; shot "$n-after"; magick "$W/$n-after.ppm" "$W/$n-after.png" && rm -f "$W/$n-after.ppm"
  if wait_ssh >/dev/null 2>&1; then echo "  [$n] -> password accepted, system up ($(g uname -r))"; return 0; fi
  echo "  [$n] -> no ssh after the password (screens in $W)"; return 1
}
reboot_to() {   # $1: name
  local off fw; off=$(stat -c %s "$W/serial.log"); fw=$(firmware_starts)
  g systemctl reboot
  timeout 120 bash -c "until [ \$(grep -ac 'BdsDxe: starting' '$W/serial.log') -gt $fw ]; do sleep 0.2; done"
  answer "$1" "$off"
}
cfgs() { g "ls /boot/efi/EFI/*/grub.cfg"; }
sums() { g "stat -c '%y %n' /boot/efi/EFI/*/grub.cfg; md5sum /boot/efi/EFI/*/grub.cfg; ls /boot/efi/EFI/*/varanus 2>/dev/null" | sed 's/^/    /'; }
ours() { local c n=0 t=0; for c in $(cfgs); do t=$((t + 1)); g "grep -q '^# varanus-prompt' $c" && n=$((n + 1)); done; echo "$n of $t"; }

# The gfxterm lines, written in front of each EFI grub.cfg; the files next to it.
apply() {
  # shellcheck disable=SC2016  # expands in the guest
  g 'set -e
    t=/usr/share/grub2/themes/varanus
    bg=$(sed -n "s/^desktop-image *: *\"\(.*\)\"/\1/p" $t/theme.txt | head -1)
    for c in /boot/efi/EFI/*/grub.cfg; do
      d=$(dirname "$c")
      mkdir -p "$d/varanus"; cp "$t/$bg" "$d/varanus/background.png"
      grep -q "^# varanus-prompt" "$c" && continue
      { cat <<"EOF"
# varanus-prompt (tests/branding/vm-enc-prompt.sh)
insmod all_video
insmod gfxterm
insmod png
set gfxmode=auto
terminal_output gfxterm
background_image $prefix/varanus/background.png
set color_normal=white/black
echo "prefix=$prefix"
echo "Varanus OS: type the disk password"
EOF
        cat "$c"; } > "$c.new" && mv "$c.new" "$c"
    done
    echo "background: $bg"'
}

echo "== 1. baseline, Secure Boot on"
up 1
timeout 120 bash -c "until grep -aq 'BdsDxe: starting' '$W/serial.log'; do sleep 0.2; done"
answer base-sb || exit 1
for c in $(cfgs); do echo "  --- $c"; g "cat $c" | sed 's/^/    /'; done
echo "  --- EFI partition"; g "find /boot/efi -maxdepth 3 | sort" | sed 's/^/    /'
echo "  --- /etc/default/grub"; g "grep -E '^GRUB_(DISTRIBUTOR|ENABLE_CRYPTODISK|TERMINAL|GFXMODE|THEME|TPM2)' /etc/default/grub" | sed 's/^/    /'
echo "  --- boot entries"; g "efibootmgr" | sed 's/^/    /'
echo "  --- packages"; g "rpm -q shim grub2 grub2-x86_64-efi perl-Bootloader grub2-branding-varanus" | sed 's/^/    /'
echo "  --- scriptlets that run update-bootloader or shim-install"
g "rpm -q --scripts shim grub2-x86_64-efi grub2 2>/dev/null | grep -nE 'scriptlet|update-bootloader|shim-install|pbl'" | sed 's/^/    /'
echo "  --- theme"; g "ls /usr/share/grub2/themes/varanus; grep -E 'desktop-image|font' /usr/share/grub2/themes/varanus/theme.txt" | sed 's/^/    /'

echo "== 2. themed prompt, Secure Boot on"
apply | sed 's/^/  /'
echo "  our lines in: $(ours)"
reboot_to themed-sb

echo "== 3. themed prompt, Secure Boot off (fresh vars, fallback path)"
down; up 0
timeout 120 bash -c "until grep -aq 'BdsDxe: starting' '$W/serial.log'; do sleep 0.2; done"
answer themed-nosb
g "mokutil --sb-state" 2>&1 | sed 's/^/  /'

echo "== 4. what rewrites the EFI grub.cfg"
echo "  before:"; sums
for step in "update-bootloader --refresh" "update-bootloader --reinit" \
            "zypper -n -q in -f shim" "zypper -n -q in -f grub2-x86_64-efi"; do
  g "$step" > "$W/step.log" 2>&1; rc=$?
  echo "  [$step] (exit $rc) -> our lines in $(ours)"; sums
  apply >/dev/null
done
echo "  boot after the last re-apply:"
reboot_to themed-final
down
echo "done; screenshots in $W"
exit 0
}
