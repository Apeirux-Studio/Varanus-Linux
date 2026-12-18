#!/bin/bash
# SPDX-License-Identifier: MIT
# add-branding task 1.4 (docs/research/branding.md "Watermark scaling"): a copy of the spinner
# theme with a test watermark (fine lines and text), shown at several screen sizes and device
# scales; full-screen shots and 100% crops of the watermark go to build-out/vm/look/shots/scale/.
# Needs the look VM with Plymouth installed (tests/branding/vm-plymouth.sh), powered off.
# Run from the repo root: tests/branding/vm-plymouth-scale.sh
set -uo pipefail
# shellcheck disable=SC1091
. build-out/vm/look/env.sh
SHOTS=$W/shots/scale; mkdir -p "$SHOTS"
WM=480x240

# up_res WIDTH HEIGHT: the look VM with a VGA device whose EDID prefers WIDTHxHEIGHT
up_res() {
  qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 8 -m 6G \
    -drive if=pflash,format=raw,readonly=on,file="$OVMF/ovmf-x86_64-4m-code.bin" \
    -drive if=pflash,format=raw,file="$W/vars.bin" -drive file="$W/disk.qcow2",if=virtio \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
    -display none -vga none -device VGA,edid=on,xres="$1",yres="$2",vgamem_mb=128 \
    -serial file:"$W/serial.log" -monitor unix:"$W/mon.sock",server,nowait \
    -qmp unix:"$W/qmp.sock",server,nowait -daemonize -pidfile "$W/qemu.pid"
}
down() { g "systemctl poweroff" 2>/dev/null; for _ in $(seq 30); do [ -e "/proc/$(cat "$W/qemu.pid" 2>/dev/null)" ] || return 0; sleep 1; done; stop_vm; }

# A test watermark: 1 px grid every 8 px, a circle, and text, white on transparent.
lines=(); for x in $(seq 0 8 479); do lines+=(-draw "line $x.5,0 $x.5,239"); done
magick -size "$WM" xc:none -fill none -stroke white -strokewidth 1 "${lines[@]}" \
  -draw "circle 360,120 360,30" -stroke none -fill white -pointsize 36 \
  -draw "text 20,130 'Varanus $WM'" "$W/watermark.png"

echo "== set up the vtest theme, a held splash and plymouth.debug"
up_res 1280 800; wait_ssh || exit 1
gput "$W/watermark.png"
g "set -e; t=/usr/share/plymouth/themes
  rm -rf \$t/vtest; cp -a \$t/spinner \$t/vtest; mv \$t/vtest/spinner.plymouth \$t/vtest/vtest.plymouth
  cp /root/watermark.png \$t/vtest/watermark.png
  sed -i -e 's|themes/spinner|themes/vtest|' -e 's|^WatermarkVerticalAlignment=.*|WatermarkVerticalAlignment=.5|' \
    -e 's|^Name=.*|Name=vtest|' \$t/vtest/vtest.plymouth
  printf '[Unit]\nBefore=display-manager.service plymouth-quit.service plymouth-quit-wait.service\n[Service]\nType=oneshot\nExecStart=/usr/bin/sleep 20\n[Install]\nWantedBy=multi-user.target\n' > /etc/systemd/system/zz-hold-splash.service
  systemctl enable -q zz-hold-splash.service
  grep -q plymouth.debug /etc/default/grub || sed -i 's|^GRUB_CMDLINE_LINUX_DEFAULT=\"|&plymouth.debug |' /etc/default/grub
  grub2-mkconfig -o /boot/grub2/grub.cfg >/dev/null 2>&1
  rm -f /etc/plymouth/plymouthd.conf.scale; plymouth-set-default-theme vtest; dracut -q -f --regenerate-all"
down

# run NAME WIDTH HEIGHT [DEVICESCALE]
run() {
  if [ -n "${4:-}" ]; then
    up_res 1280 800; wait_ssh || return 1
    g "printf '[Daemon]\nTheme=vtest\nDeviceScale=$4\n' > /etc/plymouth/plymouthd.conf; dracut -q -f --regenerate-all"
    down
  fi
  rm -f "$W/serial.log"; up_res "$2" "$3"
  timeout 120 bash -c "until grep -aq 'BdsDxe: starting' '$W/serial.log' 2>/dev/null; do sleep 0.2; done"
  sleep 15; shot "$1"; magick "$W/$1.ppm" "$SHOTS/$1.png"; rm -f "$W/$1.ppm"
  wait_ssh || return 1
  echo "  [$1] screenshot $(magick identify -format %wx%h "$SHOTS/$1.png")," \
    "$(g "systemctl is-system-running --wait >/dev/null; grep -ahoE 'Device scale is set to [0-9]+|screen (width|height) is [0-9]+ mm|DPI is [0-9.]+|using [0-9]+x[0-9]+ watermark centered at [0-9]+x[0-9]+ for [0-9]+x[0-9]+ screen' /var/log/plymouth-debug.log | sort -u | tr '\n' ';'")"
  # 100% crop of the screen's center, where the watermark sits (1100x600 device pixels)
  magick "$SHOTS/$1.png" -gravity center -crop 1100x600+0+0 +repage "$SHOTS/$1-crop.png"
  if [ -n "${4:-}" ]; then g "rm -f /etc/plymouth/plymouthd.conf; plymouth-set-default-theme vtest; dracut -q -f --regenerate-all"; fi
  down
}

echo "== runs"
run fhd 1920 1080
run uhd 3840 2160
run uhd-scale2 3840 2160 2
run qhd 2560 1440
echo "  screenshots in $SHOTS"
