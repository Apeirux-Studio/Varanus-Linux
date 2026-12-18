#!/bin/bash
# SPDX-License-Identifier: MIT
# add-branding task 1.3 (docs/research/branding.md "Plymouth in a VM"): boot the look VM on
# kernel-default and kernel-cachyos without Plymouth, then with plymouth + the spinner theme;
# record initrd sizes and systemd-analyze, take boot screenshots, and test Esc on the splash.
# Needs the look VM running on a fresh overlay (build-out/vm/look/: reset disk.qcow2, then
# `. build-out/vm/look/env.sh && up && wait_ssh`). Run from the repo root:
#   tests/branding/vm-plymouth.sh            (PART=esc: only the Esc check, Plymouth installed)
set -uo pipefail
# shellcheck disable=SC1091
. build-out/vm/look/env.sh
SHOTS=$W/shots/plymouth; mkdir -p "$SHOTS"
RUNS=${RUNS:-2}

entry_id() {  # entry_id default|cachyos -> "submenu>entry" for grub2-reboot
  g "awk -v k='$1' -F\"'\" '/^submenu/{s=\$4} /^\\tmenuentry/ && \$0 ~ \"-\"k\"-advanced\" {print s\">\"\$4; exit}' /boot/grub2/grub.cfg"
}
# boot_shots NAME SECONDS: screenshots every second from the firmware start
boot_shots() {
  local i
  for ((i = 0; i < $2; i++)); do shot "bs-$i"; sleep 0.5; done
  for ((i = 0; i < $2; i++)); do
    [ -f "$W/bs-$i.ppm" ] && magick "$W/bs-$i.ppm" "$SHOTS/$1-$(printf %02d "$i").png" && rm -f "$W/bs-$i.ppm"
  done
}
# boot_kernel LABEL KERNEL: reboot into KERNEL, screenshots of the first boot only
boot_kernel() {
  local id n r
  id=$(entry_id "$2"); n=$(firmware_starts)
  g "grub2-reboot '$id'"
  g systemctl reboot
  timeout 120 bash -c "until [ \$(grep -ac 'BdsDxe: starting' '$W/serial.log') -gt $n ]; do sleep 0.2; done"
  [ "$3" = shots ] && boot_shots "$1-$2" 30
  wait_ssh || return 1
  r=$(g "systemctl is-system-running --wait >/dev/null; uname -r; systemd-analyze | head -1")
  echo "  [$1 $2] -> $(echo "$r" | tr '\n' ' ')"
}
sizes() { g "for f in /boot/initrd-*; do echo \"  [\$1 initrd] \$f \$(stat -c %s \$f) B\"; done" | sed "s/\$1/$1/"; }
measure() {
  local k r
  sizes "$1"
  for k in default cachyos; do
    for ((r = 1; r <= RUNS; r++)); do boot_kernel "$1" "$k" "$([ "$r" = 1 ] && echo shots)"; done
  done
}

rpm_q() { g "rpm -q $*"; }
if [ "${PART:-all}" = all ]; then
echo "== baseline (no Plymouth)"
rpm_q plymouth | sed 's/^/  /'
measure noply

echo "== install plymouth, plymouth-dracut, plymouth-theme-spinner"
g "zypper -n -q in plymouth plymouth-dracut plymouth-theme-spinner >/dev/null 2>&1; echo rc=\$?"
rpm_q -a "'plymouth*'" | sort | sed 's/^/  /'
g "plymouth-set-default-theme -R spinner && dracut -q -f --regenerate-all; echo theme=\$(plymouth-set-default-theme)"
measure spinner
fi

echo "== Esc during a real boot (a test unit holds the splash for 20 s before the login screen)"
g "printf '[Unit]\nBefore=display-manager.service plymouth-quit.service plymouth-quit-wait.service\n[Service]\nType=oneshot\nExecStart=/usr/bin/sleep 20\n[Install]\nWantedBy=multi-user.target\n' > /etc/systemd/system/zz-hold-splash.service && systemctl enable -q zz-hold-splash.service"
n=$(firmware_starts); g "grub2-reboot '$(entry_id default)'"; g systemctl reboot
timeout 120 bash -c "until [ \$(grep -ac 'BdsDxe: starting' '$W/serial.log') -gt $n ]; do sleep 0.2; done"
sleep 16; shot esc-0
keys esc; sleep 2; shot esc-1
keys esc; sleep 2; shot esc-2
wait_ssh && g "systemctl disable -q zz-hold-splash.service; rm /etc/systemd/system/zz-hold-splash.service"
for n in esc-0 esc-1 esc-2; do
  magick "$W/$n.ppm" "$SHOTS/$n.png" && rm -f "$W/$n.ppm"
  echo "  [$n] colors=$(magick "$SHOTS/$n.png" -format %k info:)"
done
echo "  screenshots in $SHOTS"
g "systemctl poweroff" || true
