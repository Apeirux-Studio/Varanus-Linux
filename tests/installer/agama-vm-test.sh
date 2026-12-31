#!/bin/bash
# SPDX-License-Identifier: MIT
# Installer experiment: install Varanus with stock Agama (the Tumbleweed installer image from
# systemsmanagement:Agama:Release) in a QEMU/KVM + OVMF VM, Secure Boot on by default, then
# boot the result and check it against what decisions.md asks of the installer.
#   - Boot the unmodified ISO. A second disk labelled OEMDRV holds autoinst.json, which Agama
#     loads by itself; its only content is a pre script that lets our ssh key in.
#   - Over ssh: install the varanus-installer RPM (installer/, built with
#     `tools/local-build installer`) in the live system, restart Agama so it reads the product
#     file, and start varanus-installer-profile.service, which loads the image profile as it
#     will at boot on our ISO. Then the test's own settings (mirror or local repos, locale,
#     a post script that keeps ssh access to the installed system), and the first user as a
#     separate load, the way the web UI sets it after the image defaults. Then `agama install`.
#   - Power off, boot the disk (same UEFI vars), answer MokManager with the user's password,
#     and check the installed system over ssh, varanus-settings with
#     tests/varanus-settings/verify.sh at each boot.
#   - Desktop (openspec specs/desktop-kde): log in at the SDDM screen with sendkey, then check
#     the Plasma session, KWallet off, the default apps and mounting a hot-plugged USB disk.
#     Fonts (openspec add-fonts): every script has a font, grayscale text in Brave.
#     File search (openspec add-baloo-default): names only, ~/Games not indexed.
#     With Secure Boot on this runs on both boots: kernel-default, then kernel-cachyos.
#   - Look (openspec add-kde-look, tests/installer/look-check.sh): theme, panels, pins, a
#     maximized window and the dock, in the same session; no core dumps.
#   - Window Buttons and Window Title (openspec add-window-applets, tests/installer/widgets-check.sh):
#     not on the default panels; both on a test panel with Kate open, no QML errors, screenshot.
#   - Branding (openspec add-branding, tests/installer/boot-check.sh): screenshots of GRUB's
#     menu, the splash and the login screen at each boot of the installed system, the splash
#     at the reboot, the Varanus login theme and Plasma splash; in look-check.sh the
#     wallpaper, lock screen, splash and launcher settings, the lock screen and About page.
# Inputs: build-out/installer/varanus-installer-*.noarch.rpm, build-out/vm/agama/agama.iso (agama-installer.x86_64-openSUSE.iso, see the research
# note), build-out/vm/ovmf/ (as tests/lib/vm.sh). Needs network (packages come from
# download.opensuse.org; our OBS repos can be as slow as 40 KB/s). Takes 20 min to 2 h.
# Usage: [SECUREBOOT=0] [RESUME=1] tests/installer/agama-vm-test.sh
#   ISO=build-out/vm/varanus-iso/varanus-installer*.iso: boot our own ISO (images/, from OBS), which
#   carries varanus-installer: checks its boot menu, label and the profile loaded at boot instead.
#   On our ISO agama-autoinstall loads the OEMDRV profile after our unit, and its `scripts`
#   replace ours: so that profile also carries the varanus-post entry by file:// URL, as a
#   user's inst.auto profile has to (docs/research/installer.md).
#   BOOT_ONLY=1: stop after the config checks of the configure step; no install.
#   RESUME=1: pick up a run whose VM is still installing (e.g. after the caller died).
#   MIRROR=1: take our OBS repos from build-out/vm/varanus-mirror (tests/installer/mirror-repos.py),
#   served on the host; same signed metadata, so the GPG check is unchanged. The profile's repos
#   become mirror-varanus-* (mirror-varanus-release), and a test post script, run before varanus-post, disables the
#   varanus service's repos (repos/repoindex.xml, at OBS) in the target, so nothing refreshes
#   them: not post step 6, not the installed system (openspec change add-release-package D8).
#   LOCAL_RPMS="build-out/base ..." (with MIRROR=1): also serve those dirs' binary RPMs as an
#   unsigned repo at priority 90, to test package changes not yet on OBS.
#   TW_MIRROR=https://ftp.fau.de/opensuse: take Tumbleweed's oss, non-oss and update repos
#   from that mirror instead of download.opensuse.org, whose MirrorCache redirects can land on
#   a slow mirror (0.4 MB/s against 27 MB/s, 2026-12-16). Test only; not with our ISO.
#   BRAVE=on (default) | off | unreachable (openspec add-brave tasks 4.1, 4.1b, 4.1c): Brave
#   checked, unchecked (the test profile removes pattern varanus_brave), or checked with Brave's
#   server refused in the live system (/etc/hosts); in that mode the installed system then
#   installs Brave itself after the first boot.
#   HEROIC=off (default) | on (openspec add-heroic tasks 4.1, 4.2): Heroic left unchecked, or
#   checked (the test profile adds pattern varanus_heroic, as a user checks it). Either way the
#   run reads /api/system for the pattern (category Gaming, not preselected) and takes a
#   screenshot of the software step's pattern list; with on, Heroic starts in the Plasma session.
#   LOCALE=de_DE.UTF-8 [KEYMAP=de]: install in that language (profile l10n.locale), and check
#   that zypp's requested locales on the installed system follow it.
#   TIMEZONE=America/Chicago: the time zone picked (profile l10n.timezone), as a user picks it
#   in "Language and region"; unset, Agama's default is kept (openspec add-timezone-offer).
#   Either way a test post script, run before varanus-post, logs `agama config show`'s l10n
#   and /mnt/etc/localtime (test-tz.log), and the installed system's zone and Varanus Setup's
#   marker are checked.
#   ENCRYPT=1: the root partition encrypted (LUKS2, Agama's default key function), with the
#   user's password. The first boot types a wrong password at the splash, then the right one.
#   SCREEN=1920x1080: the installed system's screen size (a VGA device whose EDID prefers it;
#   the installer keeps -vga std). Design D8 uses 1024x768, 1920x1080, 2560x1080, 3840x2160.
#   DISKS=one (default) | several (openspec installer-disk-notice, design.md D6): with several,
#   two 30G data disks come first (vda whole-disk btrfs "Data A", vdb whole-disk ext4 "Data B",
#   each with a marker file, made on the host) and the install disk is third (vdc). The run
#   checks the disk notice (names vda, screenshot, OK), then loads storage that names vdc, as
#   the web UI's Change target disk does, installs, and checks / is on vdc and the data disks'
#   sha256 is unchanged after the install and at the end. With one disk: no notice.
#   NO_HWCAPS_NET=1 (openspec add-hwcaps-tool task 4.3): cut the live system off the internet
#   (its default routes dropped) as soon as post step 6d's refresh is done, so its metadata is
#   fresh but the copies can't be downloaded. Our mirror (10.0.2.2), DNS and ssh are on the
#   VM's own network and stay. /etc/hosts doesn't do it: the refresh hands zypp a list of
#   download mirrors, and the copies come from those (seen 2026-12-29). Expects RESULT hwcaps
#   FAIL, and the copies listed after boot.
# Logs: build-out/vm/agama-run/. Results: docs/research/installer.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
# mkfs.* are in /usr/sbin, which a user's PATH on Tumbleweed lacks.
PATH=$PATH:/usr/sbin
# The braces make bash read the whole file before running it, so editing it mid-run is safe.
{
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

ISO=${ISO:-build-out/vm/agama/agama.iso}
PORT=${PORT:-2223}
SB=${SECUREBOOT:-1}
RESUME=${RESUME:-0}
BOOT_ONLY=${BOOT_ONLY:-0}
MIRROR=${MIRROR:-0}
LOCAL_RPMS=${LOCAL_RPMS:-}
LOCALE=${LOCALE:-}
KEYMAP=${KEYMAP:-}
TIMEZONE=${TIMEZONE:-}
[[ -z $TIMEZONE || $TIMEZONE =~ ^[A-Za-z0-9_+-]+(/[A-Za-z0-9_+-]+)*$ ]] || { echo "TIMEZONE must be a zone name"; exit 1; }
ENCRYPT=${ENCRYPT:-0}
SCREEN=${SCREEN:-}
[[ -z $SCREEN || $SCREEN =~ ^[0-9]+x[0-9]+$ ]] || { echo "SCREEN must be WIDTHxHEIGHT"; exit 1; }
TW_MIRROR=${TW_MIRROR:-}; TW_MIRROR=${TW_MIRROR%/}
BRAVE=${BRAVE:-on}
case $BRAVE in on|off|unreachable) ;; *) echo "BRAVE must be on, off or unreachable"; exit 1 ;; esac
BRAVE_HOST='brave-browser-rpm-release.s3.brave.com'
HEROIC=${HEROIC:-off}
case $HEROIC in on|off) ;; *) echo "HEROIC must be on or off"; exit 1 ;; esac
NO_HWCAPS_NET=${NO_HWCAPS_NET:-0}
DISKS=${DISKS:-one}
case $DISKS in one|several) ;; *) echo "DISKS must be one or several"; exit 1 ;; esac
W=build-out/vm/agama-run; [ "$SB" = 1 ] || W=build-out/vm/agama-run-nosb
[ -n "$LOCALE" ] && W=$W-${LOCALE%%.*}
[ -n "$TIMEZONE" ] && W=$W-tz-${TIMEZONE//\//-}
[ "$BRAVE" = on ] || W=$W-brave-$BRAVE
[ "$HEROIC" = on ] && W=$W-heroic
[ "$ENCRYPT" = 1 ] && W=$W-enc
[ -n "$SCREEN" ] && W=$W-$SCREEN
[ "$DISKS" = several ] && W=$W-disks
[ "$NO_HWCAPS_NET" = 1 ] && W=$W-nohwnet
# DISKS=several: the data disks, before the install disk (qemu_up). Absolute paths, as usb.img.
DATA=()
[ "$DISKS" = several ] && DATA=(-drive "file=$PWD/$W/data-a.img,if=virtio,format=raw"
                                -drive "file=$PWD/$W/data-b.img,if=virtio,format=raw")
USERNAME=gamer
# First user's password, also the MOK password; throwaway VM only. Letters only: the SDDM login
# types it by key position, and KEYMAP=de moves the punctuation.
USERPW=varanustest
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
MOKPW=$USERPW
REPO_URL='https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/{p}/x86_64_v3/'
MIRROR_PORT=${MIRROR_PORT:-8089}
[ -n "$LOCAL_RPMS" ] && [ "$MIRROR" != 1 ] && { echo "LOCAL_RPMS needs MIRROR=1"; exit 1; }
case "$(basename "$(realpath "$ISO")")" in varanus-installer*)
  [ -n "$TW_MIRROR" ] && { echo "TW_MIRROR works only with the stock Agama ISO"; exit 1; } ;; esac
[ "$MIRROR" = 1 ] && REPO_URL="http://10.0.2.2:$MIRROR_PORT/{p}/"   # QEMU user net: host loopback
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
# shellcheck source=tests/installer/look-check.sh
. tests/installer/look-check.sh
# shellcheck source=tests/installer/widgets-check.sh
. tests/installer/widgets-check.sh
# shellcheck source=tests/installer/boot-check.sh
. tests/installer/boot-check.sh
# shellcheck source=tests/release/vm-release-check.sh
. tests/release/vm-release-check.sh
[ -f "$ISO" ] || { echo "missing $ISO"; exit 1; }
# Our own ISO (images/, built on OBS) already carries varanus-installer and loads the profile
# at boot; the stock Agama ISO gets the RPM over ssh.
case "$(basename "$(realpath "$ISO")")" in varanus-installer*) PACKAGED=1 ;; *) PACKAGED=0 ;; esac
if [ "$PACKAGED" = 0 ]; then
  INST_RPM=$(find build-out/installer -maxdepth 1 -name 'varanus-installer-*.noarch.rpm' 2>/dev/null | sort | tail -1)
  [ -n "$INST_RPM" ] || { echo "missing varanus-installer RPM: tools/local-build installer"; exit 1; }
fi

if [ "$SB" = 1 ]; then
  code=$OVMF/ovmf-x86_64-ms-4m-code.bin vars=$OVMF/ovmf-x86_64-ms-4m-vars.bin
else
  code=$OVMF/ovmf-x86_64-4m-code.bin vars=$OVMF/ovmf-x86_64-4m-vars.bin
fi
# The display: -vga std, or with SCREEN a VGA device whose EDID prefers that size (installed
# system only, set before its boot).
VGA=(-vga std)
qemu_up() {   # $@: extra drives
  qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 4 -m 6G \
    -drive if=pflash,format=raw,readonly=on,file="$code" \
    -drive if=pflash,format=raw,file="$W/vars.bin" \
    "${DATA[@]}" -drive file="$W/disk.qcow2",if=virtio "$@" \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
    -display none "${VGA[@]}" -serial file:"$W/serial.log" \
    -monitor unix:"$W/mon.sock",server,nowait -qmp unix:"$W/qmp.sock",server,nowait \
    -daemonize -pidfile "$W/qemu.pid"
}
# shellcheck disable=SC2329  # run by the EXIT trap
cleanup() { stop_vm; [ -n "${srv:-}" ] && kill "$srv" 2>/dev/null; }
if [ "$MIRROR" = 1 ]; then
  [ -f build-out/vm/varanus-mirror/Release/repodata/repomd.xml ] || { echo "no mirror; run tests/installer/mirror-repos.py"; exit 1; }
  rm -rf build-out/vm/varanus-mirror/local
  if [ -n "$LOCAL_RPMS" ]; then
    mkdir -p build-out/vm/varanus-mirror/local
    for d in $LOCAL_RPMS; do find "$d" -maxdepth 1 -name '*.rpm' ! -name '*.src.rpm' -exec cp {} build-out/vm/varanus-mirror/local/ \;; done
    tools/tw createrepo_c -q build-out/vm/varanus-mirror/local || exit 1
    echo "== local repo: $(find build-out/vm/varanus-mirror/local -name '*.rpm' -printf '%f ')"
  fi
  python3 -m http.server --bind 127.0.0.1 --directory build-out/vm/varanus-mirror "$MIRROR_PORT" \
    > "$W.mirror.log" 2>&1 & srv=$!
  trap cleanup EXIT
fi
wait_long_ssh() { wait_ssh 2>/dev/null || wait_ssh; }
# DISKS=several: the data disks' sha256 against the one taken when they were made (VM off).
data_check() {
  (cd "$W" && sha256sum -c --quiet data.sha256) >/dev/null 2>&1 && ok "$1: data disks unchanged (sha256)" \
    || bad "$1: data disks changed: $(cd "$W" && sha256sum -c data.sha256 2>&1 | tr '\n' ' ')"
}
# wait_for <seconds> <command...>: retry until it succeeds.
wait_for() {
  local end=$(($(date +%s) + $1)); shift
  until "$@"; do (( $(date +%s) > end )) && return 1; sleep 3; done
}
# Runs a command in the first user's service manager, where Plasma starts apps too. An ssh
# session isn't active for polkit; a process here counts as the user's graphical session.
as_user() { g "systemd-run --user -M $USERNAME@ --pipe --wait -q -- $*" </dev/null; }
# shellcheck disable=SC2329  # the next three are called through wait_for
greeter_up() { g "pgrep -u sddm -f greeter" >/dev/null 2>&1; }
# shellcheck disable=SC2329
plasma_up() { [ -n "$(wayland_session)" ] && g "pgrep -u $USERNAME -x plasmashell" >/dev/null 2>&1; }
# shellcheck disable=SC2329
usb_seen() { g "test -e /dev/disk/by-label/USBSTICK"; }
# The first user's Wayland session: "Type=wayland Desktop=... Active=yes ...", or nothing.
wayland_session() {
  g "for s in \$(loginctl list-sessions --no-legend | awk '\$3 == \"$USERNAME\" {print \$1}'); do
       loginctl show-session \$s -p Type -p Class -p Desktop -p Active -p Service | tr '\n' ' '; echo; done" \
    </dev/null | grep 'Type=wayland'
}
# Fonts and grayscale text (openspec add-fonts, specs/system-fonts; docs/research/fonts.md),
# in the logged-in session. $1 names the boot.
fonts_check() {
  local n=$1 f l out missing="" first_rgba rgb mode
  local -a counts=()
  local fonts="jp kr sc tc arabic hebrew armenian georgian devanagari bengali gurmukhi gujarati
    oriya tamil telugu kannada malayalam sinhala thai lao khmer myanmar ethiopic symbols symbols2"
  for f in $fonts; do g "rpm -q google-noto-sans-$f-fonts" >/dev/null 2>&1 || missing+=" $f"; done
  [ -z "$missing" ] && ok "$n: all 25 Noto script fonts installed" || bad "$n: fonts missing:$missing"
  missing=""
  for l in en el ru zh-cn zh-tw ja ko ar he hy ka hi bn pa gu or ta te kn ml si th lo km my am; do
    [ -n "$(g "fc-list ':lang=$l' family" 2>/dev/null)" ] || missing+=" $l"
  done
  [ -z "$missing" ] && ok "$n: fc-list has a font for each of the 26 scripts" || bad "$n: no font for:$missing"
  # As the user, the way their apps resolve it. The first value is the one apps use.
  out=$(g "runuser -u $USERNAME -- fc-match -v sans-serif" 2>&1)
  first_rgba=$(sed -nE 's/^\s*rgba: ([0-9]+).*/\1/p' <<<"$out" | head -1)
  [[ $out == *'family: "Noto Sans"'* ]] && [ "$first_rgba" = 5 ] \
    && [ "$(sed -nE 's/^\s*hintstyle: ([0-9]+).*/\1/p' <<<"$out" | head -1)" = 1 ] \
    && ok "$n: sans-serif is Noto Sans, rgba none, hintstyle slight" \
    || bad "$n: sans-serif: $(grep -E '^\s*(family|rgba|hintstyle):' <<<"$out" | xargs)"
  for l in "ja:Noto Sans CJK JP" "zh-cn:Noto Sans CJK SC"; do
    out=$(g "runuser -u $USERNAME -- fc-match -f '%{family[0]}' 'sans-serif:lang=${l%%:*}'" 2>&1)
    [ "$out" = "${l#*:}" ] && ok "$n: lang=${l%%:*} is $out" || bad "$n: lang=${l%%:*} is $out"
  done
  # Brave on a page with every script (design.md D4): grayscale edges have R = G = B. Then the
  # same with rgb in the user's own fontconfig file, as a control that the count sees subpixel
  # text, and that the user's choice wins. Screenshots: $W/$n-fonts-*.png, checked by eye.
  g "rpm -q brave-browser" >/dev/null 2>&1 || { echo "  NOTE $n: no Brave, no font screenshot"; return; }
  g "cat > /tmp/varanus-fonts.html && chmod 644 /tmp/varanus-fonts.html" < tests/fonts/scripts.html
  rgb='<?xml version="1.0"?><!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd"><fontconfig><match target="pattern"><edit name="rgba" mode="assign"><const>rgb</const></edit></match></fontconfig>'
  for mode in gray rgb; do
    if [ "$mode" = rgb ]; then
      g "runuser -u $USERNAME -- bash -c 'mkdir -p ~/.config/fontconfig && cat > ~/.config/fontconfig/fonts.conf'" <<<"$rgb"
    fi
    g "systemd-run --user -M $USERNAME@ -q --unit=test-fonts-$mode -- brave-browser --kiosk --no-first-run \
       --no-default-browser-check --user-data-dir=/tmp/brave-fonts-$mode file:///tmp/varanus-fonts.html" </dev/null >/dev/null 2>&1
    sleep 25; shot "$n-fonts-$mode"
    g "systemctl --user -M $USERNAME@ stop test-fonts-$mode" </dev/null >/dev/null 2>&1; sleep 3
    # Threshold 40; the top 60 rows hold Brave's first-run notice bar (colored button).
    counts[${#counts[@]}]=$(python3 -I tests/fonts/fringe-count.py "$W/$n-fonts-$mode.ppm" 40 60 2>&1)
    magick "$W/$n-fonts-$mode.ppm" "$W/$n-fonts-$mode.png" 2>/dev/null
    echo "    Brave, $mode: ${counts[-1]}"
  done
  g "runuser -u $USERNAME -- rm -f ~$USERNAME/.config/fontconfig/fonts.conf" 2>/dev/null
  g "rm -rf /tmp/brave-fonts-gray /tmp/brave-fonts-rgb /tmp/varanus-fonts.html"
  # ratio = colored / inked pixels: about 0 for grayscale, well above it for RGB.
  local gray_r rgb_r
  gray_r=$(sed -nE 's/.*ratio=([0-9.]+).*/\1/p' <<<"${counts[0]}")
  rgb_r=$(sed -nE 's/.*ratio=([0-9.]+).*/\1/p' <<<"${counts[1]}")
  python3 -c "import sys; sys.exit(not ($gray_r < 0.01))" 2>/dev/null \
    && ok "$n: Brave text has no colored edges by default (ratio $gray_r)" \
    || bad "$n: Brave text has colored edges by default: ${counts[0]}"
  python3 -c "import sys; sys.exit(not ($rgb_r > 0.05))" 2>/dev/null \
    && ok "$n: with rgb in the user's fontconfig file, Brave text has colored edges (ratio $rgb_r)" \
    || bad "$n: the user's rgb choice shows no colored edges in Brave: ${counts[1]}"
}
# File search names only, game folders out (openspec add-baloo-default; docs/research/baloo.md),
# in the logged-in session. kf6-baloo-tools is added for the test. $1 names the boot.
baloo_check() {
  local n=$1 out pid
  g "rpm -q kf6-baloo-tools || zypper -n in -y kf6-baloo-tools" >/dev/null 2>&1 \
    || { bad "$n: can't install kf6-baloo-tools for the Baloo check"; return; }
  pid=$(g "pgrep -u $USERNAME -x baloo_file" 2>/dev/null | head -1)
  [ -n "$pid" ] || { bad "$n: no baloo_file running for $USERNAME"; return; }
  out=$(g "tr '\0' '\n' < /proc/$pid/environ | grep '^XDG_CONFIG_DIRS='")
  [[ $out == *:/usr/etc/xdg* ]] && ok "$n: baloo_file's XDG_CONFIG_DIRS names /usr/etc/xdg" \
    || bad "$n: baloo_file's ${out:-environment has no XDG_CONFIG_DIRS}"
  # Multi-line files: Baloo misreads a one-line 23-byte file (docs/research/baloo.md).
  as_user sh -c "'mkdir -p ~/Games/TestGame ~/Documents
    printf \"%s\n\" \"Game data for the test\" \"gamewordvaranus $n\" > ~/Games/TestGame/gamefile-$n.txt
    printf \"%s\n\" \"Notes for the test\" \"notewordvaranus $n\" > ~/Documents/varanus-notes-$n.txt'"
  sleep 30
  out=$(as_user baloosearch6 varanus-notes 2>&1)   # $n has dots and dashes; match the path
  [[ $out == *"/Documents/varanus-notes-$n.txt"* ]] && ok "$n: a ~/Documents file is found by name" \
    || bad "$n: ~/Documents file not found by name: $out"
  out=$(as_user baloosearch6 notewordvaranus 2>&1)
  [[ $out != */Documents/* ]] && ok "$n: and not by a word inside it" || bad "$n: content indexed: $out"
  out=$(as_user balooshow6 "/home/$USERNAME/Games/TestGame/gamefile-$n.txt" 2>&1)
  [[ $out == *'No index information found'* ]] && [[ $(as_user baloosearch6 gamefile 2>&1) != */Games/* ]] \
    && ok "$n: no ~/Games file in the index" || bad "$n: ~/Games indexed: $out"
}
# Command-line clipboard (openspec add-clipboard-cli, spec desktop-kde): wl-copy in the user's
# session, read back by wl-paste and by Klipper (the Plasma clipboard, standing in for a
# desktop app). One unit for all three: systemd-run stops wl-copy's helper when the unit ends.
clipboard_check() {
  local n=$1 out s
  out=$(as_user printenv WAYLAND_DISPLAY 2>&1)
  [[ $out == wayland-* ]] && ok "$n: the user manager has WAYLAND_DISPLAY=$out" \
    || { bad "$n: no WAYLAND_DISPLAY in the user manager: $out"; return; }
  s=varanus-clip-$RANDOM$RANDOM
  out=$(as_user sh -c "'printf %s $s | wl-copy && sleep 2 && wl-paste -n && echo &&
    busctl --user call org.kde.klipper /klipper org.kde.klipper.klipper getClipboardContents'" 2>&1)
  [[ $(head -1 <<<"$out") == "$s" ]] && ok "$n: wl-copy, then wl-paste gives the text back" \
    || bad "$n: wl-paste after wl-copy: $out"
  [[ $(sed -n 2p <<<"$out") == "s \"$s\"" ]] && ok "$n: Klipper sees the copied text" \
    || bad "$n: Klipper after wl-copy: $out"
}
# varanus-settings on the running kernel: tests/varanus-settings/verify.sh (sysctls, ntsync,
# zram, scx, writeback; read-only), sent over ssh. Each of its FAIL lines counts. $1 names the boot.
settings_check() {
  local n=$1 out line
  echo "== varanus-settings on $n ($(g uname -r))"
  out=$(g "bash -s" < tests/varanus-settings/verify.sh 2>&1)
  [[ $out == *PASS:* ]] || { bad "$n: verify.sh gave no result: $out"; return; }
  while IFS= read -r line; do
    case $line in
      FAIL:*) bad "$n: ${line#FAIL: }" ;;
      PASS:*) ok "$n: ${line#PASS: }" ;;
      *) echo "  $line" ;;
    esac
  done <<<"$out"
}
# Log in at the SDDM screen and check the desktop (openspec specs/desktop-kde). $1 names the
# boot in messages and screenshots.
desktop_check() {
  local n=$1 out
  echo "== desktop on $n ($(g uname -r))"
  [ "$(g systemctl get-default)" = graphical.target ] && ok "$n: default target graphical.target" \
    || bad "$n: default target $(g systemctl get-default)"
  wait_for 120 greeter_up && g "systemctl is-active display-manager.service" >/dev/null \
    && ok "$n: display-manager.service active, SDDM greeter running" \
    || { bad "$n: no SDDM greeter: $(g "systemctl is-active display-manager.service")"; shot "$n-no-greeter"
         g "journalctl -b -u 'display-manager*' --no-pager" > "$W/$n-dm.log" 2>&1; return; }
  look_login "$n"
  if wait_for 180 plasma_up; then
    ok "$n: $USERNAME logged in at SDDM: Wayland session with plasmashell"
    echo "    session: $(wayland_session)"
  else
    bad "$n: no Plasma Wayland session; sessions: $(g "loginctl list-sessions --no-legend" | tr '\n' ';')"
    shot "$n-no-plasma"; g "journalctl -b --no-pager" > "$W/$n-journal.log" 2>&1; return
  fi
  sleep 30; shot "$n-plasma"
  out=$(as_user busctl --user call org.kde.kwalletd6 /modules/kwalletd6 org.kde.KWallet isOpen s kdewallet 2>&1)
  # KWallet is off by default (decisions.md "KWallet off by default"): its D-Bus service exits,
  # no daemon runs and the login made no wallet.
  [[ $out != b\ * ]] && ! g "pgrep -u $USERNAME 'kwalletd|ksecretd'" >/dev/null 2>&1 \
    && ! g "ls /home/$USERNAME/.local/share/kwalletd/*.kwl" >/dev/null 2>&1 \
    && ok "$n: KWallet off, no wallet after the login" || bad "$n: KWallet is on: $out"
  look_check "$n"
  fonts_check "$n"
  baloo_check "$n"
  clipboard_check "$n"
  widgets_check "$n"

  # A USB disk plugged in while the user is logged in. It stays plugged in over a reboot.
  usb_seen || mon device_add usb-storage,bus=xhci.0,drive=usbstick,removable=on
  if wait_for 30 usb_seen; then
    out=$(as_user udisksctl mount --no-user-interaction -b /dev/disk/by-label/USBSTICK 2>&1)
    if [[ $out == Mounted* ]] && [ "$(as_user cat "/run/media/$USERNAME/USBSTICK/hello.txt" 2>&1)" = hello ]; then
      ok "$n: $USERNAME mounts a USB disk with no password and reads it"
    else
      bad "$n: USB disk as $USERNAME: $out"
    fi
    as_user udisksctl unmount --no-user-interaction -b /dev/disk/by-label/USBSTICK >/dev/null 2>&1
  else
    bad "$n: the test USB disk didn't show up in the guest"
  fi
  g "journalctl -b --no-pager" > "$W/$n-journal.log" 2>&1
  # A Qt service D-Bus-activated after a logout has stopped KWin finds no display and
  # aborts ("could not connect to display"): Plasma's logout race, seen with
  # xdg-desktop-portal-kde and ksecretd (docs/research/brave.md "Dock, links and logout").
  # Those dumps are listed as a note; any other dump fails.
  local pid exe real="" late=""
  while read -r pid exe; do
    [ -n "$pid" ] || continue
    if grep -q 'could not connect to display' < <(g "journalctl -b -q --no-pager _PID=$pid" 2>/dev/null); then
      late+="${exe##*/} "
    else
      real+="${exe##*/} "
    fi
  done < <(g "coredumpctl list --json=short --no-pager -S @\$(awk '/^btime/ {print \$2}' /proc/stat) 2>/dev/null" |
    python3 -c 'import json,sys
t=sys.stdin.read().strip()
for d in (json.loads(t) if t else []): print(d["pid"], d["exe"])')
  [ -z "$late" ] || echo "  NOTE $n: core dumps with no display, after a logout: $(tr ' ' '\n' <<<"$late" | sed '/^$/d' | sort | uniq -c | tr '\n' ' ')"
  [ -z "$real" ] && ok "$n: no core dumps in this boot" || bad "$n: core dumps in this boot: $(tr ' ' '\n' <<<"$real" | sed '/^$/d' | sort | uniq -c | tr '\n' ' ')"
}
# Every default app starts and is still running some seconds later.
apps_check() {
  local a state
  local apps=(dolphin konsole kate ark gwenview okular spectacle kcalc plasma-discover
              plasma-systemmonitor kwalletmanager5 vlc myrlyn)
  for a in "${apps[@]}"; do
    g "systemd-run --user -M $USERNAME@ -q --unit=test-$a -- $a" </dev/null >/dev/null 2>&1; sleep 3
  done
  sleep 20; shot apps
  for a in "${apps[@]}"; do
    state=$(g "systemctl --user -M $USERNAME@ show -p ActiveState -p Result -p ExecMainStatus test-$a" </dev/null | tr '\n' ' ')
    [[ $state == *ActiveState=active* ]] && ok "$a starts" || bad "$a: $state"
  done
  g "systemctl --user -M $USERNAME@ stop 'test-*'" </dev/null >/dev/null 2>&1
  # Heroic (HEROIC=on): an Electron app, slower to show its window; alone, for its screenshot.
  if [ "$HEROIC" = on ]; then
    g "systemd-run --user -M $USERNAME@ -q --unit=test-heroic -- heroic" </dev/null >/dev/null 2>&1
    sleep 45; shot heroic
    state=$(g "systemctl --user -M $USERNAME@ show -p ActiveState -p Result -p ExecMainStatus test-heroic" </dev/null | tr '\n' ' ')
    [[ $state == *ActiveState=active* ]] && ok "heroic starts" || bad "heroic: $state"
    echo "  CHECK the screenshot $W/heroic.ppm: Heroic's window"
    g "journalctl --user -M $USERNAME@ -u test-heroic --no-pager" > "$W/heroic.log" 2>&1
    g "systemctl --user -M $USERNAME@ stop test-heroic" </dev/null >/dev/null 2>&1
  fi
}

if [ "$RESUME" = 1 ]; then
  # Attach to a VM this script started earlier whose run was cut off; the install goes on.
  [ -e "/proc/$(cat "$W/qemu.pid" 2>/dev/null)" ] || { echo "no VM running in $W"; exit 1; }
  trap cleanup EXIT
  echo "== resume: the install already running in $W"
else
  rm -rf "$W" && mkdir -p "$W/oemdrv"
  ssh-keygen -q -t ed25519 -N '' -f "$W/key"
  cp "$vars" "$W/vars.bin"
  qemu-img create -q -f qcow2 "$W/disk.qcow2" 40G
  if [ "$DISKS" = several ]; then
    # Made from a folder (--rootdir, -d), so the marker files need no mount.
    mkdir -p "$W/data-a" "$W/data-b"
    echo keep-a > "$W/data-a/data-a.txt"; echo keep-b > "$W/data-b/data-b.txt"
    truncate -s 30G "$W/data-a.img" "$W/data-b.img"
    mkfs.btrfs -q -L "Data A" --rootdir "$W/data-a" "$W/data-a.img" \
      && mkfs.ext4 -q -L "Data B" -d "$W/data-b" "$W/data-b.img" || { echo "data disks: mkfs failed"; exit 1; }
    (cd "$W" && sha256sum data-a.img data-b.img) > "$W/data.sha256"
  fi

  # OEMDRV profile: a pre script, and on our ISO the varanus-post entry a user's profile
  # needs (its scripts replace ours). Nothing else is configured by it.
  python3 - "$W/key.pub" "$PACKAGED" > "$W/oemdrv/autoinst.json" <<'EOF'
import json, sys
key = open(sys.argv[1]).read().strip()
pre = ("#!/bin/bash\ninstall -d -m700 /root/.ssh\n"
       f"echo '{key}' > /root/.ssh/authorized_keys\nchmod 600 /root/.ssh/authorized_keys\n"
       "systemctl start sshd.service\n")
scripts = {"pre": [{"name": "test-ssh", "content": pre}]}
if sys.argv[2] == "1":
    scripts["post"] = [{"name": "varanus-post", "chroot": False,
                        "url": "file:///usr/libexec/varanus-installer/varanus-post.sh"}]
print(json.dumps({"scripts": scripts}))
EOF
  xorriso -as mkisofs -quiet -V OEMDRV -J -R -o "$W/oemdrv.iso" "$W/oemdrv" 2>/dev/null

  # Test settings, loaded after the package's profile: the repos (only when they differ from
  # the profile's), the locale, and the post scripts: the package's own plus test-ssh.
  python3 - installer/profile.json "$REPO_URL" "$MIRROR" \
    "${LOCAL_RPMS:+http://10.0.2.2:$MIRROR_PORT/local/}" "$LOCALE" "$KEYMAP" "$BRAVE" "$ENCRYPT" "$USERPW" "$HEROIC" "$TIMEZONE" \
    > "$W/test.json" 2> "$W/nrepos" <<'EOF' || { echo "test settings: $(cat "$W/nrepos")"; exit 1; }
import copy, json, sys
profile = json.load(open(sys.argv[1]))
url, mirror, local, locale, keymap, brave, encrypt, password, heroic, timezone = sys.argv[2:12]
cfg = {}
repos = profile["software"]["extraRepositories"]
if mirror == "1" or local:
    names = {"varanus-release": "Release"}
    # New aliases: Agama keeps a repo it already added when only the URL of its alias changes
    # (seen 2026-12-14: the OBS repos stayed in use, not the mirror).
    prefix = "mirror-" if mirror == "1" else ""
    repos = [dict(r, alias=prefix + r["alias"], url=url.format(p=names[r["alias"]]))
             if r["alias"] in names else r for r in repos]
    if local:
        repos.append({"alias": "varanus-local", "url": local, "allowUnsigned": True, "priority": 90})
    cfg["software"] = {"extraRepositories": repos}
# Brave unchecked, as a user unchecks it on the software page (seen in task 3.5).
if brave == "off":
    cfg.setdefault("software", {}).setdefault("patterns", {})["remove"] = ["varanus_brave"]
# Heroic checked, as a user checks it on the software page.
if heroic == "on":
    cfg.setdefault("software", {}).setdefault("patterns", {})["add"] = ["varanus_heroic"]
# An encrypted root: the profile's storage, with LUKS2 on the "/" partition. A load replaces
# the whole storage section, so all of it is repeated here.
if encrypt == "1":
    storage = copy.deepcopy(profile["storage"])
    roots = [p for d in storage["drives"] for p in d.get("partitions", [])
             if p.get("filesystem", {}).get("path") == "/"]
    if len(roots) != 1:
        sys.exit(f"ENCRYPT=1: {len(roots)} root partitions in the profile's storage")
    roots[0]["encryption"] = {"luks2": {"password": password}}
    cfg["storage"] = storage
l10n = {k: v for k, v in (("locale", locale), ("keymap", keymap), ("timezone", timezone)) if v}
if l10n:
    cfg["l10n"] = l10n
# Root ssh access to the installed system with the installer's key.
ssh = ("#!/bin/bash\ninstall -d -m700 /mnt/root/.ssh && cp /root/.ssh/authorized_keys /mnt/root/.ssh/ \\\n"
       "  && chroot /mnt systemctl enable sshd.service && echo ssh key copied > /var/log/test-ssh.log\n")
# MIRROR=1: the service's repo (varanus:release) points at OBS. Disable them in the target
# before varanus-post, whose step 6 zypper refreshes every enabled repo. A repo the user
# disables stays disabled when the service refreshes (tests/repos/install-test.sh).
# What the time zone looks like as varanus-post sees it: the config after the install, and the
# target's /etc/localtime (openspec add-timezone-offer task 1.1, design.md "Context").
pre_post = [{"name": "test-tz", "chroot": False, "content": (
    "#!/bin/bash\nexec >/var/log/test-tz.log 2>&1\n"
    "[ -e /var/log/varanus-post.log ] && echo 'order: after varanus-post' || echo 'order: before varanus-post'\n"
    "echo \"l10n: $(agama config show | jq -c '.l10n // \"absent\"')\"\n"
    "echo \"localtime: $(ls -l /mnt/etc/localtime 2>&1)\"\n"
    "echo \"readlink: $(readlink /mnt/etc/localtime 2>&1)\"\n")}]
if mirror == "1":
    import re
    aliases = ["varanus:" + a for a in
               re.findall(r'<repo\b[^>]*\balias="([^"]+)"', open("repos/repoindex.xml").read())]
    pre_post += [{"name": "test-mirror", "chroot": False, "content": (
        "#!/bin/bash\nexec >/var/log/test-mirror.log 2>&1\n"
        "[ -e /var/log/varanus-post.log ] && echo 'order: after varanus-post' || echo 'order: before varanus-post'\n"
        f"for a in {' '.join(aliases)}; do\n"
        "  zypper --root /mnt -n modifyrepo -d \"$a\" && echo \"disabled $a\" || echo \"disable $a FAIL\"\n"
        "done\n"
        # What zypp metadata the target holds as varanus-post sees it, with each entry's mtime
        # against now (openspec/changes/archive/2026-12-27-retry-vendor-install task 1.2, design.md D1 b).
        "echo \"-- zypp cache of /mnt, now $(date +%s)\"\n"
        "for e in /mnt/var/cache/zypp/raw/* /mnt/var/cache/zypp/solv/*; do\n"
        "  [ -e \"$e\" ] && echo \"cache ${e#/mnt/var/cache/zypp/} $(stat -c %Y \"$e\")\"\n"
        "done\n"
        "zypper --root /mnt -n lr -u -E | sed 's/^/repos /'\n")}]
# Ours as the profile names it (by URL), which a later load would otherwise drop.
cfg["scripts"] = {"post": pre_post + profile["scripts"]["post"]
                  + [{"name": "test-ssh", "chroot": False, "content": ssh}]}
print(json.dumps(cfg, indent=2))
print(len(repos), file=sys.stderr)
EOF
  printf '{"user": {"fullName": "Test Gamer", "userName": "%s", "password": "%s", "hashedPassword": false}}\n' \
    "$USERNAME" "$USERPW" > "$W/user.json"
  # DISKS=several: the profile's storage on vdc, as Change target disk writes it
  # (installer.md "Several disks": search.condition.name). A load replaces the whole storage
  # section, so all of it is repeated.
  python3 -c '
import json, sys
st = json.load(open(sys.argv[1]))["storage"]
st["drives"][0]["search"] = {"condition": {"name": "/dev/vdc"}}
print(json.dumps({"storage": st}))' installer/profile.json > "$W/storage.json"


  if [ "$PACKAGED" = 1 ]; then
    # The boot menu isn't visible here (-display none), so read it from the ISO.
    xorriso -osirrox on -indev "$ISO" -extract /boot/grub2/grub.cfg "$W/iso-grub.cfg" >/dev/null 2>&1
    grep -q 'menuentry "Install Varanus KDE (x86_64)"' "$W/iso-grub.cfg" 2>/dev/null \
      && ok "ISO boot menu: Install Varanus KDE (x86_64)" || bad "ISO boot menu entry missing (see $W/iso-grub.cfg)"
    # The Varanus theme (openspec add-iso-branding, design.md D4); the boot look itself is
    # tests/branding/vm-iso-look.sh.
    # shellcheck disable=SC2016  # $root is GRUB's, matched literally
    grep -qF 'set theme=($root)/boot/grub2/themes/varanus/theme.txt' "$W/iso-grub.cfg" \
      && ok "ISO grub.cfg sets the theme themes/varanus/theme.txt" \
      || bad "ISO grub.cfg theme lines: $(grep -E 'set theme=' "$W/iso-grub.cfg" | tr -s ' ' | tr '\n' ';')"
    out=$(xorriso -indev "$ISO" -ls /boot/grub2/themes/varanus/theme.txt 2>/dev/null | grep -c "theme.txt")
    [ "$out" -ge 1 ] && ok "ISO has boot/grub2/themes/varanus/theme.txt" \
      || bad "ISO themes: $(xorriso -indev "$ISO" -ls /boot/grub2/themes 2>/dev/null | grep -v '^xorriso' | tr '\n' ' ')"
  fi

  echo "== boot the Agama ISO ($(basename "$(realpath "$ISO")")), secure boot: $SB"
  qemu_up -drive file="$W/oemdrv.iso",if=virtio,format=raw,readonly=on \
    -drive file="$ISO",media=cdrom,readonly=on || exit 1
  trap cleanup EXIT
  wait_long_ssh || { bad "no ssh into the installer (OEMDRV pre script)"; exit 1; }
  ok "OEMDRV autoinst.json picked up (pre script ran)"
  echo "  agama: $(g "rpm -q agama agama-products-opensuse | tr '\n' ' '")"
  echo "  kernel cmdline: $(g cat /proc/cmdline)"

  echo "== configure: varanus-installer package, test settings, then the user"
  # ssh works once the OEMDRV pre script has run, which is while agama-autoinstall is still
  # loading that profile; it logs "Configuration loaded" only after. Stopping it then cut the
  # load short (2026-12-23, Build6.2), so wait for that line first (up to 60 s).
  if [ "$PACKAGED" = 1 ]; then
    for _ in $(seq 60); do
      g "journalctl -b -u agama-autoinstall.service --no-pager | grep -q 'Configuration loaded from'" && break
      sleep 1
    done
  fi
  g "systemctl mask --runtime --now agama-autoinstall.service" >/dev/null 2>&1
  if [ "$PACKAGED" = 1 ]; then
    gput "$W/test.json" "$W/user.json" || exit 1
    echo "  live system: $(g "rpm -q varanus-installer agama-products-opensuse | tr '\n' ' '")"
    g "rpm -q varanus-installer" >/dev/null 2>&1 && ! g "rpm -q agama-products-opensuse" >/dev/null 2>&1 \
      && ok "ISO carries varanus-installer, not agama-products-opensuse" || bad "ISO packages (see above)"
    g "test -e /dev/disk/by-label/Install-Varanus-KDE-x86_64" \
      && ok "ISO volume label Install-Varanus-KDE-x86_64" || bad "ISO volume label: $(g 'ls /dev/disk/by-label' | tr '\n' ' ')"
    [ "$(g "systemctl is-enabled varanus-installer-profile.service")" = enabled ] \
      && ok "profile unit enabled in the image" || bad "profile unit not enabled"
    # A v3 CPU (-cpu host) passes the check; tests/installer/cpu-vm-test.sh covers a v2 one.
    g "systemctl is-active varanus-installer-cpu-check.service gdm.service >/dev/null && ! test -e /run/varanus-installer/cpu-unsupported" \
      && ok "CPU check passed, kiosk (gdm) running" \
      || bad "CPU check or gdm: $(g "systemctl is-active varanus-installer-cpu-check.service gdm.service" | tr '\n' ' ')"
    g "systemctl is-active varanus-installer-profile.service" > "$W/load-profile.log" 2>&1 \
      && ok "varanus-installer-profile.service loaded the profile at boot" \
      || bad "profile unit at boot: $(cat "$W/load-profile.log")"
  else
    gput "$INST_RPM" "$W/test.json" "$W/user.json" || exit 1
    g "rpm -i /root/$(basename "$INST_RPM")" > "$W/rpm-install.log" 2>&1 \
      && ok "varanus-installer installed in the live system (its Requires are on the ISO)" \
      || { bad "rpm -i varanus-installer: $(tail -3 "$W/rpm-install.log")"; exit 1; }
    [ "$(g "systemctl is-enabled varanus-installer-profile.service")" = enabled ] \
      && ok "profile unit enabled by the preset" || bad "profile unit not enabled"
    if [ -n "$TW_MIRROR" ]; then
      # Agama reads products.d when it restarts below.
      g "sed -i 's#https://download.opensuse.org/\(tumbleweed\|update/tumbleweed\)/#$TW_MIRROR/\1/#' /usr/share/agama/products.d/varanus.yaml"
      n=$(g "grep -c '$TW_MIRROR/' /usr/share/agama/products.d/varanus.yaml")
      [ "$n" = 3 ] && ok "product repos point at $TW_MIRROR" || bad "product repos on $TW_MIRROR: $n of 3"
    fi
    # Started right after the web server, as at boot: load-profile has to wait for it.
    g "systemctl restart agama.service agama-web-server.service && systemctl start varanus-installer-profile.service" \
      > "$W/load-profile.log" 2>&1 \
      && ok "varanus-installer-profile.service loaded the profile right after a web server restart" \
      || bad "profile unit: $(tail -5 "$W/load-profile.log")"
  fi
  g "journalctl -b -u varanus-installer-profile.service -u agama-autoinstall.service --no-pager" >> "$W/load-profile.log" 2>&1
  # On our ISO agama-autoinstall has also loaded the OEMDRV profile (pre script) by now.
  c=$(g "agama config show") || c='{}'
  printf '%s\n' "$c" > "$W/config-after-profile.json"
  missing=$(python3 -c '
import json, sys
c = json.loads(sys.argv[1])
sw, sc = c.get("software", {}), c.get("scripts", {})
checks = {"product Varanus": c.get("product", {}).get("id") == "Varanus",
          "onlyRequired": sw.get("onlyRequired") is True,
          "1 repo": len(sw.get("extraRepositories", [])) == 1,
          "no Brave repo": not [r for r in sw.get("extraRepositories", []) if "brave" in r.get("alias", "")],
          "post script by URL": [(s["name"], s.get("url")) for s in sc.get("post", [])]
                               == [("varanus-post", "file:///usr/libexec/varanus-installer/varanus-post.sh")],
          "storage": "storage" in c}
print(", ".join(k for k, v in checks.items() if not v))' "$c")
  [ -z "$missing" ] && ok "profile in Agama: product Varanus, onlyRequired, 1 repo and no Brave repo, post script by URL, storage" \
    || bad "profile in Agama after the unit lacks: $missing (full: $W/config-after-profile.json)"
  if [ "$PACKAGED" = 1 ]; then
    grep -q 'Configuration loaded from label://OEMDRV/autoinst.json' "$W/load-profile.log" \
      && ok "agama-autoinstall loaded the OEMDRV profile after our unit" || bad "OEMDRV profile not loaded (see $W/load-profile.log)"
    g "test -s /run/agama/scripts/post/varanus-post" && ok "Agama fetched varanus-post from its file:// URL" \
      || bad "varanus-post not staged under /run/agama/scripts/post"
  fi
  [ "$BOOT_ONLY" = 1 ] && { echo "fails: $fails (BOOT_ONLY: no install; logs in $W)"; exit "$fails"; }
  g "agama config load < /root/test.json" > "$W/load-test.log" 2>&1 \
    && ok "test settings loaded" || bad "test settings load: $(tail -5 "$W/load-test.log")"
  g "agama config load < /root/user.json" > "$W/load-user.log" 2>&1 && ok "first user loaded" \
    || bad "user load: $(tail -5 "$W/load-user.log")"
  # Recorded without the password value.
  g "agama config show" | python3 -c '
import json, sys
c = json.load(sys.stdin)
u = c.get("user", {})
print("  config: product", c.get("product", {}).get("id"),
      "| onlyRequired", c.get("software", {}).get("onlyRequired"),
      "| repos", len(c.get("software", {}).get("extraRepositories", [])), "(expected '"$(cat "$W/nrepos")"')",
      "| post scripts", len(c.get("scripts", {}).get("post", [])),
      "| user", u.get("userName"), "| password shown in plain text:",
      bool(u.get("password")) and not u.get("hashedPassword"),
      "| l10n", c.get("l10n", c.get("localization")),
      "| encrypted:", sorted({k for d in c.get("storage", {}).get("drives", [])
                              for p in d.get("partitions", []) for k in p.get("encryption", {})}) or "no")'

  if [ -n "$LOCAL_RPMS" ]; then
    # allowUnsigned covers repo metadata only: zypp still asks about each unsigned package,
    # and predefined answers load only before the install starts.
    find build-out/vm/varanus-mirror/local -name '*.rpm' -printf '%f\n' | python3 -c '
import json, sys
names = [f.rsplit("-", 2)[0] for f in sys.stdin.read().split()]
print(json.dumps({"answers": [{"class": "packageProvideError", "data": {"package": n}, "answer": "Ignore"}
                              for n in names]}))' > "$W/answers.json"
    gput "$W/answers.json" && g "agama questions answers /root/answers.json" \
      && ok "answers for unsigned local packages loaded" || bad "load answers.json"
  fi
  if [ "$PACKAGED" = 0 ]; then
    # The web server restart above leaves the kiosk on "Log in as root" (seen 2026-12-13),
    # so dialogs such as the MokManager notice would not show. Log it in with a throwaway
    # root password (this VM only).
    # Nothing has focus on that page: Tab moves to the password field.
    g "echo 'root:$USERPW' | chpasswd" && keys tab && typetext "$USERPW" && keys ret
    sleep 5; shot kiosk-login
    echo "  screenshot: $W/kiosk-login.ppm (the kiosk logged in, not the login page)"
  fi
  # The disk notice (openspec installer-disk-notice): disk-notice, started by the profile
  # unit, logs one RESULT line once the proposal has settled (up to 180 s).
  out=
  for _ in $(seq 100); do
    out=$(g "journalctl -b -u varanus-installer-profile.service -o cat --no-pager | grep '^RESULT disk notice'") && break
    sleep 2
  done
  echo "  ${out:-no disk notice result}"
  g "agama questions list" > "$W/questions-disk.json" 2>&1
  if [ "$DISKS" = several ]; then
    # vdd is the OEMDRV disk: not counted.
    [ "$out" = "RESULT disk notice asked: /dev/vda of /dev/vda /dev/vdb /dev/vdc" ] \
      && ok "disk notice asked: vda, the first of 3 disks (OEMDRV not counted)" || bad "disk notice: ${out:-no result}"
    txt=$(python3 -c '
import json, sys
q = [q for q in json.load(open(sys.argv[1])) if q.get("class") == "varanusDiskNotice"]
# Agama 25 (the stock ISO) drops the title; 26 (our ISO) shows it as the heading.
print(q[0].get("title", "no title") + " | " + q[0]["text"] if q else "")' "$W/questions-disk.json" 2>&1)
    [[ $txt == *"installed on vda (Disk, 30 GiB)"*'btrfs "Data A"'*"Change target disk"* ]] \
      && ok "disk notice pending: names vda, its size and content, and Change target disk" \
      || bad "disk notice text: ${txt:-not pending} (see $W/questions-disk.json)"
    sleep 3; shot disk-notice
    echo "  CHECK the screenshot $W/disk-notice.ppm: the disk notice over Agama's page"
    # OK has the focus, as in the MOK notice.
    keys ret; sleep 5
    grep -q varanusDiskNotice <<<"$(g "agama questions list" 2>&1)" \
      && bad "disk notice still pending after OK" || ok "disk notice gone after OK"
    gput "$W/storage.json" && g "agama config load < /root/storage.json" > "$W/load-storage.log" 2>&1 \
      && ok "storage on vdc loaded" || bad "storage load: $(tail -5 "$W/load-storage.log")"
    # The proposal puts / on vdc and deletes nothing on the data disks.
    out=
    for _ in $(seq 30); do
      out=$(g "curl -sfk -H \"Authorization: Bearer \$(cat /run/agama/token)\" http://localhost/api/proposal" | python3 -c '
import json, sys
st = json.load(sys.stdin)["storage"]
root = [d["name"] for d in st["devices"]
        if "/" in [p.get("filesystem", {}).get("mountPath") for p in [d] + d.get("partitions", [])]]
touched = sorted({w for a in st["actions"] for w in a["text"].split() if w.startswith("/dev/vd")})
print(" ".join(root), "|", " ".join(touched))' 2>/dev/null)
      [[ $out == "/dev/vdc |"* ]] && break
      sleep 2
    done
    [[ $out =~ ^/dev/vdc\ \|(\ /dev/vdc[0-9]*)+$ ]] && ok "proposal: / on vdc, only vdc touched" \
      || bad "proposal: / on and devices touched: ${out:-no proposal}"
  else
    [ "$out" = "RESULT disk notice not needed: 1 disk" ] && ok "no disk notice with one disk" \
      || bad "disk notice with one disk: ${out:-no result}"
    grep -q varanusDiskNotice "$W/questions-disk.json" && bad "disk notice pending with one disk" \
      || ok "no disk notice question"
  fi
  # Heroic in the software step (openspec add-heroic, specs/installer-software): as the web UI
  # gets it, from /api/system with the root token; then the pattern list (hash route) in the
  # kiosk's Firefox. Its URL bar is hidden (Ctrl+L does nothing), so the page opens in a new
  # tab by Firefox's remote command, run with the running Firefox's environment and profile.
  # The tab stays: it is a whole Agama UI and shows the questions as the first tab does.
  # Agama lists no patterns until it has read the repos: on 2026-12-30 the first read came back
  # with an empty list and the web UI showed Heroic a moment later. Wait up to 3 min for any.
  for _ in $(seq 36); do
    g "curl -sfk -H \"Authorization: Bearer \$(cat /run/agama/token)\" http://localhost/api/system" \
      > "$W/api-system.json" 2>&1 || echo "  /api/system: curl failed"
    python3 -c 'import json, sys; sys.exit(not json.load(open(sys.argv[1])).get("software", {}).get("patterns"))' \
      "$W/api-system.json" 2>/dev/null && break
    sleep 5
  done
  out=$(python3 -c '
import json, sys
def walk(o):
    if isinstance(o, dict):
        if o.get("name") == "varanus_heroic":
            yield o
        for v in o.values():
            yield from walk(v)
    elif isinstance(o, list):
        for v in o:
            yield from walk(v)
try:
    found = list(walk(json.load(open(sys.argv[1]))))
except ValueError as e:
    sys.exit(f"not JSON: {e}")
if not found:
    sys.exit("varanus_heroic not listed")
p = found[0]
print(p.get("category"), p.get("preselected"), p.get("order"), p.get("summary"))' "$W/api-system.json" 2>&1)
  [[ $out == "Gaming False "* ]] && ok "/api/system lists varanus_heroic: category Gaming, not preselected ($out)" \
    || bad "/api/system varanus_heroic: $out (see $W/api-system.json)"
  sel=$(g "agama config show" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("software", {}).get("patterns"))')
  echo "  config software.patterns: $sel"
  if [ "$HEROIC" = on ]; then
    [[ $sel == *varanus_heroic* ]] && ok "Heroic checked in the config" || bad "varanus_heroic not in the config's patterns"
  else
    [[ $sel != *varanus_heroic* ]] && ok "Heroic not checked in the config" || bad "varanus_heroic in the config's patterns"
  fi
  cat > "$W/firefox-tab.sh" <<'EOF2'
#!/bin/bash
# Opens $1 in a new tab of the kiosk's running Firefox, with its environment and profile.
pid=$(pgrep -o -x firefox) || { echo "no firefox running"; exit 1; }
prof=$(tr '\0' '\n' < "/proc/$pid/cmdline" | sed -n '/^--profile$/{n;p}')
mapfile -d '' envs < "/proc/$pid/environ"
cd / && exec env -i "${envs[@]}" /usr/lib64/firefox/firefox --profile "$prof" --new-tab "$1"
EOF2
  gput "$W/firefox-tab.sh" && g "bash /root/firefox-tab.sh 'http://localhost/#/software/patterns/select'" \
    > "$W/firefox-remote.log" 2>&1 || echo "  NOTE Firefox remote command failed: $(tail -2 "$W/firefox-remote.log")"
  sleep 10; shot software-patterns
  echo "  CHECK the screenshot $W/software-patterns.ppm: heading Gaming, Heroic $([ "$HEROIC" = on ] && echo checked || echo unchecked)"
  if [ "$BRAVE" = unreachable ]; then
    g "echo '127.0.0.1 $BRAVE_HOST' >> /etc/hosts" && echo "  Brave's server refused in the live system"
  fi
  if [ "$NO_HWCAPS_NET" = 1 ]; then
    # A transient unit, so it outlives this ssh call and Agama's script runner. varanus-post
    # truncates its log at its start, so the line seen is this run's.
    # Kept off until the live system powers off: NetworkManager re-adds a route when the
    # next DHCP lease or IPv6 router advertisement comes in.
    cat > "$W/hwcaps-cut.sh" <<'EOF2'
#!/bin/bash
until grep -q '^-- hwcaps: zypper refresh exit' /var/log/varanus-post.log 2>/dev/null; do sleep 0.1; done
ip route del default; ip -6 route del default
echo "cut at $(date +%T.%N), default routes left: $(ip route show default; ip -6 route show default)" \
  > /var/log/test-hwcaps-cut.log
while sleep 1; do
  ip route del default 2>/dev/null && echo "IPv4 default route back at $(date +%T), dropped" >> /var/log/test-hwcaps-cut.log
  ip -6 route del default 2>/dev/null && echo "IPv6 default route back at $(date +%T), dropped" >> /var/log/test-hwcaps-cut.log
done
EOF2
    gput "$W/hwcaps-cut.sh" && g "systemd-run --unit=test-hwcaps-cut --collect bash /root/hwcaps-cut.sh" \
      && echo "  the live system's default routes dropped once post step 6d has refreshed"
  fi
  echo "== agama install (log: $W/install.log)"
  g "nohup bash -c 'agama install; echo rc=\$?' > /var/log/varanus-install.log 2>&1 &" </dev/null
fi
start=$(date +%s)
# pgrep's 1 means agama is done; ssh's own 255 (a busy host timing out) means ask again.
while :; do
  g "pgrep -f '^agama install'" >/dev/null 2>&1; rc=$?
  [ "$rc" = 1 ] && break
  (( $(date +%s) - start > 7200 )) && { bad "install still running after 2 h"; break; }
  sleep 20
done
g "cat /var/log/varanus-install.log" > "$W/install.log" 2>&1
echo "  install took $(( ($(date +%s) - start) / 60 )) min; $(tail -1 "$W/install.log")"
grep -q '^rc=0' "$W/install.log" && ok "agama install" || { bad "agama install"; tail -20 "$W/install.log"; }
g "cat /var/log/varanus-post.log" > "$W/post.log" 2>&1
[ "$NO_HWCAPS_NET" = 1 ] && g "cat /var/log/test-hwcaps-cut.log" > "$W/hwcaps-cut.log" 2>&1
grep -q '^== varanus-post' "$W/post.log" && ok "post script ran" || bad "post script did not run"
grep -q 'ssh key copied' <<<"$(g "cat /var/log/test-ssh.log" 2>/dev/null)" && ok "test-ssh post script ran" \
  || bad "test-ssh post script did not run (scripts.post replaced, not merged?)"
sed -n 's/^RESULT /  post: /p; s/^-- /  post: /p' "$W/post.log"
g "cat /var/log/test-tz.log" > "$W/test-tz.log" 2>&1
grep -qx 'order: before varanus-post' "$W/test-tz.log" && ok "test-tz post script ran before varanus-post" \
  || bad "test-tz post script: $(head -1 "$W/test-tz.log")"
sed -n '/^order/!s/^/  test-tz: /p' "$W/test-tz.log"
if [ "$MIRROR" = 1 ]; then
  g "cat /var/log/test-mirror.log" > "$W/test-mirror.log" 2>&1
  grep -qx 'order: before varanus-post' "$W/test-mirror.log" && ok "test-mirror post script ran before varanus-post" \
    || bad "test-mirror post script: $(head -1 "$W/test-mirror.log")"
  n=$(grep -c '^disabled varanus:' "$W/test-mirror.log")
  [ "$n" = 1 ] && ok "test-mirror: the service's repo disabled in the target" \
    || bad "test-mirror: $(grep -v '^order' "$W/test-mirror.log" | tr '\n' ' ')"
fi
# Post script step 6 (openspec add-brave design.md D1, D9, D10).
case $BRAVE in
  on) grep -qE '^RESULT vendor brave-browser installed on try [1-3] of 3: brave-browser' "$W/post.log" \
        && ok "post: Brave installed after the install" || bad "post: Brave not installed (see $W/post.log)" ;;
  off) grep -q '^RESULT vendor brave-browser not picked' "$W/post.log" \
        && ok "post: Brave not picked" || bad "post: Brave not reported as not picked" ;;
  unreachable)
    grep -q '^RESULT vendor brave-browser install FAIL after 3 tries: repo and keys kept' "$W/post.log" \
      && ok "post: Brave failed, repo and keys kept" || bad "post: no Brave failure line"
    # Agama shows one question at a time, oldest first: with Secure Boot on the MOK notice
    # (asked earlier, step 3b) is on top, and Brave's comes after its OK (seen 2026-12-17).
    # Its screenshot and answer follow the MOK block below.
    g "agama questions list" > "$W/questions-vendor.json" 2>&1
    grep -q varanusVendorNotice "$W/questions-vendor.json" && ok "Brave notice pending in Agama" \
      || bad "no Brave notice (see $W/questions-vendor.json)" ;;
esac
# The retry's try lines (openspec/changes/archive/2026-12-27-retry-vendor-install design.md D2, task 3.2): one
# per try, a mirror list removal before each retry, and as many tries as the RESULT names.
if [ "$BRAVE" != off ]; then
  nt=$(grep -c '^-- vendor brave-browser: try [1-3] of 3$' "$W/post.log")
  nr=$(grep -c '^-- vendor brave-browser: removed [0-9]* cached mirror list files$' "$W/post.log")
  want=$(sed -n 's/^RESULT vendor brave-browser installed on try \([1-3]\) of 3:.*/\1/p' "$W/post.log")
  [ "$BRAVE" = unreachable ] && want=3
  echo "  post: Brave tries: $nt, mirror list removals: $nr"
  [ -n "$want" ] && [ "$nt" = "$want" ] && [ "$nr" = $((want - 1)) ] \
    && ok "post: Brave tries match the result ($want)" \
    || bad "post: Brave tries $nt, removals $nr, result says ${want:-none}"
fi
# Step 6c with Heroic checked: the app the pattern requires is marked as installed by the user.
if [ "$HEROIC" = on ]; then
  grep -q '^RESULT pattern apps marked user-installed:.* heroic-games-launcher\( \|$\)' "$W/post.log" \
    && ok "post: heroic-games-launcher marked user-installed" || bad "post: no user-installed line for Heroic (see $W/post.log)"
fi
# Step 4c (openspec change add-release-package D7, add-release-flow D7): when post runs, Agama
# has already written the profile's repo file (mirror-varanus-release with MIRROR=1, else the
# plain varanus-release), and the varanus service's; post removes the plain one.
pre=$(grep -m1 '^-- repos:' "$W/post.log")
want='varanus-release.repo'; [ "$MIRROR" = 1 ] && want='mirror-varanus-release.repo'
[[ " $pre " == *" $want "* && " $pre " == *" varanus:release.repo "* ]] \
  && ok "post: the profile's repo files ($want) and the service's are there when post runs" \
  || bad "post: repo files when post runs: ${pre#-- repos: }"
grep -q '^RESULT plain varanus repo files removed: [0-9]*; service repos: 1' "$W/post.log" \
  && ok "post: $(sed -n 's/^RESULT \(plain varanus repo files removed.*\)/\1/p' "$W/post.log")" \
  || bad "post: $(grep -h '^RESULT plain varanus repo' "$W/post.log" || echo 'no step 4c result')"
grep -q '^RESULT processes left in the target: none' "$W/post.log" || echo "  post: processes were left in the target and stopped"
# Step 4b (openspec change add-flat-boot-menu): the flat GRUB menu was set and grub.cfg rebuilt.
grep -q '^RESULT grub menu: .*submenus=0 ' "$W/post.log" && ok "post: flat GRUB menu set, grub.cfg rebuilt" \
  || bad "post: $(grep -h '^RESULT grub menu' "$W/post.log" || echo 'no grub menu result')"
if [ "$SB" = 1 ]; then
  grep -q '^RESULT mok import via .* ok' "$W/post.log" && ok "MOK cert queued" || bad "MOK cert not queued"
  # The MokManager notice: an Agama question left pending for the user (installer/varanus-post.sh 3b).
  g "agama questions list" > "$W/questions.json" 2>&1
  grep -q varanusMokNotice "$W/questions.json" && ok "MokManager notice pending in Agama" \
    || bad "no MokManager notice (see $W/questions.json)"
  shot mok-notice
  echo "  CHECK the screenshot $W/mok-notice.ppm: the notice dialog over Agama's page"
  # OK has the focus: Enter answers it, and the waiting `agama questions ask` deletes it.
  keys ret; sleep 5; shot mok-notice-ok
  grep -q varanusMokNotice <<<"$(g "agama questions list" 2>&1)" \
    && bad "MokManager notice still pending after OK" || ok "MokManager notice gone after OK"
  echo "  post: notice answer: $(g "cat /var/log/varanus-mok-notice.log" 2>&1 | tr -d '\n ')"
else
  # Secure Boot off: no MOK request, or shim shows MokManager at the next boot for nothing.
  grep -q '^RESULT mok import skipped' "$W/post.log" && grep -q '^-- MOK: pending after: 0' "$W/post.log" \
    && ok "MOK import skipped, nothing pending" || bad "MOK request queued with Secure Boot off"
  grep -q varanusMokNotice <<<"$(g "agama questions list" 2>&1)" && bad "MokManager notice shown with Secure Boot off" \
    || ok "no MokManager notice"
fi
if [ "$BRAVE" = unreachable ]; then
  # Brave's notice is now the one on screen; OK has the focus, as in the MOK notice.
  shot vendor-notice
  echo "  CHECK the screenshot $W/vendor-notice.ppm: Brave's notice over Agama's page"
  keys ret; sleep 5
  grep -q varanusVendorNotice <<<"$(g "agama questions list" 2>&1)" \
    && bad "Brave notice still pending after OK" || ok "Brave notice gone after OK"
  echo "  post: Brave notice answer: $(g "cat /var/log/varanus-vendor-notice.log" 2>&1 | tr -d '\n ')"
fi
g "journalctl -b --no-pager" > "$W/installer-journal.log" 2>&1
g "tar czf - /var/log/agama* 2>/dev/null" > "$W/agama-logs.tgz" 2>/dev/null

echo "== power off, boot the installed disk"
g "systemctl poweroff" >/dev/null 2>&1
for _ in $(seq 60); do [ -e "/proc/$(cat "$W/qemu.pid" 2>/dev/null)" ] || break; sleep 2; done
stop_vm; mv "$W/serial.log" "$W/serial-install.log"
[ "$DISKS" = several ] && data_check "after the install"
rm -f "$W/usb.img"; truncate -s 64M "$W/usb.img"
echo hello > "$W/hello.txt"
mkfs.vfat -n USBSTICK "$W/usb.img" >/dev/null && mcopy -i "$W/usb.img" "$W/hello.txt" ::hello.txt || exit 1
# desktop_check plugs the disk in later, so the firmware never sees it at the first boot.
# Absolute path: QEMU opens it again at the hot-plug, and -daemonize has changed its cwd to /.
[ -n "$SCREEN" ] && VGA=(-vga none -device "VGA,edid=on,xres=${SCREEN%x*},yres=${SCREEN#*x},vgamem_mb=128")
# decisions.md "Default boot kernel": under Secure Boot the cert isn't enrolled at install
# time, so the post script's varanus-secureboot run picks kernel-default; kernel-cachyos
# follows from the next boot (checked at the end). Without Secure Boot, kernel-cachyos now.
first=cachyos; [ "$SB" = 1 ] && first=default
qemu_up -device qemu-xhci,id=xhci -drive if=none,id=usbstick,format=raw,file="$(realpath "$W/usb.img")" || exit 1
if [ "$SB" = 1 ]; then
  # First boot: shim finds the queued key and starts MokManager (see tests/lib/vm.sh reboot_vm).
  timeout 120 bash -c "until grep -aq 'BdsDxe: starting' '$W/serial.log'; do sleep 0.2; done"
  sleep 2; shot mok-prompt
  keys spc; keys down ret; keys down ret; keys down ret
  typetext "$MOKPW"
  keys ret; shot mok-done; keys ret
else
  # Without Secure Boot nothing should stop the boot. A queued key would bring up MokManager
  # ("Press any key", 10 s timeout; seen with varanus-installer 0.2.1): screenshot that moment.
  timeout 120 bash -c "until grep -aq 'BdsDxe: starting' '$W/serial.log'; do sleep 0.2; done"
  sleep 3; shot mok-prompt
  echo "  CHECK the screenshot $W/mok-prompt.ppm: GRUB or the boot, not MokManager"
fi
# GRUB's menu, the splash (with ENCRYPT=1 a wrong disk password, then the right one) and the
# login screen, then ssh.
boot_check "boot1-kernel-$first" 0 wrong || { bad "no ssh into the installed system"; exit 1; }
ok "installed system boots, ssh up"
if [ "$DISKS" = several ]; then
  src=$(g "findmnt -no SOURCE /")
  [[ $src == /dev/vdc* ]] && ok "/ is on vdc, the disk picked ($src)" || bad "/ is on ${src:-?}, not vdc"
fi

echo "== installed system"
running=$(g uname -r)
echo "  kernel: $running; cmdline: $(g cat /proc/cmdline)"
echo "  varanus-secureboot state: $(g "cat /var/lib/varanus-secureboot/default-kernel 2>&1" | tr '\n' ' ')"
[[ $running == *-$first ]] && ok "first boot: kernel-$first" || bad "first boot is $running, not kernel-$first"
state=$(g "timeout 300 systemctl is-system-running --wait")
[ "$state" = running ] && ok "system running" || { bad "system state: $state"; g "systemctl --failed --no-legend" | sed 's/^/    /'; }
if [ "$SB" = 1 ]; then
  grep -q 'SecureBoot enabled' <<<"$(g mokutil --sb-state)" && ok "SecureBoot enabled" || bad "SB: $(g mokutil --sb-state 2>&1)"
  g "mokutil --list-enrolled | grep -q 'OBS Project'" && ok "OBS cert enrolled with the user's password" || bad "OBS cert not enrolled"
else
  echo "  SB state: $(g mokutil --sb-state 2>&1 | tr '\n' ' ')"
  echo "  MOK requests still pending: $(g "mokutil --list-new 2>&1 | grep -c 'Subject:'")"
  g "test -e /run/varanus-secureboot/enroll-needed" && bad "varanus-secureboot flags enrollment with Secure Boot off" \
    || ok "no enrollment flag with Secure Boot off"
fi
grep -qx Enforcing <<<"$(g getenforce)" && ok "SELinux enforcing" || bad "SELinux: $(g getenforce 2>&1)"
# patterns-glibc-hwcaps-x86_64_v3 is let through: zypp adds it on any x86-64-v3 CPU through its
# Supplements (glibc + CPU modalias), even with onlyRequired.
pats=$(g "rpm -qa 'patterns-*' | grep -v '^patterns-glibc-hwcaps-'")
[ -z "$pats" ] && ok "no patterns installed (hwcaps trigger aside: $(g "rpm -qa 'patterns-glibc-hwcaps-*'"))" \
  || bad "patterns installed: $(tr '\n' ' ' <<<"$pats")"
echo "  packages installed: $(g 'rpm -qa | wc -l')"
# Optimized library copies (openspec add-hwcaps-tool design.md D7, task 4.2): post step 6d
# installed every copy the CPU can use; NO_HWCAPS_NET=1 (task 4.3) expects the FAIL line and
# the copies listed instead.
echo "  post: $(grep -h '^RESULT hwcaps' "$W/post.log" || echo 'no hwcaps result')"
left=$(g "varanus-hwcaps --names" 2>&1)
echo "  hwcaps: $(g "rpm -qa '*-x86-64-v[0-9]' | wc -l") copies installed"
if [ "$NO_HWCAPS_NET" = 1 ]; then
  cutlog=$(grep '^cut ' "$W/hwcaps-cut.log" 2>/dev/null)
  [ -n "$cutlog" ] && ok "hwcaps net: $cutlog" || bad "hwcaps net: the cut never fired (live system)"
  grep -v '^cut ' "$W/hwcaps-cut.log" 2>/dev/null | sed 's/^/  hwcaps net: /'
  grep -q '^RESULT hwcaps FAIL' "$W/post.log" && ok "post: hwcaps FAIL logged, install finished" \
    || bad "post: no hwcaps FAIL line"
  [ -n "$left" ] && ok "hwcaps: copies listed after boot: $(wc -l <<<"$left")" || bad "hwcaps: nothing listed"
else
  grep -q '^RESULT hwcaps ok' "$W/post.log" && ok "post: hwcaps ok" || bad "post: hwcaps not ok"
  [ -z "$left" ] && ok "hwcaps: nothing missing" || bad "hwcaps: missing: $(tr '\n' ' ' <<<"$left")"
fi
for p in varanus-base varanus-gaming varanus-desktop-kde; do
  g "rpm -q $p" >/dev/null && ok "$(g "rpm -q $p") installed" || bad "$p missing"
done
g "test -s /etc/geoclue/conf.d/20-varanus-location.conf && rpm -q geoclue2" >/dev/null \
  && ok "geoclue2 installed, location drop-in present" || bad "geoclue2 or 20-varanus-location.conf missing"
# LC_ALL=C: the messages are parsed, and a LOCALE run translates them.
inr=$(g "LC_ALL=C zypper -n --no-refresh inr --dry-run 2>/dev/null | grep -cE '^ *[a-z0-9]' ")
echo "  zypper inr --dry-run would add Recommends: $(g "LC_ALL=C zypper -n --no-refresh inr --dry-run 2>/dev/null | grep -E 'NEW package|new packages? to install'" | tr '\n' ' ') ($inr lines)"
g "test -f /usr/etc/zypp/zypp.conf.d/50-varanus.conf" && ok "varanus-settings onlyRequires drop-in present" || bad "no 50-varanus.conf"
g "zypper -n --no-refresh lr -u" | grep -ci varanus | xargs -I{} echo "  varanus repos in the target: {}"
# Varanus repos (openspec change add-release-package D7, D8). With MIRROR=1 only the mirror
# (and varanus-local) may be refreshed: the service's repos at OBS are disabled and have no cache.
if [ "$MIRROR" = 1 ]; then
  mirror_repo_checks() {   # $1: when
    local d e r
    d=$(g "zypper -n --no-refresh lr -d" | awk -F'|' '{gsub(/ /,""); if ($2 ~ /^varanus:/) print $2, $4}' | sort | tr '\n' ' ')
    [ "$d" = "varanus:release No " ] \
      && ok "$1: the service's repo present and disabled" || bad "$1: service repos (alias enabled): $d"
    e=$(g "zypper -n --no-refresh lr -E" | awk -F'|' '{gsub(/ /,""); if (tolower($2) ~ /varanus/) print $2}' | sort | tr '\n' ' ')
    [[ $e =~ ^(mirror-varanus-release )(varanus-local )?$ ]] \
      && ok "$1: enabled Varanus repos: $e" || bad "$1: enabled Varanus repos: $e"
    r=$(g "ls /var/cache/zypp/raw /var/cache/zypp/solv 2>/dev/null | grep '^varanus:' | sort -u | tr '\n' ' '")
    [ -z "$r" ] && ok "$1: no cache of the service's repos (never refreshed)" || bad "$1: cache of $r"
  }
  mirror_repo_checks "after install"
  out=$(g "LC_ALL=C zypper -n refresh 2>&1"); rc=$?
  [ "$rc" = 0 ] && ok "zypper -n refresh: exit 0" || bad "zypper -n refresh: exit $rc: $(tail -3 <<<"$out" | tr '\n' ' ')"
  mirror_repo_checks "after zypper refresh"
  g "test -d /var/cache/zypp/raw/mirror-varanus-release" && ok "mirror-varanus-release refreshed" \
    || bad "no cache of mirror-varanus-release after refresh"
else
  # From OBS (openspec change add-release-flow task 5.2): one enabled Varanus repo, the
  # service's varanus:release at :Release, and every package of ours is one of its files.
  rel=${REPO_URL//\{p\}/Release}
  e=$(g "zypper -n --no-refresh lr -E -u" | awk -F'|' '{gsub(/ /,""); if (tolower($2) ~ /varanus/) print $2, $NF}' | tr '\n' ' ')
  [ "$e" = "varanus:release $rel " ] && ok "one enabled Varanus repo: varanus:release at :Release" \
    || bad "enabled Varanus repos (alias URL): $e"
  out=$(g "LC_ALL=C zypper -n refresh varanus:release 2>&1"); rc=$?
  [ "$rc" = 0 ] && ok "zypper -n refresh varanus:release: exit 0" || bad "refresh varanus:release: exit $rc: $(tail -2 <<<"$out" | tr '\n' ' ')"
  ours=$(g "rpm -qa --qf '%{VENDOR}\t%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}\n'" \
    | awk -F'\t' '$1 == "obs://build.opensuse.org/home:johnny_swingdice" {print $2}' | sort)
  avail=$(g "LC_ALL=C zypper -n --no-refresh se -s -t package -r varanus:release" \
    | awk -F'|' '{gsub(/ /, ""); if ($3 == "package") print $2 "-" $4 "." $5}' | sort -u)
  notrel=$(comm -23 <(echo "$ours") <(echo "$avail") | tr '\n' ' ')
  [ -n "$ours" ] && [ -z "$notrel" ] && ok "our $(wc -l <<<"$ours") installed packages are all in varanus:release" \
    || bad "installed packages of ours not in varanus:release: ${notrel:-none installed}"
fi
brave_checks() {
# Brave (openspec add-brave, specs/web-browser): from Brave's repo, which matches what Brave's
  # own `zypper addrepo` writes (tests/brave/install-test.sh), with its key trusted.
  grep -q '^i' <<<"$(g "LC_ALL=C zypper -n --no-refresh se -s -i -r brave-browser --match-exact brave-browser")" \
    && ok "$(g "rpm -q brave-browser") installed from the brave-browser repo" \
    || bad "brave-browser not installed from the brave-browser repo: $(g "rpm -q brave-browser" 2>&1)"
  brave=$(g "grep -lx '\[brave-browser\]' /etc/zypp/repos.d/*.repo | head -1")
  brave_repo=$(g "cat '$brave'" 2>/dev/null)
  echo "  Brave's repo file ($brave):"; printf '%s\n' "$brave_repo" | sed 's/^/    /'
  missing=""
  # shellcheck disable=SC2016  # a literal $basearch, as Brave's repo file has it
  for want in 'enabled=1' 'autorefresh=1' 'gpgcheck=1' 'name=Brave Browser' \
      'baseurl=https://brave-browser-rpm-release.s3.brave.com/$basearch' \
      'gpgkey=https://brave-browser-rpm-release.s3.brave.com/brave-core.asc'; do
    grep -qxF "$want" <<<"$brave_repo" || missing="$missing [$want]"
  done
  [ -n "$brave_repo" ] && [ -z "$missing" ] && ok "Brave's repo file as Brave writes it (alias, name, autorefresh, URL, gpgcheck, gpgkey)" \
    || bad "Brave's repo file lacks:${missing:- the whole file}"
  # Before any refresh that could import it: rpm has the key that signs Brave's repo (rpm 4 names
  # gpg-pubkey by the key's last 8 hex digits, rpm 6 by the whole fingerprint), and brave-keyring
  # added its own (docs/research/brave.md).
  keys=$(g "rpm -q gpg-pubkey --qf '%{VERSION} %{SUMMARY}\n'")
  echo "  Brave keys in rpm: $(grep -ci brave <<<"$keys")"
  grep -qi '20038257 ' <<<"$keys" && ok "Brave's signing key (...2003 8257) in rpm after the first boot" \
    || bad "Brave's signing key not in rpm: $(tr '\n' ';' <<<"$keys")"
  out=$(g "LC_ALL=C zypper -n refresh -f -r brave-browser 2>&1"); rc=$?
  [ "$rc" = 0 ] && ! grep -qi 'signing key' <<<"$out" && ok "zypper -n refresh of Brave's repo: exit 0, no key prompt" \
    || bad "Brave's repo refresh (exit $rc): $(tail -3 <<<"$out" | tr '\n' ' ')"
  unneeded=$(g "LC_ALL=C zypper -n --no-refresh packages --unneeded" | grep -c '| brave-browser ')
  [ "$unneeded" = 0 ] && ok "brave-browser not listed as unneeded" || bad "zypper lists brave-browser as unneeded"
}
case $BRAVE in
  on) brave_checks ;;
  off)
    [ -n "$(g "rpm -qa 'brave*'")" ] && bad "Brave packages installed: $(g "rpm -qa 'brave*'" | tr '\n' ' ')" \
      || ok "no Brave package"
    [ -n "$(g "grep -lx '\[brave-browser\]' /etc/zypp/repos.d/*.repo")" ] && bad "a brave-browser repo is in the target" \
      || ok "no brave-browser repo"
    grep -Eqi '20038257|6a73cd96|e4b0dca0' <<<"$(g "rpm -q gpg-pubkey --qf '%{VERSION}\n'")" \
      && bad "a Brave key is in rpm" || ok "no Brave key in rpm" ;;
  unreachable)
    g "rpm -q brave-browser" >/dev/null && bad "brave-browser installed although its server was refused" \
      || ok "no brave-browser after the install"
    out=$(g "LC_ALL=C zypper -n install brave-browser 2>&1"); rc=$?
    [ "$rc" = 0 ] && ! grep -qi 'signing key' <<<"$out" \
      && ok "after the first boot, zypper -n install brave-browser: exit 0, no key prompt" \
      || bad "zypper -n install brave-browser after the first boot (exit $rc): $(tail -3 <<<"$out" | tr '\n' ' ')"
    brave_checks ;;
esac
# Heroic (openspec add-heroic, specs/installer-software); the hwcaps-only pattern check is above.
if [ "$HEROIC" = on ]; then
  grep -q '^i' <<<"$(g "LC_ALL=C zypper -n --no-refresh se -s -i --match-exact heroic-games-launcher")" \
    && ok "$(g "rpm -q heroic-games-launcher") installed" || bad "heroic-games-launcher not installed"
  g "grep -qx heroic-games-launcher /var/lib/zypp/AutoInstalled" && bad "heroic-games-launcher in AutoInstalled" \
    || ok "heroic-games-launcher not in AutoInstalled"
  unneeded=$(g "LC_ALL=C zypper -n --no-refresh packages --unneeded" | grep -c '| heroic-games-launcher ')
  [ "$unneeded" = 0 ] && ok "heroic-games-launcher not listed as unneeded" || bad "zypper lists heroic-games-launcher as unneeded"
else
  g "rpm -q heroic-games-launcher" >/dev/null && bad "heroic-games-launcher installed with Heroic unchecked" \
    || ok "heroic-games-launcher not installed"
fi
opts=$(g "findmnt -no OPTIONS /")
[[ $opts == *compress=zstd:1* ]] && ok "/ mounted with compress=zstd:1" || bad "/ options: $opts"
g "grep -E ' / ' /etc/fstab" | sed 's/^/    fstab: /'
echo "  btrfs default subvolume: $(g 'btrfs subvolume get-default /')"
g "snapper --no-dbus list-configs 2>/dev/null | grep -q root" && ok "snapper root config" || bad "no snapper root config"
echo "  bootloader: $(g "grep -h LOADER_TYPE /etc/sysconfig/bootloader")"
# The GRUB menu (openspec change add-flat-boot-menu, design.md D3): the three settings, no
# submenu, every recovery entry with single nomodeset, no normal entry with nomodeset.
for l in 'GRUB_DEFAULT=saved' 'GRUB_DISABLE_SUBMENU=y' 'GRUB_CMDLINE_LINUX_RECOVERY="single nomodeset"'; do
  [ "$(g "grep -cxF '$l' /etc/default/grub")" = 1 ] && ok "/etc/default/grub: $l" \
    || bad "/etc/default/grub: $(g "grep -hE '^GRUB_(DEFAULT|DISABLE_SUBMENU|CMDLINE_LINUX_RECOVERY)=' /etc/default/grub" | tr '\n' ' ')"
done
g "cat /boot/grub2/grub.cfg" > "$W/installed-grub.cfg" 2>&1
python3 - "$W/installed-grub.cfg" > "$W/grub-entries" <<'EOF2'
import re, sys
text = open(sys.argv[1]).read()
subs = len(re.findall(r"^\s*submenu ", text, re.M))
entries = re.findall(r"^\s*menuentry '([^']*)'.*?\n(.*?)^\s*\}", text, re.M | re.S)
kern = [(t, b) for t, b in entries if re.search(r"^\s*linux(efi)?\s+/", b, re.M)]
line = lambda b: re.search(r"^\s*linux(efi)?\s+(.*)$", b, re.M).group(2)
rec = [(t, line(b)) for t, b in kern if "recovery" in t]
norm = [(t, line(b)) for t, b in kern if "recovery" not in t]
print("submenus", subs)
print("kernels", len(norm), "recovery", len(rec))
print("rec_ok", sum(1 for t, l in rec if " single" in " " + l and "nomodeset" in l))
print("norm_nomodeset", sum(1 for t, l in norm if "nomodeset" in l))
for t, b in kern:
    print("  entry:", t, "|", line(b), file=sys.stderr)
EOF2
read -r _ subs < <(grep '^submenus' "$W/grub-entries")
read -r _ nk _ nr < <(grep '^kernels' "$W/grub-entries")
read -r _ rok < <(grep '^rec_ok' "$W/grub-entries")
read -r _ nnm < <(grep '^norm_nomodeset' "$W/grub-entries")
[ "$subs" = 0 ] && ok "grub.cfg: no submenu" || bad "grub.cfg: $subs submenus"
[ "$nk" -ge 2 ] && [ "$nk" = "$nr" ] && ok "grub.cfg: $nk kernel entries, each with a recovery entry" \
  || bad "grub.cfg: $nk kernel entries, $nr recovery entries (see $W/installed-grub.cfg)"
[ "$nr" -gt 0 ] && [ "$rok" = "$nr" ] && ok "grub.cfg: every recovery entry has single nomodeset" \
  || bad "grub.cfg: $rok of $nr recovery entries have single nomodeset"
[ "$nnm" = 0 ] && ok "grub.cfg: no normal entry has nomodeset" || bad "grub.cfg: $nnm normal entries have nomodeset"
release_check
echo "  CHECK the GRUB screenshot $W/boot1-kernel-$first-grub.png: entries read 'Varanus OS, with Linux ...'"
# varanus-repos' scriptlets refresh the service: its repos stay disabled (spec update-repos).
[ "$MIRROR" = 1 ] && mirror_repo_checks "after varanus-repos reinstalled"
# Started by preset on the installed system (roadmap: the KIWI config.sh item, closed 2026-12-21).
for u in scx.service ananicy-cpp.service; do
  [ "$(g "systemctl is-active $u")" = active ] && ok "$u active" || bad "$u: $(g "systemctl is-active $u")"
done
settings_check "boot1-kernel-$first"
ids=$(g "LC_ALL=C id $USERNAME")
echo "  $ids"
for grp in wheel gamemode lact; do
  [[ $ids == *"($grp)"* ]] && ok "$USERNAME in $grp" || bad "$USERNAME not in $grp"
done
g "rpm -q kernel-cachyos kernel-default varanus-base varanus-settings varanus-secureboot lact shadow" | sed 's/^/    /'
# What Tumbleweed gets from Recommends and patterns, and varanus-base now Requires.
for p in snapper-zypp-plugin grub2-snapper-plugin btrfsmaintenance purge-kernels-service iproute2 hostname; do
  g "rpm -q $p" >/dev/null && ok "$p installed" || bad "$p missing"
done
# Tumbleweed's repos: Agama doesn't carry its installation repos over; openSUSE-repos-* does.
grep -q ' openSUSE .* ris' <<<"$(g "zypper -n ls")" && ok "Tumbleweed repo service present ($(g "rpm -q --whatprovides openSUSE-repos"))" \
  || bad "no Tumbleweed repo service: $(g "zypper -n ls" | tail -3)"
# snapper-zypp-plugin at work: a zypper install makes a pre/post snapshot pair.
before=$(g "snapper --no-dbus list --columns number | tail -1")
g "zypper -n in --no-recommends tree" >/dev/null 2>&1
after=$(g "snapper --no-dbus list --type pre-post --columns pre-number,post-number,description | tail -1")
[[ $after == *zypp* ]] && ok "zypper install made a pre/post snapshot pair (last before: $before; now: $(xargs <<<"$after"))" \
  || bad "no zypp snapshot after zypper install: $after"

if [ -n "$LOCALE" ]; then
  echo "== locale $LOCALE"
  lang=${LOCALE%%[._]*}
  echo "  locale.conf: $(g "cat /etc/locale.conf 2>/dev/null" | tr '\n' ' ')"
  [[ $(g "grep '^LANG=' /etc/locale.conf") == *"$LOCALE"* ]] && ok "LANG=$LOCALE in /etc/locale.conf" \
    || bad "/etc/locale.conf: $(g "cat /etc/locale.conf 2>&1")"
  req=$(g "cat /var/lib/zypp/RequestedLocales 2>&1")
  echo "  /var/lib/zypp/RequestedLocales: $(tr '\n' ' ' <<<"$req")"
  grep -qE "^$lang([_.@]|\$)" <<<"$req" && ok "zypp requested locales include $lang" \
    || bad "zypp requested locales lack $lang"
  g "zypper -n --no-refresh locales" > "$W/zypper-locales.log" 2>&1
  echo "  zypper locales: $W/zypper-locales.log; lines naming $lang:"
  grep -E "^${lang}[_ ]" "$W/zypper-locales.log" | sed 's/^/    /'
  echo "  translation packages installed: $(g "rpm -qa --qf '%{NAME}\n' | grep -cE -- '-lang\$|-translations\$'")"
  # What a zypper run in the installed system would add for the requested locales.
  echo "  zypper inr --dry-run: $(g "LC_ALL=C zypper -n --no-refresh inr --dry-run 2>/dev/null | grep -E 'new packages? to install'")"
fi

echo "== time zone (picked: ${TIMEZONE:-none})"
zone=$(g "timedatectl show -p Timezone --value")
echo "  timedatectl: $zone; /etc/localtime -> $(g "readlink /etc/localtime")"
want=${TIMEZONE:-Europe/Berlin}
[ "$zone" = "$want" ] && ok "time zone is $want" || bad "time zone is '$zone', not $want"
marker=/var/lib/varanus-firstboot/timezone-default
m=$(g "cat $marker 2>/dev/null; stat -c %a $marker 2>/dev/null")
if ! grep -q '^RESULT timezone' "$W/post.log"; then
  echo "  this installer has no time zone step (no RESULT timezone): marker '${m//$'\n'/ }' not checked"
elif [ -n "$TIMEZONE" ]; then
  [ -z "$m" ] && ok "zone picked: no Varanus Setup marker" || bad "zone picked, yet $marker holds: ${m//$'\n'/ }"
else
  [ "$m" = $'Europe/Berlin\n644' ] && ok "default kept: $marker holds Europe/Berlin, mode 644" \
    || bad "default kept: $marker is '${m//$'\n'/ }'"
fi
# What Varanus Setup reads (add-timezone-offer design D2): its window shows the time zone box
# only when this isn't None, and offers the zone while default equals current.
if g "test -f /usr/share/varanus-firstboot/varanus_firstboot.py"; then
  st=$(g "python3 -I -c 'import sys; sys.path.insert(0, \"/usr/share/varanus-firstboot\"); import varanus_firstboot as v; t = v.timezone_state(); print(t, v.timezone_offered(t))'")
  echo "  Varanus Setup: timezone_state, offered: $st"
  if [ -n "$TIMEZONE" ]; then
    [ "$st" = "None False" ] && ok "zone picked: Varanus Setup shows no time zone box" || bad "zone picked: Varanus Setup reads '$st'"
  elif grep -q '^RESULT timezone' "$W/post.log"; then
    [ "$st" = "{'default': 'Europe/Berlin', 'current': 'Europe/Berlin'} True" ] \
      && ok "default kept: Varanus Setup offers the time zone" || bad "default kept: Varanus Setup reads '$st'"
  fi
fi

desktop_check "boot1-kernel-$first"
[ -n "$(wayland_session)" ] && apps_check

if [ "$SB" = 1 ]; then
  echo "== reboot: the unit has seen the enrolled cert"
  echo "  post script: $(grep -h '^RESULT default' "$W/post.log")"
  echo "  first boot's unit: $(g "journalctl -b -u varanus-secureboot-default -o cat --no-pager | grep '^default:'" | tr '\n' ' ')"
  # The splash at the reboot, then the boot checks again (boot-check.sh).
  reboot_installed boot2 && running=$(g uname -r) && [[ $running == *-cachyos ]] && ok "second boot: kernel-cachyos ($running)" \
    || bad "second boot: ${running:-no ssh}"
  settings_check boot2
  desktop_check boot2
else
  # One reboot for the splash at shutdown and a second look at the boot.
  echo "== reboot: shutdown splash, boot screens"
  reboot_installed boot2 || bad "boot2: no ssh after the reboot"
  wait_for 120 greeter_up && { sleep 15; shot boot2-sddm; magick "$W/boot2-sddm.ppm" "$W/boot2-sddm.png"; } \
    || bad "boot2: no SDDM greeter after the reboot"
  echo "  CHECK the screenshot $W/boot2-sddm.png: the Varanus login screen"
fi

if [ "$DISKS" = several ]; then
  g "systemctl poweroff" >/dev/null 2>&1
  for _ in $(seq 60); do [ -e "/proc/$(cat "$W/qemu.pid" 2>/dev/null)" ] || break; sleep 2; done
  stop_vm
  data_check "at the end"
fi

echo "fails: $fails (logs and screenshots in $W)"
exit "$fails"
}
