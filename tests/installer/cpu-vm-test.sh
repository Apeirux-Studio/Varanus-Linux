#!/bin/bash
# SPDX-License-Identifier: MIT
# The installer ISO on a CPU below x86-64-v3 (QEMU -cpu IvyBridge: x86-64-v2, no AVX2):
# varanus-installer-cpu-check.service must keep the kiosk (gdm) and agama-autoinstall from
# starting and leave the console message on tty1. No Secure Boot, no disk writes.
#   Stock Agama ISO (default): an OEMDRV pre script lets ssh in, then the RPM from
#   build-out/installer is installed, the unit started and gdm restarted, as at boot.
#   ISO=build-out/vm/varanus-iso/varanus-installer*.iso: our ISO, where the unit runs at boot;
#   agama-autoinstall is skipped there, so the OEMDRV pre script (and ssh) never runs, and the
#   result is read from a screenshot of tty1 alone.
# Usage: [CPU=IvyBridge] [ISO=...] tests/installer/cpu-vm-test.sh
# Logs and screenshots: build-out/vm/agama-cpu/. Results: docs/research/installer.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
{
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0
ISO=${ISO:-build-out/vm/agama/agama.iso}
CPU=${CPU:-IvyBridge}
PORT=${PORT:-2225}
W=build-out/vm/agama-cpu
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
[ -f "$ISO" ] || { echo "missing $ISO"; exit 1; }
case "$(basename "$(realpath "$ISO")")" in varanus-installer*) PACKAGED=1 ;; *) PACKAGED=0 ;; esac
if [ "$PACKAGED" = 0 ]; then
  INST_RPM=$(find build-out/installer -maxdepth 1 -name 'varanus-installer-*.noarch.rpm' 2>/dev/null | sort | tail -1)
  [ -n "$INST_RPM" ] || { echo "missing varanus-installer RPM: tools/local-build installer"; exit 1; }
fi

rm -rf "$W" && mkdir -p "$W/oemdrv"
ssh-keygen -q -t ed25519 -N '' -f "$W/key"
cp "$OVMF/ovmf-x86_64-4m-vars.bin" "$W/vars.bin"
python3 - "$W/key.pub" > "$W/oemdrv/autoinst.json" <<'EOF'
import json, sys
key = open(sys.argv[1]).read().strip()
pre = ("#!/bin/bash\ninstall -d -m700 /root/.ssh\n"
       f"echo '{key}' > /root/.ssh/authorized_keys\nchmod 600 /root/.ssh/authorized_keys\n"
       "systemctl start sshd.service\n")
print(json.dumps({"scripts": {"pre": [{"name": "test-ssh", "content": pre}]}}))
EOF
xorriso -as mkisofs -quiet -V OEMDRV -J -R -o "$W/oemdrv.iso" "$W/oemdrv" 2>/dev/null

echo "== boot $(basename "$(realpath "$ISO")") on -cpu $CPU"
qemu-system-x86_64 -machine q35,accel=kvm -cpu "$CPU" -smp 2 -m 4G \
  -drive if=pflash,format=raw,readonly=on,file="$OVMF/ovmf-x86_64-4m-code.bin" \
  -drive if=pflash,format=raw,file="$W/vars.bin" \
  -drive file="$W/oemdrv.iso",if=virtio,format=raw,readonly=on \
  -drive file="$ISO",media=cdrom,readonly=on \
  -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
  -display none -vga std -serial file:"$W/serial.log" \
  -monitor unix:"$W/mon.sock",server,nowait -daemonize -pidfile "$W/qemu.pid" || exit 1
trap stop_vm EXIT

if [ "$PACKAGED" = 1 ]; then
  # No ssh on our ISO here (see the header): give it time to boot, then read the screen.
  sleep 150
  shot tty1
  g true 2>/dev/null && bad "ssh came up: agama-autoinstall ran the OEMDRV pre script"
  # No ssh proves nothing by itself (a hung boot has none either): read the screenshot.
  echo "  CHECK the screenshot $W/tty1.ppm: the 'can't run Varanus Linux' message above a"
  echo "  login prompt; a splash screen means the boot hangs (plymouth-quit-wait)"
else
  wait_ssh 2>/dev/null || wait_ssh || { bad "no ssh (OEMDRV pre script)"; exit 1; }
  echo "  loader: $(g "GLIBC_TUNABLES= /lib64/ld-linux-x86-64.so.2 --help | grep x86-64-v" | tr -s ' \n' ' ')"
  g "systemctl stop agama-autoinstall.service" >/dev/null 2>&1
  gput "$INST_RPM" || exit 1
  g "rpm -i /root/$(basename "$INST_RPM")" > "$W/rpm.log" 2>&1 && ok "rpm -i $(basename "$INST_RPM")" \
    || { bad "rpm -i: $(tail -3 "$W/rpm.log")"; exit 1; }
  g "systemctl daemon-reload && systemctl start varanus-installer-cpu-check.service" \
    && ok "CPU check unit ran" || bad "CPU check unit failed"
  g "test -e /run/varanus-installer/cpu-unsupported" && ok "flag set on $CPU" || bad "no flag on $CPU"
  g "cat /run/issue.d/99-varanus-cpu.issue" > "$W/issue.txt" 2>&1
  grep -q "can't run Varanus Linux" "$W/issue.txt" && ok "console message in /run/issue.d" || bad "no console message"
  # As at boot: gdm (the kiosk) is skipped. Its ExecStopPost switches to tty1.
  g "systemctl restart display-manager.service" > "$W/gdm.log" 2>&1
  sleep 5
  cond=$(g "systemctl show -p ConditionResult --value gdm.service")
  [ "$cond" = no ] && ok "gdm skipped (ConditionResult=no)" || bad "gdm condition: $cond"
  g "pgrep -x gnome-kiosk || pgrep -f firefox" >/dev/null && bad "kiosk still running" || ok "no kiosk running"
  [ "$(g "systemctl show -p ConditionResult --value agama-autoinstall.service; systemctl start agama-autoinstall.service; systemctl show -p ConditionResult --value agama-autoinstall.service" | tail -1)" = no ] \
    && ok "agama-autoinstall skipped" || bad "agama-autoinstall not skipped"
  g "systemctl restart getty@tty1.service; chvt 1" >/dev/null 2>&1
  sleep 3; shot tty1
  echo "  screenshot: $W/tty1.ppm"
fi
echo "fails: $fails"
exit "$fails"
}
