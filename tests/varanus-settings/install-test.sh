#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test the built varanus-settings RPM in a throwaway Tumbleweed container.
# Run from the repo root after tools/local-build settings:
#   docker run --rm --security-opt label=disable -v "$PWD/build-out/settings:/rpms:ro" -v "$PWD/tests/varanus-settings:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
# Kernel-level effects (sysctl values, ntsync, schedulers) need a booted system: verify.sh.
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# Captures output first: grep -q on a pipe would SIGPIPE zypper and trip pipefail.
# shellcheck disable=SC2329  # called indirectly via check
pulls_strace() { local out; out=$(zypper -n in -D htop 2>&1); grep -qw strace <<<"$out"; }
# shellcheck disable=SC2329  # called indirectly via check
not() { ! "$@"; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null; }

zypper -n -q ref >/dev/null
# The container image ships its own onlyRequires drop-in; remove it so ours is tested.
rm -f /usr/etc/zypp/zypp.conf.d/no-recommends.conf
# htop recommends strace (docs/research/pattern-reinstall.md).
check "control: without a drop-in, zypper pulls htop's Recommends (strace)" pulls_strace

zypper -n -q --no-gpg-checks in -y /rpms/varanus-settings-*.noarch.rpm >/dev/null \
  || { echo "FAIL: install"; exit 1; }
echo "PASS: installed $(rpm -q varanus-settings)"

check "50-varanus.conf: zypper no longer pulls Recommends" not pulls_strace

sysctl_cfg=$(systemd-analyze cat-config sysctl.d 2>/dev/null)
check "sysctl.d: vm.max_map_count = 1048576" grep -qx 'vm.max_map_count = 1048576' <<<"$sysctl_cfg"
check "sysctl.d: kernel.split_lock_mitigate = 0" grep -qx -- '-kernel.split_lock_mitigate = 0' <<<"$sysctl_cfg"
check "udev rules verify" quiet udevadm verify --resolve-names=never /usr/lib/udev/rules.d/59-varanus-io-scheduler.rules \
  /usr/lib/udev/rules.d/61-varanus-writeback.rules
check "sysctl.d: vm.dirty_ratio = 10" grep -qx 'vm.dirty_ratio = 10' <<<"$sysctl_cfg"
check "sysctl.d: vm.dirty_background_ratio = 3" grep -qx 'vm.dirty_background_ratio = 3' <<<"$sysctl_cfg"
check "modules-load.d: ntsync" grep -qx ntsync /usr/lib/modules-load.d/60-varanus-ntsync.conf
check "sysctl.d: vm.swappiness = 100" grep -qx 'vm.swappiness = 100' <<<"$sysctl_cfg"
check "sysctl.d: vm.page-cluster = 0" grep -qx 'vm.page-cluster = 0' <<<"$sysctl_cfg"
check "zram-generator pulled in as a Requires" quiet rpm -q zram-generator
# The generator exits early inside a container unless ZRAM_GENERATOR_ROOT is set
# (docs/research/zram.md); pointing it at / makes it read the real config.
zram_out=$(mktemp -d)
ZRAM_GENERATOR_ROOT=/ /usr/lib/systemd/system-generators/zram-generator "$zram_out" >/dev/null 2>&1
check "zram-generator: 60-varanus-zram.conf yields dev-zram0.swap" test -f "$zram_out/dev-zram0.swap"
check "zram-generator: swap priority 100" grep -qx 'Priority=100' "$zram_out/dev-zram0.swap"
check "preset: enable scx.service" grep -qx 'enable scx.service' /usr/lib/systemd/system-preset/80-varanus.preset
# scx installed after us: its own %post applies our preset (docs/research/sched-ext.md).
zypper -n -q in scx >/dev/null
check "scx installed afterwards: scx.service enabled" quiet systemctl is-enabled scx.service
# btrfsmaintenance installed after us: its %post presets its units with our file on disk
# (docs/research/btrfsmaintenance.md).
zypper -n -q in btrfsmaintenance >/dev/null
for t in btrfs-trim btrfs-defrag; do
  check "btrfsmaintenance installed afterwards: $t.timer disabled" not quiet systemctl is-enabled "$t.timer"
done
for t in btrfs-balance btrfs-scrub; do
  check "btrfsmaintenance installed afterwards: $t.timer enabled" quiet systemctl is-enabled "$t.timer"
done
# GeoClue: sources off by default, and a user's later drop-in survives a reinstall of ours
# (docs/research/geoclue.md; location lookups themselves are tested in tests/geoclue/test.sh).
zypper -n -q in geoclue2 dbus-1-daemon >/dev/null
mkdir -p /run/dbus
dbus-daemon --system --fork
# The sources geoclue reports as enabled with the configuration on disk now, on one line.
geoclue_sources() {
  local log pid
  log=$(mktemp)
  G_MESSAGES_DEBUG=all setpriv --reuid=srvGeoClue --regid=srvGeoClue --clear-groups \
    /usr/libexec/geoclue >"$log" 2>&1 &
  pid=$!
  sleep 2
  kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
  sed -n 's/.*Geoclue-DEBUG: [0-9:.]*: \(.*\) source: enabled/\1/p' "$log" | xargs
}
user_conf=/etc/geoclue/conf.d/90-location.conf
check "geoclue: Varanus drop-in in place" test -f /etc/geoclue/conf.d/20-varanus-location.conf
check "geoclue: only the static source is on" test "$(geoclue_sources)" = "Static"
printf '[wifi]\nenable=true\n[ip]\nenable=true\n' >"$user_conf"
user_sum=$(sha256sum "$user_conf")
check "geoclue: user 90-location.conf turns Wi-Fi and IP on" test "$(geoclue_sources)" = "WiFi Static IP"
check "varanus-settings reinstalls" quiet rpm -Uvh --replacepkgs /rpms/varanus-settings-*.noarch.rpm
check "geoclue: user drop-in unchanged after the reinstall" test "$(sha256sum "$user_conf")" = "$user_sum"
check "geoclue: Wi-Fi and IP still on after the reinstall" test "$(geoclue_sources)" = "WiFi Static IP"
check "rpm -V clean" rpm -V varanus-settings
exit $fail
