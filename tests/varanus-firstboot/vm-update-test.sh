#!/bin/bash
# SPDX-License-Identifier: MIT
# add-first-boot-helper task 4.3: `zypper up`, then `zypper dup`, on the installed system after
# the codecs offer (vm-test.sh, 4.1) and the NVIDIA offer (vm-nvidia-test.sh, 4.2), in the VM
# they left running. Tumbleweed and Packman are the live repos, the Varanus repos the frozen
# build-out/vm/varanus-mirror/. Checks: both finish, no installed package changes vendor
# (Packman's switched codec packages stay Packman's, NVIDIA's stay NVIDIA's), no key question,
# libavcodec62 and the GStreamer codec plugins are still Packman's.
# Needs network. Takes about 10 to 30 min (depends on how far Tumbleweed moved on).
# Run from the repo root: tests/varanus-firstboot/vm-update-test.sh > build-out/vm/firstboot-update.out 2>&1
#   KEEP=0: power the VM off at the end (default: left running).
#   BOOT=1: no VM running: boot the kept disk in $W first (Secure Boot on unless SECUREBOOT=0), for a rerun
#   after a later Tumbleweed snapshot, so the update has something to update.
#   W=build-out/vm/agama-run CODECS=0 [SECUREBOOT=0]: on a disk agama-vm-test.sh kept
#   (add-release-package task 6.2): no codecs offer ran there, so the Packman package checks
#   are skipped; the release checks (os-release unchanged, Varanus the only product) still run.
# Logs: build-out/vm/firstboot/update-*. Results: docs/research/firstboot.md.
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
{
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

W=${W:-build-out/vm/firstboot}
PORT=${PORT:-2224}
CODECS=${CODECS:-1}
MIRROR_PORT=${MIRROR_PORT:-8089}
KEEP=${KEEP:-1}
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
SB=${SECUREBOOT:-1}
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
# shellcheck disable=SC1091
. tests/varanus-firstboot/vm-lib.sh
p=$(cat "$W/qemu.pid" 2>/dev/null)
if ! { [ -n "$p" ] && [ -e "/proc/$p" ]; }; then
  [ "${BOOT:-0}" = 1 ] && [ -f "$W/disk.qcow2" ] \
    || { echo "no VM running in $W (run vm-test.sh with KEEP=1, then vm-nvidia-test.sh; or BOOT=1)"; exit 1; }
  code=build-out/vm/ovmf/ovmf-x86_64-ms-4m-code.bin; [ "$SB" = 1 ] || code=build-out/vm/ovmf/ovmf-x86_64-4m-code.bin
  fb_start "$code" || { echo "the kept disk didn't boot"; exit 1; }
  echo "== booted the kept disk in $W"
fi
fb_mirror
# shellcheck disable=SC2329  # run by the EXIT trap
cleanup() {
  [ "$KEEP" = 1 ] || { g "systemctl poweroff" >/dev/null 2>&1; sleep 10; stop_vm; }
  [ -n "$srv" ] && kill "$srv" 2>/dev/null
}
trap cleanup EXIT
g true || { echo "no ssh into the VM on port $PORT"; exit 1; }

vendors() { g "rpm -qa --qf '%{NAME} %{VENDOR} %{VERSION}-%{RELEASE}\n' | sort"; }
# compare <before> <after>: "vendor <name>: <old> -> <new>" for installed packages that changed
# vendor, then counts of updated, new and removed packages.
compare() {
  python3 -I - "$1" "$2" <<'EOF'
import sys
def load(p):
    d = {}
    for ln in open(p):
        parts = ln.split()
        if len(parts) >= 3:
            d.setdefault(parts[0], (" ".join(parts[1:-1]), parts[-1]))
    return d
b, a = load(sys.argv[1]), load(sys.argv[2])
for n in sorted(b):
    if n in a and a[n][0] != b[n][0]:
        print(f"vendor {n}: {b[n][0]} -> {a[n][0]}")
upd = sum(1 for n in b if n in a and a[n][1] != b[n][1])
print(f"counts updated={upd} new={len(set(a) - set(b))} removed={len(set(b) - set(a))}")
EOF
}
# step <name> <zypper arguments>: run it, compare vendors before and after.
step() {
  local n=$1 rc; shift
  vendors > "$W/update-$n-before.txt"
  g "zypper -n $*" > "$W/update-$n.log" 2>&1; rc=$?
  echo "    zypper -n $* exit $rc; $(grep -E '^[0-9]+ packages? to (upgrade|install|remove)|^Nothing to do' "$W/update-$n.log" | tr '\n' ';')"
  case $rc in 0|102|103) ok "$n: zypper finished (exit $rc)" ;; *) bad "$n: zypper exit $rc: $(tail -3 "$W/update-$n.log" | tr '\n' ';')" ;; esac
  grep -qiE 'reject the key|trust the key|\[r/t/a|Signature verification failed' "$W/update-$n.log" \
    && bad "$n: a key question or signature failure in the log" || ok "$n: no key question"
  vendors > "$W/update-$n-after.txt"
  compare "$W/update-$n-before.txt" "$W/update-$n-after.txt" > "$W/update-$n-diff.txt"
  echo "    $(grep '^counts' "$W/update-$n-diff.txt")"
  local out; out=$(grep '^vendor' "$W/update-$n-diff.txt")
  [ -z "$out" ] && ok "$n: no installed package changed vendor" || bad "$n: vendor changes: $(tr '\n' ';' <<<"$out")"
}

echo "== attached to $W: $(g uname -r); $(g "rpm -q varanus-firstboot varanus-nvidia" | tr '\n' ' ')"
g "zypper -n --no-refresh lr -P" > "$W/update-repos.txt" 2>&1
sed 's/^/    /' "$W/update-repos.txt"
echo "    dupAllowVendorChange: $(g "grep -rhs '^ *solver.dupAllowVendorChange' /usr/etc/zypp/zypp.conf /usr/etc/zypp/zypp.conf.d/ /etc/zypp/zypp.conf /etc/zypp/zypp.conf.d/" | tr '\n' ';')"
pm_start=$(vendors | grep -ci packman); nv_start=$(vendors | grep -ci nvidia)
echo "    packages: $(vendors | wc -l), Packman's $pm_start, NVIDIA's $nv_start"
# The release package (add-release-package task 6.2): os-release and the product before the updates.
osr_start=$(g "cat /usr/lib/os-release")
products() { g "zypper -n --no-refresh --xmlout products -i" | python3 -I -c '
import sys, xml.etree.ElementTree as ET
for p in ET.fromstring(sys.stdin.read()).iter("product"):
    print(p.get("name"), "base" if p.get("isbase") in ("true", "1") else "addon")'; }
echo "    $(g "rpm -q varanus-release"); products: $(products | tr '\n' ' ')"
g "zypper -n ref" > "$W/update-ref.log" 2>&1 && ok "zypper ref" || bad "zypper ref: $(tail -3 "$W/update-ref.log" | tr '\n' ';')"

echo "== zypper up"
step up up
echo "== zypper dup"
step dup dup

echo "== afterwards"
[ "$(vendors | grep -ci packman)" -ge "$pm_start" ] && ok "Packman's packages: $(vendors | grep -ci packman) (were $pm_start)" \
  || bad "fewer Packman packages: $(vendors | grep -ci packman) (were $pm_start)"
[ "$(vendors | grep -ci nvidia)" -ge "$nv_start" ] && ok "NVIDIA's packages: $(vendors | grep -ci nvidia) (were $nv_start)" \
  || bad "fewer NVIDIA packages: $(vendors | grep -ci nvidia) (were $nv_start)"
if [ "$CODECS" = 1 ]; then
  for p in libavcodec62 gstreamer-plugins-bad-codecs gstreamer-plugins-ugly-codecs vlc; do
    out=$(g "rpm -q --qf '%{NAME}-%{VERSION}-%{RELEASE} %{VENDOR}' $p" 2>&1)
    [[ $out == *[Pp]ackman* ]] && ok "$out" || bad "$p: $out"
  done
fi
[ "$(g "cat /usr/lib/os-release")" = "$osr_start" ] && ok "os-release unchanged: $(g ". /usr/lib/os-release; echo \$PRETTY_NAME")" \
  || bad "os-release changed: $(g "grep -E '^(NAME|ID|VERSION_ID)=' /usr/lib/os-release" | tr '\n' ' ')"
g "rpm -q varanus-release" >/dev/null && ! g "rpm -q openSUSE-release" >/dev/null 2>&1 \
  && ok "$(g "rpm -q varanus-release") kept, no openSUSE-release" || bad "release packages: $(g "rpm -q varanus-release openSUSE-release" | tr '\n' ' ')"
[ "$(products)" = "Varanus base" ] && ok "zypper products -i: Varanus is still the only (base) product" \
  || bad "products after the updates: $(products | tr '\n' ';')"
g "zypper -n --no-refresh ve" > "$W/update-verify.log" 2>&1 && ok "zypper verify: dependencies satisfied" \
  || bad "zypper verify: $(tail -3 "$W/update-verify.log" | tr '\n' ';')"

echo "fails: $fails (logs in $W/update-*)"
[ "$KEEP" = 1 ] && echo "VM left running: W=$W PORT=$PORT"
exit "$fails"
}
