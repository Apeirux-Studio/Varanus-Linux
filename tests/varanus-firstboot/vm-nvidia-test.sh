#!/bin/bash
# SPDX-License-Identifier: MIT
# add-first-boot-helper task 4.2: the NVIDIA offer on an installed system, in the VM that
#   KEEP=1 tests/varanus-firstboot/vm-test.sh > build-out/vm/firstboot.out 2>&1
# left running (task 4.1 checked there that the window doesn't mention NVIDIA: QEMU has no
# NVIDIA GPU). QEMU can't give a device NVIDIA's PCI IDs, so a sample sysfs tree is bound over
# /sys/bus/pci/devices: links to the real devices plus one Turing display controller
# (0x030000, 0x10de:0x1e04, as in state-test.py). The window and the root helper it starts
# with pkexec both read it, so the whole offer runs as a user meets it: window at login,
# NVIDIA's license from NVIDIA's repo, "I accept", password, NVIDIA's repo with the pinned
# key, varanus-nvidia and the cachyos KMP, the closing message. Runs (varanus-nvidia removed
# after the first; the KMP and NVIDIA's packages stay):
#   1. Secure Boot on, OBS certificate enrolled (by the installer): install, restart only.
#   2. Secure Boot on, a throwaway self-signed certificate in /etc/uefi/certs (as a third-party
#      module's would be), flagged by varanus-secureboot check: the install waits (design D8),
#      the box names sudo varanus-secureboot and has no install button, and the root helper
#      run directly refuses (exit 9) with nothing installed.
#   2q. The same certificate queued by sudo varanus-secureboot (one-time password on stdin),
#      which clears the flag and lists it in /run/varanus-secureboot/enroll-queued (0.3.1): the
#      window, as a user, reads that list (MokNew is mode 0600 while it waits, and a user's
#      mokutil doesn't see the request: task 3.7), asks for a restart and the confirmation, and
#      the root helper refuses; then mokutil --revoke-import and varanus-secureboot check.
#   3. Secure Boot off (the same disk and vars on OVMF without Secure Boot), the throwaway
#      certificate still there: no flag, install, restart only.
# Then the throwaway certificate goes, the VM boots with Secure Boot on again and is left
# running for vm-update-test.sh (4.3), with NVIDIA's packages installed and no fake GPU.
# Also recorded: the nouveau blacklist NVIDIA's packages set and each kernel's modules.
# The driver loading needs hardware (task 5.3).
# Needs network (download.nvidia.com). Takes about 20 min.
# Run from the repo root: tests/varanus-firstboot/vm-nvidia-test.sh > build-out/vm/firstboot-nvidia.out 2>&1
# Logs and screenshots: build-out/vm/firstboot/nvidia-*. Results: docs/research/firstboot.md.
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
{
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

W=build-out/vm/firstboot
PORT=${PORT:-2224}
MIRROR_PORT=${MIRROR_PORT:-8089}
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
SB=1
USERNAME=gamer
# shellcheck disable=SC2034  # USERPW, PLAIN and SESSION are read by vm-lib.sh
USERPW=varanustest
# shellcheck disable=SC2034
PLAIN=wplain
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
# shellcheck disable=SC1091
. tests/varanus-firstboot/vm-lib.sh
p=$(cat "$W/qemu.pid" 2>/dev/null)
{ [ -n "$p" ] && [ -e "/proc/$p" ]; } || { echo "no VM running in $W (run KEEP=1 vm-test.sh first)"; exit 1; }
fb_mirror
# shellcheck disable=SC2329  # run by the EXIT trap
cleanup() { [ -n "$srv" ] && kill "$srv" 2>/dev/null; }
trap cleanup EXIT
g true || { echo "no ssh into the VM on port $PORT"; exit 1; }
# shellcheck disable=SC2034
SESSION=$(g "ls /usr/share/wayland-sessions/" | grep -m1 '^plasma.*\.desktop$')
FLAG=/run/varanus-secureboot/enroll-needed
TESTCERT=/etc/uefi/certs/varanus-firstboot-test.crt
NV_PKGS="varanus-nvidia nvidia-open-driver-G07-signed-kmp-cachyos nvidia-video-G07 nvidia-compute-G07
         nvidia-compute-utils-G07 nvidia-open-driver-G07-signed-kmp-meta switcheroo-control
         openSUSE-repos-Tumbleweed-NVIDIA"

# The sample sysfs tree, in /run (gone at the next boot, as the bind mount).
fake_gpu() {
  g 'bash -s' <<'EOF'
d=/run/varanus-firstboot-test-pci
umount /sys/bus/pci/devices 2>/dev/null; rm -rf "$d"; mkdir -p "$d"
for e in /sys/bus/pci/devices/*; do ln -s "$(readlink -f "$e")" "$d/${e##*/}"; done
n=$d/0000:0f:00.0; mkdir "$n"
echo 0x030000 > "$n/class"; echo 0x10de > "$n/vendor"; echo 0x1e04 > "$n/device"
mount --bind "$d" /sys/bus/pci/devices
EOF
}
# What the shared module reads from this system, as the window reads it (as $USERNAME).
g "cat > /var/tmp/fb-state.py" <<'EOF'
import sys
sys.dont_write_bytecode = True
sys.path.insert(0, "/usr/share/varanus-firstboot")
import varanus_firstboot as vf
s = vf.system_state()
print(f"support={vf.nvidia_support()} nvidia={s['nvidia']} cert={s.get('cert')} offers={','.join(vf.offers_left(s)) or '-'}")
EOF
fb_state() { u "$USERNAME" python3 /var/tmp/fb-state.py; }
flag() { g "test -e $FLAG" && echo "set ($(g "cat $FLAG" | tr '\n' ' '))" || echo "absent"; }
# The window's closing line for the NVIDIA offer (success or failure), empty while it works.
nv_status() { a11y texts 2>/dev/null | grep -m1 -E "^NVIDIA's driver (is installed\. (Restart|Secure Boot)|wasn't installed)"; }
# shellcheck disable=SC2329  # called through wait_for
nv_done() { [ -n "$(nv_status)" ]; }
# shellcheck disable=SC2329
license_ready() { grep -q "^check box | I accept NVIDIA's license | showing,enabled" <<<"$(a11y tree 2>/dev/null | sed 's/^ *//')"; }
# vm_boot <code file> [vars file]: power off and boot again with that firmware, and with a
# copy of that vars file as the VM's vars when given.
vm_boot() {
  g "systemctl poweroff" >/dev/null 2>&1
  local p; p=$(cat "$W/qemu.pid")
  wait_for 120 test ! -e "/proc/$p" || { echo "    VM didn't power off; killing it"; kill "$p"; sleep 3; }
  rm -f "$W/qemu.pid"
  [ -n "${2:-}" ] && cp "$2" "$W/vars.bin"
  fb_start "$1" || { bad "no ssh after booting with $(basename "$1")"; exit 1; }
  g "timeout 300 systemctl is-system-running --wait" >/dev/null 2>&1
  echo "    booted $(g uname -r); $(g "mokutil --sb-state" 2>&1 | head -1)"
}

# nv_run <name> <expected message part> <part that must not be in it>: the NVIDIA offer
# through the window at a login.
nv_run() {
  local n=$1 want=$2 unwant=$3 out
  fake_gpu
  echo "    state before: $(fb_state); flag: $(flag)"
  login "$USERNAME" || return 1
  if ! wait_for 60 fb_window; then
    bad "$n: no window at login with the NVIDIA offer left; windows: $(windows "$USERNAME" | tr '\n' ';')"
    png "nvidia-$n-nowindow"; return 1
  fi
  ok "$n: the window opens at login"
  a11y texts > "$W/nvidia-$n-texts-login.txt" 2>&1
  grep -qx "Install NVIDIA's driver" "$W/nvidia-$n-texts-login.txt" && ok "$n: it offers NVIDIA's driver" \
    || bad "$n: no NVIDIA offer: $W/nvidia-$n-texts-login.txt"
  if wait_for 90 license_ready; then
    ok "$n: NVIDIA's license loaded, the checkbox is enabled"
  else
    bad "$n: the license checkbox isn't enabled: $(a11y tree | grep -iE 'license|loading' | head -3 | tr '\n' ';')"
  fi
  a11y tree > "$W/nvidia-$n-tree.txt" 2>&1
  out=$(grep -c '^text: ' <<<"$(a11y texts)")
  grep -q '^text: .*License For Customer Use of NVIDIA Software' <<<"$(a11y texts)" \
    && ok "$n: the window shows NVIDIA's license ($out lines)" || bad "$n: no NVIDIA license text ($out lines)"
  fbpng "nvidia-$n-window"
  a11y press "Install NVIDIA's driver" 2>/dev/null && bad "$n: the install button works without accepting" \
    || ok "$n: the install button is off until the license is accepted"
  a11y toggle "I accept NVIDIA's license"; sleep 1
  g "rpm -qa --qf '%{NAME} %{VENDOR}\n' | sort" > "$W/nvidia-$n-vendors-before.txt"
  if ! a11y press "Install NVIDIA's driver"; then bad "$n: can't press the install button"; return 1; fi
  answer_polkit pw "nvidia-$n" || echo "    (password remembered: auth_admin_keep)"
  local start; start=$(date +%s)
  if wait_for 1800 nv_done; then
    out=$(nv_status)
    echo "    message ($(( $(date +%s) - start )) s): $out"
    [[ $out == *"$want"* ]] && ok "$n: the message has \"$want\"" || bad "$n: the message lacks \"$want\""
    [[ $out == *"$unwant"* ]] && bad "$n: the message has \"$unwant\"" || ok "$n: the message doesn't have \"$unwant\""
  else
    bad "$n: the NVIDIA offer didn't finish: $(a11y texts | grep -vE '^(log|text): ' | tail -3 | tr '\n' ';')"
  fi
  a11y texts > "$W/nvidia-$n-texts.txt" 2>&1; fbpng "nvidia-$n-done"
  out=$(grep -c '^log: ' "$W/nvidia-$n-texts.txt")
  grep -q "^log: \\$ zypper -n install --auto-agree-with-licenses varanus-nvidia" "$W/nvidia-$n-texts.txt" \
    && ok "$n: the log pane shows the install command ($out lines read)" || bad "$n: no install command in the log pane ($out lines read)"
  grep -qiE '^log: .*(reject the key|trust the key|\[r/t/a|Do you agree|\(y\)es/\(n\)o)' "$W/nvidia-$n-texts.txt" \
    && bad "$n: the log shows a key or license question" || ok "$n: no key or license question in the log"
  g "rpm -qa --qf '%{NAME} %{VENDOR}\n' | sort" > "$W/nvidia-$n-vendors-after.txt"
  out=$(python3 -I -c '
import sys
b = dict(l.rstrip("\n").split(" ", 1) for l in open(sys.argv[1]) if " " in l)
a = dict(l.rstrip("\n").split(" ", 1) for l in open(sys.argv[2]) if " " in l)
for k in sorted(b):
    if k in a and a[k] != b[k]: print(f"{k}: {b[k]} -> {a[k]}")
' "$W/nvidia-$n-vendors-before.txt" "$W/nvidia-$n-vendors-after.txt")
  [ -z "$out" ] && ok "$n: no installed package changed vendor" || bad "$n: vendors changed: $(tr '\n' ';' <<<"$out")"
  echo "    new packages: $(comm -13 <(cut -d' ' -f1 "$W/nvidia-$n-vendors-before.txt" | LC_ALL=C sort -u) \
                                 <(cut -d' ' -f1 "$W/nvidia-$n-vendors-after.txt" | LC_ALL=C sort -u) | tr '\n' ' ')"
  echo "    state after: $(fb_state); flag: $(flag)"
  a11y press Close >/dev/null 2>&1; sleep 2
}

# nv_wait <name> <text the NVIDIA box must have>: the NVIDIA install waits for the certificate
# (design D8): the window opens at login, the box says why, there is no install button and no
# license, and the root helper run directly refuses with exit 9 and installs nothing.
nv_wait() {
  local n=$1 want=$2 out rc
  fake_gpu
  echo "    state before: $(fb_state); flag: $(flag)"
  login "$USERNAME" || return 1
  if ! wait_for 60 fb_window; then
    bad "$n: no window at login with the NVIDIA offer left; windows: $(windows "$USERNAME" | tr '\n' ';')"
    png "nvidia-$n-nowindow"; return 1
  fi
  ok "$n: the window opens at login"
  sleep 3; a11y texts > "$W/nvidia-$n-texts-login.txt" 2>&1
  grep -qF -- "$want" "$W/nvidia-$n-texts-login.txt" && ok "$n: the NVIDIA box says \"$want\"" \
    || bad "$n: the NVIDIA box lacks \"$want\": $W/nvidia-$n-texts-login.txt"
  grep -qx "Install NVIDIA's driver" "$W/nvidia-$n-texts-login.txt" && bad "$n: an install button" \
    || ok "$n: no install button"
  grep -q "I accept NVIDIA's license\|License For Customer Use" "$W/nvidia-$n-texts-login.txt" \
    && bad "$n: the license is shown" || ok "$n: no license and no checkbox"
  fbpng "nvidia-$n-window"
  a11y press Close >/dev/null 2>&1; sleep 2
  out=$(g "/usr/libexec/varanus-firstboot/root nvidia --accept-license" 2>&1); rc=$?
  echo "    root helper: $(tr '\n' ';' <<<"$out")"
  [ "$rc" -eq 9 ] && ok "$n: the root helper refuses (exit 9)" || bad "$n: the root helper exit $rc, wanted 9"
  g "rpm -q varanus-nvidia" >/dev/null && bad "$n: varanus-nvidia installed" || ok "$n: varanus-nvidia not installed"
  echo "    state after: $(fb_state); flag: $(flag)"
}

echo "== attached to $W: $(g uname -r); $(g "mokutil --sb-state" 2>&1 | head -1)"
echo "    $(g "rpm -q varanus-firstboot kernel-cachyos" | tr '\n' ' ')"
before=$(g "zypper -n --no-refresh lr -u" 2>&1)
grep -qi download.nvidia.com <<<"$before" && bad "an NVIDIA repo before the offer" || ok "no NVIDIA repo before the offer"
g "rpm -q varanus-nvidia" >/dev/null && bad "varanus-nvidia installed before the offer" || ok "varanus-nvidia not installed"
echo "    MOK: $(g "mokutil --list-enrolled | grep -m3 'Subject:.*CN'" | tr -s ' ' | tr '\n' ';')"
echo "    certs: $(g "ls /etc/uefi/certs" | tr '\n' ' '); flag: $(flag)"

echo "== run 1: Secure Boot on, certificate enrolled"
[ "$(flag)" = absent ] && ok "no enrollment flag before the offer" || bad "flag before the offer: $(flag)"
nv_run sb-enrolled "Restart the computer to use it." "varanus-secureboot"
# NVIDIA's repo, the pinned key, the packages and where they came from.
g "zypper -n --no-refresh lr -u" > "$W/nvidia-repos-after.txt" 2>&1
nvrepo=$(grep -i 'download.nvidia.com/opensuse/tumbleweed' "$W/nvidia-repos-after.txt")
[ -n "$nvrepo" ] && ok "NVIDIA's repo: $(tr -s ' ' <<<"$nvrepo" | cut -c1-120)" || bad "no NVIDIA repo: $W/nvidia-repos-after.txt"
NV_FPR=$(sed -n '/^[0-9A-Fa-f]\{40\}/p' firstboot/vendor-repos/nvidia/fingerprints | head -1)
grep -qi "${NV_FPR: -8}" <<<"$(g "rpm -q gpg-pubkey --qf '%{VERSION}\n'")" \
  && ok "NVIDIA's pinned key (${NV_FPR: -16}) is in rpm" || bad "NVIDIA's key ${NV_FPR: -16} isn't in rpm"
for p in $NV_PKGS; do
  out=$(g "rpm -q --qf '%{NAME}-%{VERSION}-%{RELEASE} | %{VENDOR}' $p" 2>&1)
  [[ $out == *" | "* ]] && ok "$out" || bad "$p: $out"
done
kmpver=$(g "rpm -q --qf '%{VERSION}' nvidia-open-driver-G07-signed-kmp-cachyos"); vidver=$(g "rpm -q --qf '%{VERSION}' nvidia-video-G07")
[ "${kmpver%%_k*}" = "$vidver" ] && ok "the cachyos KMP ($kmpver) matches NVIDIA's userspace ($vidver)" \
  || bad "the cachyos KMP $kmpver doesn't match NVIDIA's userspace $vidver"
g "rpm -qa 'nvidia-open-driver-G07-signed-kmp-*' 'kernel-*' | grep -E 'kmp|^kernel-(default|cachyos)-[0-9]' | sort" | sed 's/^/    installed: /'
# shellcheck disable=SC2016  # expanded in the guest
mod=$(g 'modinfo -k "$(uname -r)" -F filename nvidia' 2>&1)
[[ $mod == /lib/modules/$(g uname -r)/* || $mod == /usr/lib/modules/$(g uname -r)/* ]] \
  && ok "nvidia.ko for the running kernel: $mod" || bad "no nvidia module for $(g uname -r): $mod"
# shellcheck disable=SC2016
echo "    module signer: $(g 'modinfo -k "$(uname -r)" -F signer nvidia') (MOK above)"
# NVIDIA's packages blacklist nouveau for every kernel; kernel-default gets no NVIDIA module
# (decisions.md "KMP install"), so it has neither driver (recorded, not a check).
echo "    nouveau: $(g "grep -h nouveau /usr/lib/modprobe.d/*.conf /etc/modprobe.d/*.conf 2>/dev/null; grep -o 'rd.driver.blacklist=nouveau' /etc/default/grub" | tr '\n' ';')"
for k in $(g "ls /usr/lib/modules"); do
  echo "    kernel $k: nvidia module $(g "modinfo -k $k -F filename nvidia 2>/dev/null || echo none"), nouveau $(g "modinfo -k $k -F filename nouveau 2>/dev/null || echo none")"
done
g "varanus-secureboot status" > "$W/nvidia-secureboot-status.txt" 2>&1
sed 's/^/    status: /' "$W/nvidia-secureboot-status.txt" | head -8

echo "== run 2: Secure Boot on, a certificate not enrolled (the install waits)"
g "zypper -n rm varanus-nvidia" > "$W/nvidia-rm-2.log" 2>&1 && ok "varanus-nvidia removed (only it: $(grep -c '^ *varanus-nvidia' "$W/nvidia-rm-2.log") line)" \
  || bad "can't remove varanus-nvidia: $(tail -3 "$W/nvidia-rm-2.log")"
g "openssl req -x509 -newkey rsa:2048 -nodes -keyout /dev/null -days 30 -outform DER \
     -subj '/CN=Varanus firstboot test (throwaway)' -out $TESTCERT" >/dev/null 2>&1
g "varanus-secureboot check"
[[ $(flag) == *"$TESTCERT"* ]] && ok "varanus-secureboot check flags the throwaway certificate" || bad "flag: $(flag)"
nv_wait sb-flagged "Run sudo varanus-secureboot in a terminal"

echo "== run 2q: the certificate queued, not yet confirmed (task 3.7)"
g "printf '%s\n%s\n' varanustest varanustest | varanus-secureboot" > "$W/nvidia-enroll.log" 2>&1 \
  && ok "sudo varanus-secureboot queued it (exit 0)" || bad "varanus-secureboot exit $?: $(tail -3 "$W/nvidia-enroll.log")"
[ "$(flag)" = absent ] && ok "it cleared the flag" || bad "flag still set: $(flag)"
echo "    MokNew: $(g "ls -l /sys/firmware/efi/efivars/MokNew-* 2>&1" | tr -s ' ')"
# Recorded, not checked: what a user's own tools see (task 3.7, 2026-12-23: nothing).
echo "    as $USERNAME: mokutil --test-key: $(u "$USERNAME" mokutil --ignore-keyring --ca-check --test-key "$TESTCERT" 2>&1 | tr '\n' ' ')"
echo "    as $USERNAME: mokutil --list-new: $(u "$USERNAME" mokutil --list-new 2>&1 | head -2 | tr '\n' ' ')"
QUEUED=/run/varanus-secureboot/enroll-queued
echo "    queued list: $(g "ls -l $QUEUED 2>&1" | tr -s ' ')"
[ "$(g "stat -c %a $QUEUED" 2>/dev/null)" = 644 ] && ok "the queued list is mode 644" || bad "queued list mode: $(g "stat -c %a $QUEUED" 2>&1)"
[ "$(u "$USERNAME" cat "$QUEUED" 2>&1)" = "$TESTCERT" ] && ok "$USERNAME reads $TESTCERT in it" \
  || bad "$USERNAME reads: $(u "$USERNAME" cat "$QUEUED" 2>&1)"
[[ $(fb_state) == *"cert=queued"* ]] && ok "the window's module, as $USERNAME, reads it as queued" || bad "state: $(fb_state)"
nv_wait sb-queued "Restart the computer and confirm the enrollment"
g "mokutil --revoke-import" > "$W/nvidia-revoke.log" 2>&1 && ok "mokutil --revoke-import" \
  || bad "mokutil --revoke-import: $(tail -2 "$W/nvidia-revoke.log")"
g "test -e /sys/firmware/efi/efivars/MokNew-605dab50-e046-4300-abb6-3dd810dd8b23" && bad "MokNew still there" || ok "MokNew is gone"
g "varanus-secureboot check"
[[ $(fb_state) == *"cert=flagged"* ]] && ok "flagged again after the revoke" || bad "state: $(fb_state)"
g "test -e $QUEUED" && bad "the queued list is still there" || ok "varanus-secureboot check removed the queued list"

echo "== run 3: Secure Boot off"
autologin_off
# The VM's vars hold the Microsoft keys (and the MOK list): OVMF enforces Secure Boot with them
# even without the -ms build (seen 2026-12-22). Fresh vars have no keys; shim's fallback adds
# the boot entry again. The Secure Boot vars come back for the last boot.
cp "$W/vars.bin" "$W/vars-sb.bin"
vm_boot "$OVMF/ovmf-x86_64-4m-code.bin" "$OVMF/ovmf-x86_64-4m-vars.bin"
grep -q 'SecureBoot disabled' <<<"$(g "mokutil --sb-state" 2>&1)" && ok "Secure Boot is off" || bad "SB state: $(g "mokutil --sb-state" 2>&1)"
g "test -e $TESTCERT" && ok "the throwaway certificate is still there" || bad "the throwaway certificate is gone"
[ "$(flag)" = absent ] && ok "no flag with Secure Boot off" || bad "flag with Secure Boot off: $(flag)"
nv_run sb-off "Restart the computer to use it." "varanus-secureboot"

echo "== back to Secure Boot on (for vm-update-test.sh)"
g "rm -f $TESTCERT"
autologin_off
vm_boot "$OVMF/ovmf-x86_64-ms-4m-code.bin" "$W/vars-sb.bin"
grep -q 'SecureBoot enabled' <<<"$(g "mokutil --sb-state" 2>&1)" && ok "Secure Boot is on, kernel $(g uname -r) boots with the KMP installed" \
  || bad "SB state: $(g "mokutil --sb-state" 2>&1)"
[ "$(flag)" = absent ] && ok "no flag once the throwaway certificate is gone" || bad "flag: $(flag)"
g "rpm -q varanus-nvidia" >/dev/null && ok "varanus-nvidia installed" || bad "varanus-nvidia not installed"
g "journalctl -b -1 --no-pager" > "$W/nvidia-journal.log" 2>&1

echo "fails: $fails (logs and screenshots in $W/nvidia-*)"
echo "VM left running: W=$W PORT=$PORT"
exit "$fails"
}
