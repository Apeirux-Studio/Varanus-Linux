#!/bin/bash
# SPDX-License-Identifier: MIT
# Shared helpers for the varanus-firstboot VM tests (add-first-boot-helper group 4):
# tests/varanus-firstboot/vm-test.sh (4.1) starts the VM, vm-nvidia-test.sh (4.2) and
# vm-update-test.sh (4.3) attach to the VM it left running with KEEP=1.
# Source from the repo root after tests/lib/vm.sh, with W, PORT, USERNAME, USERPW and PLAIN set.
# shellcheck disable=SC2329  # several helpers are only called through wait_for

# fb_start <firmware code file>: boot the overlay in $W with that OVMF build (Secure Boot on
# with ovmf-x86_64-ms-4m-code.bin, off with ovmf-x86_64-4m-code.bin), then wait for ssh.
fb_start() {
  qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 4 -m 6G \
    -drive if=pflash,format=raw,readonly=on,file="$1" \
    -drive if=pflash,format=raw,file="$W/vars.bin" -drive file="$W/disk.qcow2",if=virtio \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
    -display none -vga std -device qemu-xhci -device usb-tablet \
    -serial file:"$W/serial.log" -monitor unix:"$W/mon.sock",server,nowait \
    -qmp unix:"$W/qmp.sock",server,nowait -daemonize -pidfile "$W/qemu.pid" || return 1
  wait_ssh 2>/dev/null || wait_ssh
}
# fb_mirror: serve build-out/vm/varanus-mirror/ on $MIRROR_PORT (the installed system's
# Varanus repos point there) unless something already listens; sets srv to the server's pid.
# shellcheck disable=SC2034  # srv is read by the calling script
fb_mirror() {
  srv=""
  grep -q ":$MIRROR_PORT " <<<"$(ss -ltn)" && return 0
  python3 -m http.server --bind 127.0.0.1 --directory build-out/vm/varanus-mirror "$MIRROR_PORT" \
    > "$W/mirror.log" 2>&1 & srv=$!
}

# wait_for <seconds> <command...>: retry until it succeeds.
wait_for() {
  local end=$(($(date +%s) + $1)); shift
  until "$@"; do (( $(date +%s) > end )) && return 1; sleep 2; done
}
png() { shot "$1"; magick "$W/$1.ppm" "$W/$1.png" && rm -f "$W/$1.ppm"; }
# u <user> <command>: in that user's service manager, where Plasma starts apps too.
u() { local who=$1; shift; g "systemd-run --user -M $who@ --pipe --wait -q -- $*" </dev/null; }
# Arguments quoted for the guest's shell: u passes one command line through ssh.
a11y() { u "$USERNAME" python3 /var/tmp/fb-a11y.py "$(printf '%q ' "$@")"; }
plasma_of() { g "pgrep -u $1 -x plasmashell" >/dev/null 2>&1; }
# KWin script (stdin) in a user's session; its print("TAG ...") lines from the journal, TAG
# replaced by a tag of this call, so earlier calls' lines don't count.
kwin() {
  local who=$1 tag=fbtest-$RANDOM$RANDOM id
  g "sed 's/TAG/$tag/g' > /var/tmp/$tag.js; chmod 644 /var/tmp/$tag.js"
  id=$(u "$who" busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting loadScript ss "/var/tmp/$tag.js" "$tag")
  u "$who" busctl --user call org.kde.KWin "/Scripting/Script${id#i }" org.kde.kwin.Script run >/dev/null 2>&1; sleep 1
  u "$who" busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s "$tag" >/dev/null 2>&1
  g "journalctl -b --no-pager -o cat --since=-60s; rm -f /var/tmp/$tag.js" | sed -n "s/^\(js: \)\{0,1\}$tag //p"
}
# Windows of a user's session: "<desktop file> | <class> | <caption> | <active>".
windows() {
  kwin "$1" <<'EOF'
for (const w of workspace.windowList())
    if (w.normalWindow || w.dialog)
        print("TAG " + w.desktopFileName + " | " + w.resourceClass + " | " + w.caption + " | " + (w === workspace.activeWindow));
EOF
}
fb_window() { grep -q '^varanus-firstboot |' <<<"$(windows "${1:-$USERNAME}")"; }
polkit_window() { grep -qi 'polkit' <<<"$(windows "$USERNAME")"; }
raise_polkit() {
  kwin "$USERNAME" <<'EOF' >/dev/null
for (const w of workspace.windowList())
    if (/polkit/i.test(w.desktopFileName) || /polkit/i.test(w.resourceClass)) workspace.activeWindow = w;
EOF
}
# fbpng <name>: screenshot with the window raised (Steam's login dialog opens over it at login).
fbpng() {
  kwin "$USERNAME" <<'EOF' >/dev/null
for (const w of workspace.windowList())
    if (w.desktopFileName === "varanus-firstboot") workspace.activeWindow = w;
EOF
  sleep 1; png "$1"
}
# login <user>: end that user's sessions and user manager, then an SDDM autologin as them.
# Tumbleweed's SDDM takes the autologin user from DISPLAYMANAGER_AUTOLOGIN in
# /etc/sysconfig/displaymanager and ignores User= in an [Autologin] drop-in (seen 2026-12-22);
# the drop-in still sets the session (the vendor default, default.desktop, doesn't exist).
login() {
  local who=$1 uid
  uid=$(g "id -u $who")
  g "printf '[Autologin]\nSession=%s\n' '$SESSION' > /etc/sddm.conf.d/zz-varanus-firstboot-test.conf
     sed -i 's/^DISPLAYMANAGER_AUTOLOGIN=.*/DISPLAYMANAGER_AUTOLOGIN=\"$who\"/' /etc/sysconfig/displaymanager"
  g "systemctl stop display-manager.service; loginctl terminate-user $USERNAME $PLAIN 2>/dev/null;
     systemctl stop user@$(g "id -u $USERNAME").service user@$(g "id -u $PLAIN").service 2>/dev/null
     sleep 2; systemctl start display-manager.service" </dev/null
  wait_for 180 plasma_of "$who" || { bad "no Plasma session for $who after the autologin"; png "login-$who-failed"; return 1; }
  # Autostart runs early in the session; the window takes some seconds to read zypper's state.
  sleep 30
  echo "    logged in as $who (uid $uid): $(g "loginctl list-sessions --no-legend" | grep -c " $who ") session(s)"
}
# autologin_off: no autologin any more (the test's drop-in and sysconfig value removed).
autologin_off() {
  g "rm -f /etc/sddm.conf.d/zz-varanus-firstboot-test.conf
     sed -i 's/^DISPLAYMANAGER_AUTOLOGIN=.*/DISPLAYMANAGER_AUTOLOGIN=\"\"/' /etc/sysconfig/displaymanager"
}
autostart_ran() {   # the autostart entry's unit for $1 finished, or is still running
  u "$1" systemctl --user list-units --all --no-legend --plain "'app-varanus*firstboot*'" 2>/dev/null
}
# The password dialog after pressing an offer: canceled (esc) or answered (pw). Without a
# dialog (auth_admin_keep remembers the last answer for 5 minutes) nothing is typed.
answer_polkit() {
  local how=$1 n=$2
  if wait_for 60 polkit_window; then   # the first one after login can take over 30 s (2026-12-23)
    sleep 2; raise_polkit; sleep 1; png "$n-polkit"
    if [ "$how" = esc ]; then keys esc; else typetext "$USERPW"; keys ret; fi
    return 0
  fi
  echo "    no password dialog ($n); windows: $(windows "$USERNAME" | tr '\n' ';')"
  return 1
}
status_has() { grep -qF -- "$1" <<<"$(a11y texts 2>/dev/null)"; }
sys_state() {   # repos, keys and every package's vendor, for before/after comparisons
  g "zypper -n --no-refresh lr | sed 1,2d | cut -d'|' -f2 | sort; rpm -q gpg-pubkey | sort;
     rpm -qa --qf '%{NAME} %{VENDOR}\n' | sort"
}
