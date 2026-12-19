# shellcheck shell=bash
# SPDX-License-Identifier: MIT
# Boot branding of an installed system (openspec add-branding, specs/boot-branding; design.md D8).
# Sourced by tests/installer/agama-vm-test.sh, which provides g, ok, bad, shot, keys, typetext,
# firmware_starts, greeter_up, W, USERPW and ENCRYPT, and the serial console in $W/serial.log.
#   boot_check NAME OFFSET [wrong]: one boot of the installed system, from the firmware start to
#     ssh. OFFSET is the size of serial.log before this boot. A screenshot of GRUB's menu
#     ($W/NAME-grub.png), then one about every second until the login screen
#     ($W/boot-NAME/NNN.png, classes in frames.txt). With ENCRYPT=1 it types the disk password
#     at the splash ("wrong": a wrong one first) and at GRUB if GRUB asks. Then checks the theme.
#   reboot_installed NAME: `systemctl reboot` with screenshots until the firmware starts
#     ($W/shutdown-NAME/), then boot_check NAME.
# Not yet run against an encrypted install (task 5.3); the dry run was the look VM.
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
  local n=$1 off=$2 wrong=${3:-} i=0 end out cls navy prompt colors d
  d=$W/boot-$n
  local state=unlocked typed=0 grubpw=no splash=0 dark=0 up=0
  [ "${ENCRYPT:-0}" = 1 ] && state=ask1
  rm -rf "$d"; mkdir -p "$d"
  # GRUB prints "press 't'" on the serial console once its menu is up
  # (tests/branding/vm-grub-theme.sh). With an encrypted /boot it asks for the passphrase first.
  end=$(($(date +%s) + 180))
  while :; do
    out=$(serial_since "$off")
    if [ "${ENCRYPT:-0}" = 1 ] && [ "$grubpw" = no ] && grep -aq 'Enter passphrase for' <<<"$out"; then
      grubpw=yes; sleep 1; shot "$n-grub-passphrase"; typetext "$USERPW"; keys ret
    fi
    grep -aq "press 't'" <<<"$out" && break
    (( $(date +%s) > end )) && { bad "$n: no GRUB menu on the serial console in 180 s"; break; }
    sleep 0.5
  done
  echo "  $n: GRUB asked for the disk password: $grubpw"
  sleep 2; shot "$n-grub"; magick "$W/$n-grub.ppm" "$W/$n-grub.png" && rm -f "$W/$n-grub.ppm"
  colors=$(magick "$W/$n-grub.png" -format %k info: 2>/dev/null)
  # A plain text menu has a handful of colors; the theme's background has thousands.
  [ "${colors:-0}" -ge 500 ] && ok "$n: GRUB's menu is themed ($colors colors)" \
    || bad "$n: GRUB's menu has ${colors:-no} colors: plain text menu? ($W/$n-grub.png)"
  # No key here: GRUB's timeout boots the default entry. Enter on a saved entry inside a
  # submenu would only open the submenu, and any key stops the countdown.
  # The splash, and with ENCRYPT=1 its password field: ask1 -> (wrong) gap -> ask2 -> unlocked.
  # GRUB's menu timeout counts in this time.
  end=$(($(date +%s) + 240))
  for ((i = 0; ; i++)); do
    read -r cls navy prompt <<<"$(boot_frame "$d" "$i")"
    echo "$i $cls navy=$navy prompt=$prompt state=$state" >> "$d/frames.txt"
    case $cls in splash) splash=$((splash + 1)) ;; dark) dark=$((dark + 1)) ;; esac
    if [ "$cls" = splash ] && [ "${prompt:-0}" -ge "$BOOT_PROMPT" ] && [[ $state == ask* ]]; then
      if [ "$state" = ask1 ] && [ -n "$wrong" ]; then
        cp "$(printf '%s/%03d.png' "$d" "$i")" "$W/$n-luks-prompt.png"
        typetext wrongpassword; keys ret; state=gap; typed=$(date +%s)
      else
        cp "$(printf '%s/%03d.png' "$d" "$i")" "$W/$n-luks-$state.png"
        typetext "$USERPW"; keys ret; state=unlocked
      fi
    elif [ "$state" = gap ] && { [ "${prompt:-0}" -lt "$BOOT_PROMPT" ] || (( $(date +%s) - typed > 10 )); }; then
      state=ask2
    fi
    if (( i % 3 == 2 )) && [ "$state" = unlocked ] && g true 2>/dev/null && greeter_up; then
      up=$((up + 1)); [ "$up" -ge 2 ] && break
    fi
    if (( $(date +%s) > end )); then
      bad "$n: no login screen 240 s after GRUB (state $state)"
      [ "$state" = unlocked ] || { typetext "$USERPW"; keys ret; }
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
    [ "$state" = unlocked ] && ok "$n: the splash asked for the disk password" || bad "$n: no password field seen on the splash"
    out=$(g "lsblk -no TYPE \$(findmnt -no SOURCE / | sed 's/\[.*//')")
    [[ $out == *crypt* ]] && ok "$n: / is on an encrypted device" || bad "$n: / is on: $out"
    out=$(g "journalctl -b -o cat --no-pager -u 'systemd-cryptsetup@*'")
    printf '%s\n' "$out" > "$W/$n-cryptsetup.log"
    if [ -n "$wrong" ]; then
      grep -qi 'passphrase incorrect\|failed to activate' <<<"$out" \
        && ok "$n: the wrong password was refused, the right one unlocked the disk" \
        || bad "$n: no refused password in the cryptsetup journal ($W/$n-cryptsetup.log)"
    fi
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
