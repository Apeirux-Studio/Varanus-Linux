# shellcheck shell=bash
# SPDX-License-Identifier: MIT
# Boot branding of an installed system (openspec add-branding, specs/boot-branding; design.md D8).
# Sourced by tests/installer/agama-vm-test.sh, which provides g, ok, bad, shot, keys, typetext,
# firmware_starts, greeter_up, W, USERPW and ENCRYPT, and the serial console in $W/serial.log.
#   boot_check NAME OFFSET [wrong]: one boot of the installed system, from the firmware start to
#     ssh. OFFSET is the size of serial.log before this boot. A screenshot of GRUB's menu
#     ($W/NAME-grub.png), then one about every second until the login screen
#     ($W/boot-NAME/NNN.png, classes in frames.txt). With ENCRYPT=1 it types the disk password
#     at GRUB's prompt ("wrong": a wrong one first) and checks that the splash doesn't ask again
#     (boot-branding spec "Disk password at boot", user, 2026-12-20). Then checks the theme.
#   reboot_installed NAME: `systemctl reboot` with screenshots until the firmware starts
#     ($W/shutdown-NAME/), then boot_check NAME.
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here

BOOT_PY=tests/installer/look_vm.py
BOOT_PROMPT=3000   # pixels of the password field's fill (#1a2836) in the lower band

serial_since() { tail -c +"$(($1 + 1))" "$W/serial.log" 2>/dev/null | tr -d '\0'; }
# boot_frame DIR I: screenshot DIR/III.png; prints the frame's class, navy share and prompt pixels.
boot_frame() {
  local f
  f=$(printf '%s/%03d' "$1" "$2")
  mon screendump "$(realpath "$1")/${f##*/}.ppm"; sleep 0.3
  python3 -I "$BOOT_PY" frame "$f.ppm"
  magick "$f.ppm" "$f.png" 2>/dev/null && rm -f "$f.ppm"
}

boot_check() {
  local n=$1 off=$2 wrong=${3:-} i=0 end out cls navy prompt colors d asks
  d=$W/boot-$n
  local grubpw=no grubasks=0 splash=0 dark=0 up=0 maxprompt=0
  rm -rf "$d"; mkdir -p "$d"
  # GRUB prints "press 't'" on the serial console once its menu is up
  # (tests/branding/vm-grub-theme.sh). With an encrypted /boot it asks for the passphrase first;
  # "wrong": a wrong one, then the right one at GRUB's next prompt.
  end=$(($(date +%s) + 180))
  while :; do
    out=$(serial_since "$off")
    asks=$(grep -ac 'Enter passphrase for' <<<"$out")
    if [ "${ENCRYPT:-0}" = 1 ] && [ "$asks" -gt "$grubasks" ]; then
      grubasks=$asks; sleep 1
      if [ "$asks" = 1 ] && [ -n "$wrong" ]; then
        shot "$n-grub-passphrase"; typetext wrongpassword; keys ret; grubpw=wrong
      else
        [ "$asks" = 1 ] && shot "$n-grub-passphrase" || shot "$n-grub-passphrase-$asks"
        typetext "$USERPW"; keys ret; grubpw=yes
      fi
    fi
    grep -aq "press 't'" <<<"$out" && break
    (( $(date +%s) > end )) && { bad "$n: no GRUB menu on the serial console in 180 s"; break; }
    sleep 0.5
  done
  echo "  $n: GRUB asked for the disk password: $grubasks time(s), last answer: $grubpw"
  if [ "${ENCRYPT:-0}" = 1 ]; then
    [ "$grubpw" = yes ] && ok "$n: GRUB asked for the disk password before its menu" \
      || bad "$n: GRUB's password prompt: asked $grubasks time(s), last answer $grubpw ($W/serial.log)"
    if [ -n "$wrong" ]; then
      [ "$grubasks" -ge 2 ] && ok "$n: GRUB refused the wrong password and asked again" \
        || bad "$n: GRUB didn't ask again after a wrong password ($W/serial.log)"
    fi
  fi
  sleep 2; shot "$n-grub"; magick "$W/$n-grub.ppm" "$W/$n-grub.png" && rm -f "$W/$n-grub.ppm"
  colors=$(magick "$W/$n-grub.png" -format %k info: 2>/dev/null)
  # A plain text menu has a handful of colors; the theme's background has thousands.
  [ "${colors:-0}" -ge 500 ] && ok "$n: GRUB's menu is themed ($colors colors)" \
    || bad "$n: GRUB's menu has ${colors:-no} colors: plain text menu? ($W/$n-grub.png)"
  # No key here: GRUB's timeout boots the default entry. Enter on a saved entry inside a
  # submenu would only open the submenu, and any key stops the countdown.
  # The splash. With ENCRYPT=1 it must not ask for the password again: no key is typed here,
  # so a prompt would hold the boot and show up as no login screen.
  # GRUB's menu timeout counts in this time.
  end=$(($(date +%s) + 240))
  for ((i = 0; ; i++)); do
    read -r cls navy prompt <<<"$(boot_frame "$d" "$i")"
    echo "$i $cls navy=$navy prompt=$prompt" >> "$d/frames.txt"
    case $cls in splash) splash=$((splash + 1)) ;; dark) dark=$((dark + 1)) ;; esac
    if [ "$cls" = splash ] && [ "${prompt:-0}" -gt "$maxprompt" ]; then
      maxprompt=${prompt:-0}
      [ "$maxprompt" -ge "$BOOT_PROMPT" ] && cp "$(printf '%s/%03d.png' "$d" "$i")" "$W/$n-splash-prompt.png"
    fi
    if (( i % 3 == 2 )) && g true 2>/dev/null && greeter_up; then
      up=$((up + 1)); [ "$up" -ge 2 ] && break
    fi
    if (( $(date +%s) > end )); then
      bad "$n: no login screen 240 s after GRUB"
      break
    fi
    sleep 0.5
  done
  echo "  CHECK the screenshots $W/$n-grub.png and $d/: GRUB menu, splash (frames.txt has the classes)"
  wait_long_ssh || return 1
  [ "$splash" -gt 0 ] && ok "$n: the splash shows on $splash of $((i + 1)) frames ($dark black)" \
    || bad "$n: no splash frame (navy) in $((i + 1)) frames ($dark black)"
  out=$(g "plymouth-set-default-theme; lsinitrd /boot/initrd-\$(uname -r) 2>/dev/null | grep -c 'plymouth/themes/varanus/watermark.png'")
  [ "$(head -1 <<<"$out")" = varanus ] && [ "$(tail -1 <<<"$out")" -ge 1 ] \
    && ok "$n: Plymouth theme varanus, in the running kernel's initrd" || bad "$n: Plymouth theme and initrd: $(tr '\n' ' ' <<<"$out")"
  out=$(g "grep '^GRUB_THEME=' /etc/default/grub; grep -c 'themes/varanus/theme.txt' /boot/grub2/grub.cfg")
  [[ $out == 'GRUB_THEME="/boot/grub2/themes/varanus/theme.txt"'* ]] && [ "$(tail -1 <<<"$out")" -ge 1 ] \
    && ok "$n: GRUB_THEME is the Varanus theme, and grub.cfg loads it" || bad "$n: GRUB theme: $(tr '\n' ' ' <<<"$out")"
  if [ "${ENCRYPT:-0}" = 1 ]; then
    [ "$maxprompt" -lt "$BOOT_PROMPT" ] && ok "$n: the splash didn't ask for the password again (prompt pixels at most $maxprompt)" \
      || bad "$n: the splash showed a password field ($W/$n-splash-prompt.png)"
    out=$(g "lsblk -no TYPE \$(findmnt -no SOURCE / | sed 's/\[.*//')")
    [[ $out == *crypt* ]] && ok "$n: / is on an encrypted device" || bad "$n: / is on: $out"
    out=$(g "journalctl -b -o cat --no-pager -u 'systemd-cryptsetup@*'")
    printf '%s\n' "$out" > "$W/$n-cryptsetup.log"
    grep -q 'Finished.*Cryptography Setup' <<<"$out" \
      && ok "$n: systemd-cryptsetup unlocked root" || bad "$n: no finished cryptsetup unit ($W/$n-cryptsetup.log)"
    # How the initrd gets the key is not known yet: crypttab has no key file (`none`,
    # `x-initrd.attach`, run 2026-12-20). Logged for the research note, not checked.
    out=$(g "grep -v '^#' /etc/crypttab")
    printf '%s\n' "$out" > "$W/$n-crypttab.log"
    echo "  $n: crypttab: $(tr -s ' ' <<<"$out" | tr '\n' ' ')"
  fi
  return 0
}

reboot_installed() {
  local n=$1 off fw i d=$W/shutdown-$1 cls splash=0 _
  rm -rf "$d"; mkdir -p "$d"
  off=$(stat -c %s "$W/serial.log"); fw=$(firmware_starts)
  g systemctl reboot
  for ((i = 0; i < 60; i++)); do
    [ "$(firmware_starts)" -gt "$fw" ] && break
    read -r cls _ <<<"$(boot_frame "$d" "$i")"
    [ "$cls" = splash ] && splash=$((splash + 1))
    sleep 0.3
  done
  [ "$splash" -gt 0 ] && ok "$n: the splash shows at the reboot ($splash frames)" \
    || bad "$n: no splash frame at the reboot ($d)"
  timeout 120 bash -c "until [ \$(grep -ac 'BdsDxe: starting' '$W/serial.log') -gt $fw ]; do sleep 0.2; done"
  boot_check "$n" "$off"
}
