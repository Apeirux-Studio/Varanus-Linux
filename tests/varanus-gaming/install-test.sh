#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-gaming and the ananicy-cpp and lactd presets in a throwaway
# Tumbleweed container, in each install order rpm can produce. The stock image has
# Non-OSS enabled (steam, wine-mono). Run from the repo root after tools/local-build
# for settings, secureboot, branding, release, repos, base, gaming, bottles, ananicy-cpp,
# ananicy-rules-cachyos, game-devices-udev, cpu-check and needs-x86-64-v3-cpu:
#   for o in together ananicy-first settings-first; do
#     docker run --rm --security-opt label=disable -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/varanus-gaming:/t:ro" \
#       opensuse/tumbleweed bash /t/install-test.sh "$o"; done
# with-kernel: as together, plus kernel-cachyos, which brings no controller KMP; then the
# by-hand install the description gives (decisions.md "KMP install", changed 2026-12-25).
# Also mount the OBS RPMs of one kernel version (tools/tw osc getbinaries) as /kernel, /kmp:
#   docker run --rm --security-opt label=disable -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/varanus-gaming:/t:ro" \
#     -v "$PWD/build-out/obs-kernel-7.3.10:/kernel:ro" -v "$PWD/build-out/obs-kmp-7.3.10:/kmp:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh with-kernel
set -uo pipefail
order=${1:?usage: install-test.sh together|ananicy-first|settings-first|with-kernel}
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: [$order] $d"; else echo "FAIL: [$order] $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null 2>&1; }
inst() { zypper -n -q --no-gpg-checks in "$@" >/dev/null || { echo "FAIL: [$order] install $*"; exit 1; }; }

# [0-9]* skips the -debuginfo/-debugsource RPMs a --debug build leaves next to it.
# Built in :Gaming. The *-first orders install these before our settings package.
ananicy=(/rpms/ananicy-cpp/ananicy-cpp-[0-9]*.x86_64.rpm
         /rpms/ananicy-rules-cachyos/ananicy-rules-cachyos-[0-9]*.noarch.rpm
         /rpms/bottles/Bottles-[0-9]*.noarch.rpm
         /rpms/game-devices-udev/game-devices-udev-[0-9]*.noarch.rpm
         # ananicy-cpp Requires(pre) varanus-cpu-check; varanus-gaming requires the marker.
         # A local build makes the marker x86_64, OBS x86_64_v3 (decisions.md "CPU check").
         /rpms/cpu-check/varanus-cpu-check-[0-9]*.noarch.rpm
         /rpms/needs-x86-64-v3-cpu/varanus-needs-x86-64-v3-cpu-[0-9]*.x86_64.rpm)
ours=(/rpms/settings/varanus-settings-[0-9]*.noarch.rpm
      /rpms/secureboot/varanus-secureboot-[0-9]*.noarch.rpm
      /rpms/repos/varanus-repos-[0-9]*.noarch.rpm
      /rpms/base/varanus-base-[0-9]*.noarch.rpm)
gaming=(/rpms/gaming/varanus-gaming-[0-9]*.noarch.rpm)

if [ "$order" = with-kernel ]; then
  if ! { zypper -n -q ar -f -t plaindir dir:/kernel kernel && zypper -n -q ar -f -t plaindir dir:/kmp kmp; }; then
    echo "FAIL: [$order] add /kernel and /kmp repos"; exit 1
  fi
fi
zypper -n -q ref >/dev/null
# varanus-base requires plymouth-branding-varanus: the branding packages as a repo. The
# container starts with openSUSE-release: first the one-time switch to varanus-release
# (Conflicts only, so it needs --force-resolution; as tests/varanus-base/install-test.sh).
zypper -n -q ar -t plaindir /rpms/branding varanus-branding >/dev/null &&
  zypper -n -q ref varanus-branding >/dev/null 2>&1
zypper -n -q --no-gpg-checks in -y --force-resolution /rpms/release/varanus-release-[0-9]*.noarch.rpm \
  >/dev/null || { echo "FAIL: [$order] switch to varanus-release"; exit 1; }
case "$order" in
  together)       inst "${ours[@]}" "${gaming[@]}" "${ananicy[@]}" ;;  # what the installer does
  with-kernel)    inst "${ours[@]}" "${gaming[@]}" "${ananicy[@]}" kernel-cachyos ;;
  # lact comes from Tumbleweed; installing it first is the order the trigger exists for.
  ananicy-first)  inst "${ananicy[@]}" lact; inst "${ours[@]}" "${gaming[@]}" ;;
  settings-first) inst "${ours[@]}"; inst "${gaming[@]}" "${ananicy[@]}" ;;
  *)              echo "unknown order $order" >&2; exit 2 ;;
esac
echo "PASS: [$order] installed $(rpm -q varanus-gaming ananicy-cpp | tr '\n' ' ')"

check "preset: enable ananicy-cpp.service" \
  grep -qx 'enable ananicy-cpp.service' /usr/lib/systemd/system-preset/80-varanus.preset
check "ananicy-cpp.service enabled" quiet systemctl is-enabled ananicy-cpp.service
check "scx.service still enabled" quiet systemctl is-enabled scx.service
check "preset: enable lactd.service" \
  grep -qx 'enable lactd.service' /usr/lib/systemd/system-preset/80-varanus.preset
check "lactd.service enabled" quiet systemctl is-enabled lactd.service
for p in Bottles steam wine-staging wine-staging-32bit wine-gecko wine-mono lutris ProtonPlus \
         gamescope mangohud-32bit lact Mesa-libGL1-32bit libpulse0-32bit \
         steam-devices game-devices-udev \
         libvulkan_radeon-32bit libvulkan_intel-32bit libvulkan_nouveau-32bit \
         Mesa-vulkan-anti-lag-32bit ca-certificates-steamtricks vkSumi; do
  check "installed: $p" quiet rpm -q "$p"
done
check "installed: an AppIndicator typelib (Lutris tray)" \
  quiet bash -c 'rpm -q typelib-1_0-AppIndicator3-0_1 || rpm -q typelib-1_0-AyatanaAppIndicator3-0_1'
check "/etc/ssl/certs/ca-certificates.crt exists (ca-certificates-steamtricks)" \
  test -s /etc/ssl/certs/ca-certificates.crt
# No controller KMP comes with varanus-gaming, with or without kernel-cachyos; users
# install them by hand (decisions.md "KMP install", changed 2026-12-25).
[ "$order" = with-kernel ] && check "installed: kernel-cachyos" quiet rpm -q kernel-cachyos
for p in xpadneo-kmp-cachyos xone-kmp-cachyos xpadneo xone; do
  check "not installed: $p" quiet bash -c "! rpm -q $p"
done
[ "$order" = with-kernel ] || check "not installed: kernel-cachyos" quiet bash -c '! rpm -q kernel-cachyos'
if [ "$order" = with-kernel ]; then
  # The command varanus-gaming's description gives; each KMP pulls its userspace.
  check "by hand: zypper install xpadneo-kmp-cachyos xone-kmp-cachyos" \
    quiet zypper -n --no-gpg-checks in xpadneo-kmp-cachyos xone-kmp-cachyos
  for p in xpadneo-kmp-cachyos xone-kmp-cachyos xpadneo xone; do
    check "installed after by hand: $p" quiet rpm -q "$p"
  done
  check "description gives the command" \
    quiet bash -c 'rpm -q --qf "%{DESCRIPTION}" varanus-gaming | grep -q "zypper install xpadneo-kmp-cachyos xone-kmp-cachyos"'
fi
check "no kernel-default or -kmp-default" \
  quiet bash -c '! rpm -qa --qf "%{NAME}\n" | grep -qE "^kernel-default$|-kmp-default$"'
check "no unsatisfied dependencies (rpm -Va)" quiet bash -c '! rpm -Va --nofiles --nodigest --nosignature 2>&1 | grep -q "Unsatisfied"'
exit $fail
