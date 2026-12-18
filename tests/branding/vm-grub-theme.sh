#!/bin/bash
# SPDX-License-Identifier: MIT
# add-branding task 1.5 (docs/research/branding.md "GRUB theme fonts"): a test GRUB theme with
# Noto Sans .pf2 fonts at 16, 20 and 24 px (all three shown at once as labels, the menu in 20),
# a PNG background and a PNG highlight. Screenshots of the menu at 1920x1080 and 3840x2160 with
# Secure Boot off and on (OVMF with Microsoft keys) go to build-out/vm/look/shots/grub/.
# Each run also types `lsfonts` at GRUB's command line: with Secure Boot on, the signed GRUB
# refuses every font file ("prohibited by secure boot policy") and only its built-in font is there.
# Needs the look VM running (build-out/vm/look/env.sh: up && wait_ssh). Run from the repo root:
#   tests/branding/vm-grub-theme.sh            (PART=runs: only the runs, theme already set up)
set -uo pipefail
# shellcheck disable=SC1091
. build-out/vm/look/env.sh
SHOTS=$W/shots/grub; mkdir -p "$SHOTS"
T=/boot/grub2/themes/vtest

# Background: navy with a 1 px grid every 40 px and a teal band, so scaling shows.
magick -size 1920x1080 xc:'#060b12' -fill none -stroke '#1a2836' \
  -draw "path '$(for x in $(seq 0 40 1919); do printf 'M %s.5,0 L %s.5,1079 ' "$x" "$x"; done)'" \
  -stroke none -fill '#0b7285' -draw 'rectangle 0,1000 1919,1007' "$W/vtest-bg.png"
# Highlight for the selected entry (a 9-slice set needs only the center piece for this test).
# GRUB reads only truecolor PNGs: a palette or grayscale PNG is skipped, so force PNG32.
magick -size 8x8 xc:'#12a4bc' "PNG32:$W/vtest-sel_c.png"

if [ "${PART:-all}" = all ]; then
echo "== test theme $T"
gput "$W/vtest-bg.png" "$W/vtest-sel_c.png"
g "set -e
  mkdir -p $T; cp /root/vtest-bg.png $T/background.png; cp /root/vtest-sel_c.png $T/select_c.png
  f=\$(fc-match -f '%{file}' 'Noto Sans'); echo \"  font file \$f\"
  for s in 16 20 24; do grub2-mkfont -s \$s -o $T/notosans-\$s.pf2 \"\$f\"; done
  cat > $T/theme.txt <<'EOF'
title-text: \"\"
desktop-image: \"background.png\"
desktop-image-scale-method: \"crop\"
desktop-color: \"#060b12\"
terminal-font: \"Noto Sans Regular 16\"
+ boot_menu {
  left = 10%
  top = 15%
  width = 45%
  height = 60%
  item_font = \"Noto Sans Regular 20\"
  item_color = \"#dae4ec\"
  selected_item_color = \"#060b12\"
  selected_item_pixmap_style = \"select_*.png\"
  item_height = 36
  item_spacing = 4
  scrollbar = false
}
+ label { left = 60% top = 15% width = 38% height = 30 font = \"Noto Sans Regular 16\" color = \"#dae4ec\" text = \"16 px: Varanus, with Linux 7.3.8-1-cachyos\" }
+ label { left = 60% top = 15%+50 width = 38% height = 34 font = \"Noto Sans Regular 20\" color = \"#dae4ec\" text = \"20 px: Varanus, with Linux 7.3.8-1-cachyos\" }
+ label { left = 60% top = 15%+100 width = 38% height = 40 font = \"Noto Sans Regular 24\" color = \"#dae4ec\" text = \"24 px: Varanus, with Linux 7.3.8-1-cachyos\" }
+ label { left = 10% top = 80% width = 80% height = 30 font = \"Noto Sans Regular 16\" color = \"#6a8599\" align = \"center\" text = \"Enter: boot   e: edit   c: command line\" }
EOF
  sed -i -e '/^GRUB_THEME=/d' -e 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=-1/' /etc/default/grub
  echo 'GRUB_THEME=\"$T/theme.txt\"' >> /etc/default/grub
  grub2-set-default \"\$(awk -F\"'\" '/^submenu/{s=\$4} /^\\tmenuentry/ && /-default-advanced/ {print s\">\"\$4; exit}' /boot/grub2/grub.cfg)\"
  grub2-mkconfig -o /boot/grub2/grub.cfg >/dev/null 2>&1
  grep -E 'loadfont|theme' /boot/grub2/grub.cfg | sed 's/^/  cfg: /'"
g "systemctl poweroff"; for _ in $(seq 30); do [ -e "/proc/$(cat "$W/qemu.pid" 2>/dev/null)" ] || break; sleep 1; done
stop_vm
fi

# up_grub SB WIDTH HEIGHT: the look VM, firmware with (SB=1) or without Microsoft keys,
# a VGA device whose EDID prefers WIDTHxHEIGHT.
up_grub() {
  local code=$OVMF/ovmf-x86_64-4m-code.bin vars=$W/vars.bin
  if [ "$1" = 1 ]; then
    code=$OVMF/ovmf-x86_64-ms-4m-code.bin vars=$W/vars-sb.bin
    [ -f "$vars" ] || cp "$OVMF/ovmf-x86_64-ms-4m-vars.bin" "$vars"
  fi
  rm -f "$W/serial.log"
  qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 8 -m 6G \
    -drive if=pflash,format=raw,readonly=on,file="$code" -drive if=pflash,format=raw,file="$vars" \
    -drive file="$W/disk.qcow2",if=virtio \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
    -display none -vga none -device VGA,edid=on,xres="$2",yres="$3",vgamem_mb=128 \
    -serial file:"$W/serial.log" -monitor unix:"$W/mon.sock",server,nowait \
    -qmp unix:"$W/qmp.sock",server,nowait -daemonize -pidfile "$W/qemu.pid"
}

# run NAME SB WIDTH HEIGHT: screenshot of the menu and of `lsfonts`, then boot kernel-default
# (Enter opens the submenu, Enter again boots the saved entry) and read the Secure Boot state.
# GRUB says "press 't'" on the serial console once its menu is up; on the first boot with fresh
# Microsoft-key vars, shim's fallback first adds the boot entry and resets.
run() {
  up_grub "$2" "$3" "$4"
  timeout 180 bash -c "until grep -aq \"press 't'\" '$W/serial.log' 2>/dev/null; do sleep 0.2; done"
  # The first frame can show the built-in font before the theme's fonts are in: wait.
  sleep 10; shot "$1"; magick "$W/$1.ppm" "$SHOTS/$1.png"; rm -f "$W/$1.ppm"
  keys c; sleep 1; typetext "loadfont /boot/grub2/themes/vtest/notosans-20.pf2"; keys ret; typetext lsfonts; keys ret; sleep 2
  shot "$1-fonts"; magick "$W/$1-fonts.ppm" "$SHOTS/$1-fonts.png"; rm -f "$W/$1-fonts.ppm"
  keys esc; sleep 1; keys ret; sleep 1; keys ret
  if wait_ssh; then
    echo "  [$1] screen $(magick identify -format %wx%h "$SHOTS/$1.png"), colors $(magick "$SHOTS/$1.png" -format %k info:)," \
      "$(g "uname -r; mokutil --sb-state | head -1" | tr '\n' ' ')"
    g "systemctl poweroff"; for _ in $(seq 30); do [ -e "/proc/$(cat "$W/qemu.pid" 2>/dev/null)" ] || break; sleep 1; done
  else
    echo "  [$1] screen $(magick identify -format %wx%h "$SHOTS/$1.png"), no ssh after Enter"
  fi
  stop_vm
}

echo "== runs"
run fhd 0 1920 1080
run uhd 0 3840 2160
run fhd-sb 1 1920 1080
run uhd-sb 1 3840 2160
echo "  screenshots in $SHOTS"
