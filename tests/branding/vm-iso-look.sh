#!/bin/bash
# SPDX-License-Identifier: MIT
# Installer ISO boot look (openspec add-iso-branding, specs/boot-branding "Installer boot menu"
# and "Installer boot splash"; design.md D4). No install: three short boots of the ISO under
# QEMU/KVM + OVMF, Secure Boot on by default, with screenshots over the QEMU monitor.
#   - The ISO itself: grub.cfg sets the Varanus theme, the theme folder is on the ISO and
#     starfield isn't, /.signature is there, and the live initrd carries the varanus Plymouth
#     theme as its default (bsdtar reads the zstd cpio).
#   - default: GRUB's menu (themed at 500 colors or more, as boot_check), Enter, then a frame
#     about every second until gdm.service (the kiosk) is active. At least one splash frame,
#     and no text frame from the first splash frame on; the journal goes to default-journal.log.
#   - failsafe: Down, Enter: no splash frame, text on screen (few colors), until ssh or 180 s.
#   - text: `t` at the menu: the plain text menu (few colors).
# ssh comes from the OEMDRV pre script, as in tests/installer/agama-vm-test.sh; after ssh,
# agama-autoinstall is masked (the OEMDRV profile would start an install).
# Usage: ISO=build-out/vm/varanus-iso/<build>/varanus-installer*.iso [SECUREBOOT=0] \
#   [BOOTS="default failsafe text"] [KEEP=1] [CMDLINE="args"] [QEMU_EXTRA="args"] \
#   tests/branding/vm-iso-look.sh
# CMDLINE (for experiments) appends kernel arguments to the default entry in GRUB's editor
# (e, down to the linux line, End, type, Ctrl-x) instead of pressing Enter; the editor's
# screen is default-edit.png. QEMU_EXTRA (for experiments, split on spaces) adds QEMU
# arguments to every boot, e.g. an SMBIOS type 11 systemd credential with a unit drop-in.
# KEEP=1 leaves the last boot's VM running, for a look around over ssh (port $PORT, key
# $W/key); stop it with: kill "$(cat $W/qemu.pid)".
# Results: build-out/vm/iso-look{,-nosb}/: <boot>-menu.png, boot-<boot>/NNN.png and
# frames.txt (class, navy share, prompt pixels, colors). Check every shot by eye.
# Research note: docs/research/installer.md "ISO boot look".
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
{
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

ISO=${ISO:?ISO=path to the installer ISO}
[ -f "$ISO" ] || { echo "missing $ISO"; exit 1; }
SB=${SECUREBOOT:-1}
PORT=${PORT:-2244}
W=build-out/vm/iso-look; [ "$SB" = 1 ] || W=$W-nosb
BOOTS=${BOOTS:-default failsafe text}   # which boots to run
KEEP=${KEEP:-0}
CMDLINE=${CMDLINE:-}
read -ra qemu_extra <<<"${QEMU_EXTRA:-}"
TEXT_COLORS=64   # a text screen (GRUB's console menu, fbcon) has a handful of colors
# ...and is nearly black: mean (all channels) at most 0.055 on Build5.1's boot text and the
# Failsafe frames; the kiosk fading in (Build6.1, 63 colors) is 0.55.
TEXT_MEAN=0.25
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
# shellcheck disable=SC1091  # boot_frame and serial_since; sourced from the repo root
. tests/installer/boot-check.sh
if [ "$SB" = 1 ]; then
  code=$OVMF/ovmf-x86_64-ms-4m-code.bin vars=$OVMF/ovmf-x86_64-ms-4m-vars.bin
else
  code=$OVMF/ovmf-x86_64-4m-code.bin vars=$OVMF/ovmf-x86_64-4m-vars.bin
fi
rm -rf "$W" && mkdir -p "$W/oemdrv"
[ "$KEEP" = 1 ] || trap stop_vm EXIT
echo "== $(basename "$ISO"), secure boot: $SB, results in $W"

echo "== the ISO"
xorriso -osirrox on -indev "$ISO" -extract /boot/grub2/grub.cfg "$W/iso-grub.cfg" \
  -extract /boot/x86_64/loader/initrd "$W/initrd" >/dev/null 2>&1
# shellcheck disable=SC2016  # $root is GRUB's, matched literally
grep -qF 'set theme=($root)/boot/grub2/themes/varanus/theme.txt' "$W/iso-grub.cfg" \
  && ok "grub.cfg sets the theme themes/varanus/theme.txt" \
  || bad "grub.cfg theme lines: $(grep -E 'set theme=' "$W/iso-grub.cfg" | tr -s ' ' | tr '\n' ';')"
grep -q 'menuentry "Install Varanus KDE (x86_64)"' "$W/iso-grub.cfg" \
  && ok "grub.cfg entry Install Varanus KDE (x86_64)" || bad "no Install Varanus KDE entry ($W/iso-grub.cfg)"
bsdtar -tf "$ISO" > "$W/iso-files.txt" 2>/dev/null
grep -qx 'boot/grub2/themes/varanus/theme.txt' "$W/iso-files.txt" \
  && ok "the ISO has boot/grub2/themes/varanus/theme.txt" || bad "no themes/varanus/theme.txt on the ISO ($W/iso-files.txt)"
! grep -q 'starfield' "$W/iso-files.txt" && ok "no starfield on the ISO" \
  || bad "starfield on the ISO: $(grep -c starfield "$W/iso-files.txt") files"
grep -qx '.signature' "$W/iso-files.txt" && ok "the ISO has /.signature" || bad "no /.signature on the ISO"
echo "  ISO size: $(du -m "$(realpath "$ISO")" | cut -f1) MB, themes: $(sed -n 's#^boot/grub2/themes/\([^/]*\)$#\1#p' "$W/iso-files.txt" | tr '\n' ' ')"
bsdtar -tf "$W/initrd" > "$W/initrd-files.txt" 2>/dev/null
def=$(bsdtar -xOf "$W/initrd" usr/share/plymouth/plymouthd.defaults 2>/dev/null | sed -n 's/^Theme=//p')
themes=$(sed -n 's#^usr/share/plymouth/themes/\([^/]*\)/.*\.plymouth$#\1#p' "$W/initrd-files.txt" | tr '\n' ' ')
[ "$def" = varanus ] && grep -qx 'usr/share/plymouth/themes/varanus/varanus.plymouth' "$W/initrd-files.txt" \
  && grep -q 'plymouth/two-step.so$' "$W/initrd-files.txt" \
  && ok "live initrd: Theme=varanus, the theme and two-step.so (themes: $themes)" \
  || bad "live initrd: Theme=$def, themes: $themes, two-step.so: $(grep -c 'two-step.so$' "$W/initrd-files.txt")"

# OEMDRV: only a pre script that lets our ssh key in.
ssh-keygen -q -t ed25519 -N '' -f "$W/key"
python3 - "$W/key.pub" > "$W/oemdrv/autoinst.json" <<'EOF'
import json, sys
key = open(sys.argv[1]).read().strip()
pre = ("#!/bin/bash\ninstall -d -m700 /root/.ssh\n"
       f"echo '{key}' > /root/.ssh/authorized_keys\nchmod 600 /root/.ssh/authorized_keys\n"
       "systemctl start sshd.service\n")
print(json.dumps({"scripts": {"pre": [{"name": "test-ssh", "content": pre}]}}))
EOF
xorriso -as mkisofs -quiet -V OEMDRV -J -R -o "$W/oemdrv.iso" "$W/oemdrv" 2>/dev/null

# iso_up NAME: a fresh boot of the ISO (new UEFI vars, empty serial log).
iso_up() {
  stop_vm; [ -f "$W/serial.log" ] && mv "$W/serial.log" "$W/$prev-serial.log"
  prev=$1; cp "$vars" "$W/vars.bin"
  echo "== boot: $1"
  qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 4 -m 6G \
    -drive if=pflash,format=raw,readonly=on,file="$code" \
    -drive if=pflash,format=raw,file="$W/vars.bin" \
    -drive file="$W/oemdrv.iso",if=virtio,format=raw,readonly=on \
    -drive file="$ISO",media=cdrom,readonly=on \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
    -display none -vga std -serial file:"$W/serial.log" \
    -monitor unix:"$W/mon.sock",server,nowait -daemonize -pidfile "$W/qemu.pid" "${qemu_extra[@]}"
}
# menu NAME: wait for GRUB's menu (its EFI line on the serial console, or an entry), then
# screenshot it to $W/NAME-menu.png; prints its color count.
menu() {
  local end=$(($(date +%s) + 120))
  until grep -aqE "press 't'|Install Varanus KDE" "$W/serial.log" 2>/dev/null; do
    (( $(date +%s) > end )) && { bad "$1: no GRUB menu on the serial console in 120 s" >&2; break; }
    sleep 0.5
  done
  sleep 2; shot "$1-menu"; magick "$W/$1-menu.ppm" "$W/$1-menu.png" && rm -f "$W/$1-menu.ppm"
  magick "$W/$1-menu.png" -format %k info: 2>/dev/null
}
# frames NAME SECS UNTIL: a frame about every second into $W/boot-NAME/ until the command
# UNTIL succeeds (tried every third frame) or SECS pass; frames.txt gets class, navy share,
# prompt pixels, colors, mean and the host time. Sets nframes, nsplash, ntext (text
# frames: not splash, 2 to TEXT_COLORS-1 colors, mean below TEXT_MEAN), before and after
# (text frames before and after the first splash frame) and reached.
frames() {
  local d=$W/boot-$1 end=$(($(date +%s) + $2)) i cls navy prompt colors mean t f
  rm -rf "$d"; mkdir -p "$d"
  nsplash=0 ntext=0 before=0 after=0 reached=0
  for ((i = 0; ; i++)); do
    t=$EPOCHREALTIME
    read -r cls navy prompt <<<"$(boot_frame "$d" "$i")"
    f=$(printf '%s/%03d.png' "$d" "$i")
    read -r colors mean <<<"$(magick "$f" -format '%k %[fx:mean]' info: 2>/dev/null)"
    echo "$i $cls navy=$navy prompt=$prompt colors=$colors mean=$mean t=$t" >> "$d/frames.txt"
    # Text: a console with a few colors on black; a one-color screen isn't, nor is a bright
    # screen with few colors (the kiosk's first, faded paint).
    [ "$cls" != splash ] && [ "${colors:-0}" -ge 2 ] && [ "${colors:-0}" -lt "$TEXT_COLORS" ] &&
      awk -v m="${mean:-1}" -v x="$TEXT_MEAN" 'BEGIN { exit !(m < x) }' && cls=text
    case $cls in
      splash) nsplash=$((nsplash + 1)) ;;
      text) ntext=$((ntext + 1)); [ "$nsplash" = 0 ] && before=$((before + 1)) || after=$((after + 1)) ;;
    esac
    if (( i % 3 == 2 )) && "$3"; then reached=1; break; fi
    (( $(date +%s) > end )) && break
    sleep 0.5
  done
  nframes=$((i + 1))
  echo "  $1: $nframes frames, $nsplash splash, $ntext text ($d/frames.txt)"
}
# shellcheck disable=SC2329  # the next two are called through frames
kiosk_up() { [ "$(g 'systemctl is-active gdm.service' 2>/dev/null)" = active ]; }
# shellcheck disable=SC2329
ssh_up() { g true 2>/dev/null; }
no_autoinstall() { g "systemctl mask --runtime --now agama-autoinstall.service" >/dev/null 2>&1; }

prev=none
if [[ " $BOOTS " == *" default "* ]]; then
iso_up default || exit 1
colors=$(menu default)
[ "${colors:-0}" -ge 500 ] && ok "default: GRUB's menu is themed ($colors colors)" \
  || bad "default: GRUB's menu has ${colors:-no} colors: plain text menu? ($W/default-menu.png)"
if [ -n "$CMDLINE" ]; then
  # The editor's lines: setparams, a blank line, set gfxpayload, echo, linux. typetext knows a-z 0-9 - _ . , / = ! @.
  keys e; sleep 1; keys down down down down end; typetext " $CMDLINE" || exit 1
  shot default-edit; magick "$W/default-edit.ppm" "$W/default-edit.png" && rm -f "$W/default-edit.ppm"
  echo "  default: kernel arguments added in GRUB's editor: $CMDLINE"
  echo "$EPOCHREALTIME" > "$W/default-enter.txt"; keys ctrl-x
else
  echo "$EPOCHREALTIME" > "$W/default-enter.txt"; keys ret
fi
frames default 300 kiosk_up
[ "$reached" = 1 ] && ok "default: the kiosk (gdm.service) is active" || bad "default: no active gdm.service in 300 s"
no_autoinstall
[ "$nsplash" -gt 0 ] && ok "default: the splash shows on $nsplash of $nframes frames" \
  || bad "default: no splash frame in $nframes frames"
# From the splash to the kiosk: no boot text (spec "Installer boot splash").
[ "$nsplash" -gt 0 ] && [ "$after" = 0 ] && ok "default: no text frame from the splash to the kiosk" \
  || { [ "$nsplash" -gt 0 ] && bad "default: $after text frames after the splash showed ($W/boot-default/)"; }
# Before it: GRUB's "Loading kernel..." lines, and the boot's own text if any. Logged only.
echo "  default: $before text frame(s) before the splash; cmdline: $(g cat /proc/cmdline 2>/dev/null)"
# Monotonic times (the clock jumps when the time zone is set); frames.txt has host times
# and default-enter.txt the host time of the Enter key, so the two line up to about a second.
g "journalctl -b -o short-monotonic --no-pager" > "$W/default-journal.log" 2>&1
sleep 5; shot default-kiosk; magick "$W/default-kiosk.ppm" "$W/default-kiosk.png" && rm -f "$W/default-kiosk.ppm"
fi

if [[ " $BOOTS " == *" failsafe "* ]]; then
iso_up failsafe || exit 1
menu failsafe >/dev/null
keys down ret
frames failsafe 180 ssh_up
[ "$nsplash" = 0 ] && ok "failsafe: no splash frame in $nframes frames" || bad "failsafe: $nsplash splash frames"
[ "$ntext" -gt 0 ] && ok "failsafe: text on screen ($ntext text frames)" || bad "failsafe: no text frame"
if [ "$reached" = 1 ]; then
  no_autoinstall
  out=$(g cat /proc/cmdline)
  [[ $out == *nomodeset* ]] && ok "failsafe: booted with nomodeset" || bad "failsafe: cmdline $out"
  echo "  failsafe: gdm.service $(g 'systemctl is-active gdm.service'), default target $(g 'systemctl get-default')"
else
  echo "  failsafe: no ssh in 180 s (the frames show how far it got)"
fi
fi

if [[ " $BOOTS " == *" text "* ]]; then
iso_up text || exit 1
menu text >/dev/null
keys t; sleep 3; shot text-menu; magick "$W/text-menu.ppm" "$W/text-menu.png" && rm -f "$W/text-menu.ppm"
colors=$(magick "$W/text-menu.png" -format %k info: 2>/dev/null)
[ "${colors:-999}" -lt "$TEXT_COLORS" ] && ok "text: plain text menu after t ($colors colors)" \
  || bad "text: the menu after t has ${colors:-no} colors ($W/text-menu.png)"
fi
if [ "$KEEP" = 1 ]; then
  echo "  KEEP: the $prev VM is still running: ssh -i $W/key -p $PORT root@127.0.0.1"
else
  stop_vm; [ -f "$W/serial.log" ] && mv "$W/serial.log" "$W/$prev-serial.log"
fi

echo "  CHECK by eye: $W/default-menu.png (theme, highlighted entry), $W/boot-default/ (splash,"
echo "  no boot text), $W/default-kiosk.png, $W/boot-failsafe/ (text), $W/text-menu.png"
echo "== $fails failure(s)"
[ "$fails" = 0 ]
exit
}
