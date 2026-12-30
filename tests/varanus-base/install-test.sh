#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-base (with varanus-settings) in a throwaway Tumbleweed container.
# Run from the repo root after tools/local-build settings, secureboot, branding, release,
# repos, update and base:
#   docker run --rm --security-opt label=disable -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/varanus-base:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
# The image already sets solver.onlyRequires (no-recommends.conf), as Varanus does.
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
not() { ! "$@"; }
# shellcheck disable=SC2329  # called indirectly via check
installed() { rpm -q "$1" >/dev/null; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null; }

zypper -n -q ref >/dev/null
# Control: what onlyRequires gives you from wireplumber alone (dry run).
plan=$(zypper -n in -D wireplumber 2>&1)
check "control: wireplumber alone does not pull pipewire-pulseaudio" not grep -qw pipewire-pulseaudio <<<"$plan"

# The branding packages as a repo, so the solver picks them up wherever they are required.
zypper -n -q ar -t plaindir /rpms/branding varanus-branding >/dev/null &&
  zypper -n -q ref varanus-branding >/dev/null 2>&1
# The container starts with openSUSE-release: first the one-time switch to varanus-release
# (add-release-package task 2.5; Conflicts only, so it needs --force-resolution).
zypper -n -q --no-gpg-checks in -y --force-resolution /rpms/release/varanus-release-*.noarch.rpm \
  >/dev/null || { echo "FAIL: switch to varanus-release"; exit 1; }
zypper -n -q --no-gpg-checks in -y /rpms/settings/varanus-settings-*.noarch.rpm \
  /rpms/secureboot/varanus-secureboot-*.noarch.rpm /rpms/repos/varanus-repos-*.noarch.rpm \
  /rpms/update/varanus-update-*.noarch.rpm /rpms/base/varanus-base-*.noarch.rpm >/dev/null ||
  { echo "FAIL: install"; exit 1; }
echo "PASS: installed $(rpm -q varanus-base varanus-settings | tr '\n' ' ')"

# Release and repos (add-release-package D6): base requires both.
check "varanus-release installed" installed varanus-release
check "openSUSE-release not installed" not quiet rpm -q openSUSE-release
check "varanus-repos installed" installed varanus-repos
# Optimized library copies (decisions.md "Optimized library copies"): varanus-update finds
# them at run time; varanus-base no longer requires any.
check "varanus-update installed" installed varanus-update
copies=$(rpm -qa --qf '%{NAME}\n' | grep -E -- '-x86-64-v[0-9]$' | xargs)
check "no optimized copy comes with varanus-base${copies:+: $copies}" test -z "$copies"
check "zypper ls lists the varanus service" grep -q '| varanus *| ' <<<"$(zypper -n --no-refresh ls)"
plan=$(zypper -n rm -D varanus-repos 2>&1)
check "removing varanus-repos takes varanus-base with it" grep -qw varanus-base <<<"$plan"
# The rest of the test runs against Tumbleweed and the local RPMs only: the service's repos
# would ask for our key (tests/repos/install-test.sh covers them) and offer OBS's builds.
zypper -n -q mr -d varanus:release >/dev/null ||
  { echo "FAIL: disable the varanus repo"; fail=1; }

# Boot splash and menu (decisions.md "Branding packages").
for p in plymouth plymouth-dracut plymouth-branding-varanus; do check "$p installed" installed "$p"; done
check "plymouth-branding-openSUSE not installed" not installed plymouth-branding-openSUSE
check "plymouth-set-default-theme prints varanus" test "$(plymouth-set-default-theme)" = varanus
check "grub2-branding-varanus not installed without GRUB" not installed grub2-branding-varanus
zypper -n -q --no-gpg-checks in -y grub2-x86_64-efi-bls >/dev/null 2>&1 ||
  { echo "FAIL: install grub2-x86_64-efi-bls"; fail=1; }
check "grub2-branding-varanus not installed with grub2-x86_64-efi-bls" not installed grub2-branding-varanus
zypper -n -q --no-gpg-checks in -y grub2-x86_64-efi >/dev/null 2>&1 ||
  { echo "FAIL: install grub2-x86_64-efi"; fail=1; }
check "grub2-branding-varanus installed with grub2-x86_64-efi" installed grub2-branding-varanus
check "grub2-branding-openSUSE not installed" not installed grub2-branding-openSUSE
check "GRUB_THEME names the Varanus theme" \
  grep -qx 'GRUB_THEME="/boot/grub2/themes/varanus/theme.txt"' /etc/default/grub

for p in pipewire wireplumber pipewire-pulseaudio pipewire-alsa rtkit \
         gamemode gamemoded pkexec libgamemodeauto0 libgamemodeauto0-32bit libgamemode0-32bit; do
  check "$p installed" installed "$p"
done
check "gamemode group exists (gamemoded sysusers)" quiet getent group gamemode
check "scx installed" installed scx
# One transaction installs scx, varanus-settings' preset and its trigger together
# (docs/research/sched-ext.md); systemctl works offline here.
check "scx.service enabled by 80-varanus.preset" quiet systemctl is-enabled scx.service
# Firmware (docs/decisions.md "Firmware"): the desktop set, not the server NIC firmware.
for p in kernel-firmware-amdgpu kernel-firmware-i915 kernel-firmware-nvidia \
         kernel-firmware-iwlwifi kernel-firmware-bluetooth sof-firmware ucode-amd ucode-intel; do
  check "$p installed" installed "$p"
done
check "kernel-firmware-mellanox not installed" not installed kernel-firmware-mellanox
check "kernel-firmware-all not installed" not installed kernel-firmware-all
# Every kernel-firmware-* subpackage Tumbleweed has is either required or excluded on
# purpose: a new or renamed subpackage shows up here.
server="bnx2 chelsio dpaa2 liquidio mellanox nfp prestera qlogic"
new=$(zypper -n -q se -t package 'kernel-firmware-*' | awk -F'|' 'NR>2{gsub(/ /,"",$2); print $2}' |
  while read -r p; do
    f=${p#kernel-firmware-}
    [ "$p" = kernel-firmware-all ] && continue
    grep -qw "$f" <<<"$server" && continue
    rpm -q "$p" >/dev/null || echo "$p"
  done)
check "no kernel-firmware subpackage left out by accident${new:+: $new}" test -z "$new"
# GPU drivers (docs/decisions.md "GPU drivers"): this container has no kernel, so no
# Supplements can fire; everything below comes from varanus-base's Requires.
for p in libvulkan_radeon libvulkan_intel libvulkan_nouveau Mesa-vulkan-anti-lag \
         Mesa-libva intel-media-driver libinput-udev; do
  check "$p installed" installed "$p"
done
# btrfsmaintenance comes in the same transaction as varanus-settings; the settings
# trigger re-applies the preset (docs/research/btrfsmaintenance.md).
for t in btrfs-trim btrfs-defrag; do
  check "$t.timer disabled by 80-varanus.preset" not quiet systemctl is-enabled "$t.timer"
done
for t in btrfs-balance btrfs-scrub; do
  check "$t.timer enabled" quiet systemctl is-enabled "$t.timer"
done
check "xdg-open installed (Wine and Lutris open links with it)" quiet command -v xdg-open
# Conditional Requires "(X if Y)" (docs/research/recommends-drift.md): X arrives with Y.
check "man-pages-posix installed (with man-pages)" installed man-pages-posix
for p in qt6-translations qtkeychain-qt6-lang; do
  check "$p not installed without its Qt library" not installed "$p"
done
zypper -n -q in -y libQt6Core6 libqt6keychain1 >/dev/null || { echo "FAIL: install Qt libraries"; fail=1; }
# Translations without locale() provides (docs/research/lang-onlyrequires.md).
for p in qt6-translations qtkeychain-qt6-lang; do
  check "$p installed with its Qt library" installed "$p"
done
# GLib's app index (decisions.md "GLib app index"): with a GLib app installed,
# desktop-file-utils comes too and its file trigger lists the app in mimeinfo.cache, where
# GLib (gio open, GTK apps) looks up which app opens a file type or link.
zypper -n -q in -y mousepad >/dev/null || { echo "FAIL: install mousepad"; fail=1; }
check "desktop-file-utils installed with GLib" installed desktop-file-utils
check "mimeinfo.cache lists mousepad for text/plain" \
  grep -Eq '^text/plain=(.*;)?org\.xfce\.mousepad\.desktop;' /usr/share/applications/mimeinfo.cache
# Fonts and grayscale text (decisions.md "Fonts", docs/research/fonts.md).
fonts="jp kr sc tc arabic hebrew armenian georgian devanagari bengali gurmukhi gujarati oriya
  tamil telugu kannada malayalam sinhala thai lao khmer myanmar ethiopic symbols symbols2"
# The fonts are "(X if fontconfig)", and varanus-base brings fontconfig itself: pipewire ->
# pipewire-spa-plugins -> libavfilter -> libass -> libfontconfig1 -> fontconfig (design.md D1).
check "fontconfig comes with varanus-base" installed fontconfig
for f in $fonts; do check "google-noto-sans-$f-fonts installed" installed "google-noto-sans-$f-fonts"; done
# A desktop also has Noto Sans and fonts-config (through xorg-x11-fonts-core in the
# Varanus KDE solve); install them as it would.
zypper -n -q in -y google-noto-sans-fonts fonts-config >/dev/null ||
  { echo "FAIL: install Noto Sans and fonts-config"; fail=1; }
# Every script in the spec: Latin, Greek and Cyrillic come from Noto Sans itself.
for l in en el ru zh-cn zh-tw ja ko ar he hy ka hi bn pa gu or ta te kn ml si th lo km my am; do
  check "fc-list :lang=$l has a font" test -n "$(fc-list ":lang=$l" family)"
done
# The first value of an element in fc-match -v is the one apps use.
first() { fc-match -v "$2" 2>&1 | sed -nE "s/^\s*$1: ([^ (]+).*/\1/p" | head -n1 | tr -d '"'; }
check "no Fontconfig errors" test -z "$(fc-match sans-serif 2>&1 >/dev/null)"
check "sans-serif is Noto Sans" test "$(fc-match -f '%{family[0]}' sans-serif)" = "Noto Sans"
check "sans-serif rgba none (5)" test "$(first rgba sans-serif)" = 5
check "sans-serif hinting slight (1)" test "$(first hintstyle sans-serif)" = 1
check "lang=ja is Noto Sans CJK JP" test "$(fc-match -f '%{family[0]}' 'sans-serif:lang=ja')" = "Noto Sans CJK JP"
check "lang=zh-cn is Noto Sans CJK SC" test "$(fc-match -f '%{family[0]}' 'sans-serif:lang=zh-cn')" = "Noto Sans CJK SC"
check "rpm -V clean" rpm -V varanus-base
check "rpm -V varanus-settings clean" rpm -V varanus-settings
# A removed font stays removed (spec "A removed font stays removed").
plan=$(zypper -n rm -D google-noto-sans-thai-fonts 2>&1)
removed=$(sed -n '/going to be REMOVED/,/^$/p' <<<"$plan" | tail -n +2 | xargs -n1 | sort | xargs)
check "removing the Thai font removes only it and varanus-base ($removed)" \
  test "$removed" = "google-noto-sans-thai-fonts varanus-base"
zypper -n -q rm google-noto-sans-thai-fonts >/dev/null || { echo "FAIL: remove Thai font"; fail=1; }
check "Thai font removed" not installed google-noto-sans-thai-fonts
for f in $fonts; do
  [ "$f" = thai ] || check "google-noto-sans-$f-fonts still installed" installed "google-noto-sans-$f-fonts"
done
# Dry run: what zypper dup would install, without updating the whole container.
dup=$(zypper -n dup -D 2>&1)
check "zypper dup (dry run) doesn't bring the Thai font back" not grep -q google-noto-sans-thai-fonts <<<"$dup"
exit $fail
