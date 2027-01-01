#!/bin/bash
# SPDX-License-Identifier: MIT
# Tiling desktop bake-off, stage 1 (docs/research/tiling-desktop.md "Stage 1"): install one
# candidate session on an overlay of the last Agama install's disk, log in to it through
# SDDM autologin, and run the functional checks 1 to 8 of that note. Most checks are
# reported as INFO (a VM can't judge them); PASS/FAIL only where the answer is clear.
#   tests/tiling/vm-bakeoff.sh CANDIDATE      B (Umbriel + Noctalia), A (KWin + Noctalia, no
#                                             plasmashell), C (cosmic-comp + Noctalia); A and C
#                                             use our session files in tests/tiling/session/;
#                                             control and niri are listed but not written yet
# Env: KEEP=1 leaves the VM running at the end (ssh: PORT, key in the work dir);
#   STEAM=0 skips Steam (its first start downloads about 300 MB); PORT (default 2224).
# Base: build-out/vm/agama-run/{disk.qcow2,vars.bin,key} from tests/installer/agama-vm-test.sh
# (Secure Boot on, MOK enrolled); the base is never written (qcow2 overlay, vars copied).
# Logs and screenshots: build-out/vm/tiling-CANDIDATE/. Needs network (zypper). 15 to 40 min.
# shellcheck disable=SC2015  # ok/bad/info only echo, so `A && ok || bad` is a safe if/else
set -uo pipefail
{
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
info() { echo "  INFO $*"; }
fails=0

CAND=${1:-}
BASEDIR=build-out/vm/agama-run
PORT=${PORT:-2224}
KEEP=${KEEP:-0}
STEAM=${STEAM:-1}
USERNAME=gamer
USERPW=varanustest   # agama-vm-test.sh's throwaway password; letters only (typed by sendkey)
# Test tools, not part of any candidate: wayland-info, vkcube, a software Vulkan driver for
# the VM's -vga std (no GPU), an X11 app, a GTK 4 app.
TOOLS="wayland-utils vulkan-tools libvulkan_lvp xeyes zenity"

# Per candidate: packages (Recommends are off on Varanus: list what it needs), the session
# file SDDM starts, the compositor's process name.
case $CAND in
  # Umbriel Recommends noctalia and xdg-desktop-portal-gnome; its portals.conf uses umbriel;gtk,
  # and -gtk is already on Varanus (varanus-desktop-kde), so -gnome is left out.
  B) PKGS="umbriel noctalia"; SESSION=umbriel.desktop; COMP=umbriel ;;
  # KWin is on Varanus already (Plasma). No PlasmaZones yet: not packaged (research note).
  A) PKGS="noctalia"; SESSION=kwin-noctalia.desktop; COMP=kwin_wayland ;;
  # cosmic-comp's portal (Screenshot, ScreenCast), as B has xdg-desktop-portal-umbriel.
  C) PKGS="cosmic-comp xdg-desktop-portal-cosmic noctalia"; SESSION=cosmic-noctalia.desktop; COMP=cosmic-comp ;;
  control|niri) echo "candidate $CAND: session setup not written yet (see the research note)"; exit 2 ;;
  *) echo "usage: $0 B|A|C|control|niri"; exit 2 ;;
esac

for f in disk.qcow2 vars.bin key; do
  [ -f "$BASEDIR/$f" ] || { echo "missing $BASEDIR/$f: run tests/installer/agama-vm-test.sh"; exit 1; }
done
W=build-out/vm/tiling-$CAND
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
rm -rf "$W" && mkdir -p "$W"
cp "$BASEDIR/key" "$BASEDIR/vars.bin" "$W/" && chmod 600 "$W/key"
qemu-img create -q -f qcow2 -b "$(realpath "$BASEDIR/disk.qcow2")" -F qcow2 "$W/disk.qcow2" || exit 1

# As agama-vm-test.sh's qemu_up, plus a sound card so PipeWire has a sink (volume OSD).
qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 4 -m 6G \
  -drive if=pflash,format=raw,readonly=on,file="$OVMF/ovmf-x86_64-ms-4m-code.bin" \
  -drive if=pflash,format=raw,file="$W/vars.bin" \
  -drive file="$W/disk.qcow2",if=virtio \
  -audiodev none,id=snd0 -device ich9-intel-hda -device hda-output,audiodev=snd0 \
  -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
  -display none -vga std -serial file:"$W/serial.log" \
  -monitor unix:"$W/mon.sock",server,nowait -daemonize -pidfile "$W/qemu.pid" || exit 1
[ "$KEEP" = 1 ] || trap stop_vm EXIT
png() { shot "$1" && magick "$W/$1.ppm" "$W/$1.png" && rm -f "$W/$1.ppm"; }
wait_ssh 2>/dev/null || wait_ssh || { bad "no ssh into the base system"; exit 1; }
# shellcheck disable=SC2016  # expanded in the guest
echo "== $CAND on $(g 'uname -r'), $(g '. /etc/os-release; echo $PRETTY_NAME')"
BOOT_TS=$(g "date '+%Y-%m-%d %H:%M:%S'")

echo "== 1. packages"
g "zypper -n --gpg-auto-import-keys ref" > "$W/zypper-ref.log" 2>&1 || info "zypper ref: $(tail -2 "$W/zypper-ref.log" | tr '\n' ' ')"
g "zypper -n in --dry-run $PKGS" > "$W/dry-run.log" 2>&1
new=$(grep -oE '^[0-9]+ new packages? to install' "$W/dry-run.log" | grep -oE '^[0-9]+')
size=$(grep -oE '[0-9.]+ [KMG]iB +required by packages that will be installed' "$W/dry-run.log" | grep -oE '^[0-9.]+ [KMG]iB')
info "$PKGS: ${new:-0} new packages, ${size:-?} installed ($W/dry-run.log)"
grep -qE 'packages? to remove|package to remove' "$W/dry-run.log" \
  && bad "the install would remove packages (Plasma must stay): $(grep -A3 'to remove' "$W/dry-run.log" | tr '\n' ' ')" \
  || ok "nothing removed: the session installs next to Plasma"
# 106: a repo didn't refresh (the Agama test's varanus-local medium is gone); 107: a %post
# failed; both still install.
g "zypper -n in $PKGS $TOOLS" > "$W/zypper-in.log" 2>&1; rc=$?
case $rc in
  0|106|107) ok "installed $PKGS (+ test tools; zypper exit $rc)" ;;
  *) bad "zypper in (exit $rc): $(tail -5 "$W/zypper-in.log" | tr '\n' ' ')"; exit 1 ;;
esac
# Recommends of the candidate's packages that Varanus leaves out: informational, but anything
# the session needs must be in PKGS.
# A rich dependency, "(a or b)", is listed as it stands.
missing=$(g "for p in $PKGS; do rpm -q --recommends \$p; done | sort -u |
  while read -r c; do case \$c in '('*) echo \"\$c;\" ;; *) rpm -q --whatprovides \"\${c%% *}\" >/dev/null 2>&1 || echo \"\${c%% *};\" ;; esac; done" | tr '\n' ' ')
info "Recommends left out: ${missing:-none}"

echo "== 2. session"
g "ls /usr/share/wayland-sessions/plasma*.desktop" >/dev/null 2>&1 && ok "Plasma's session still listed" || bad "no plasma*.desktop session"
case $CAND in
  B)
    # The packaged config has autostart commented out; start Noctalia from it, and use
    # Konsole (on Varanus) where it binds kitty (not on Varanus).
    g "install -d -o $USERNAME -g users ~$USERNAME/.config/umbriel &&
       sed -E -e 's/^#? *autostart *=.*/autostart = [\"noctalia\"]/' -e 's/spawn kitty/spawn konsole/' \
         /usr/share/umbriel/config.toml > ~$USERNAME/.config/umbriel/config.toml &&
       chown $USERNAME:users ~$USERNAME/.config/umbriel/config.toml"
    g "grep -n -E '^autostart|spawn konsole' ~$USERNAME/.config/umbriel/config.toml" > "$W/config-lines.txt" 2>&1
    grep -q '^[0-9]*:autostart = \["noctalia"\]' "$W/config-lines.txt" \
      && ok "umbriel config starts noctalia" || bad "umbriel config: $(tr '\n' ' ' < "$W/config-lines.txt")"
    ;;
  A|C)
    # No session exists for KWin without plasmashell, or cosmic-comp without cosmic-session:
    # ours, from tests/tiling/session/ (under /usr/local in the guest; a package would use
    # /usr). Noctalia's user unit is shipped as an asset only: enabled here for the session.
    d=tests/tiling/session/$CAND
    start=$(basename "$d"/start-*); target=$(basename "$d"/*.target)
    gput tests/tiling/session/bakeoff-session "$d"/*
    g "install -D -m 755 /root/$start /usr/local/bin/$start &&
       install -D -m 755 /root/bakeoff-session /usr/local/libexec/bakeoff-session &&
       install -D -m 644 /root/$target /etc/systemd/user/$target &&
       install -D -m 644 /usr/share/noctalia/assets/noctalia.service /etc/systemd/user/noctalia.service &&
       install -D -m 644 /root/$SESSION /usr/share/wayland-sessions/$SESSION" \
      && ok "session $CAND files installed" || bad "installing the session $CAND files"
    # cosmic-comp tiles only when asked (cosmic-config key, as COSMIC Settings writes it).
    if [ "$CAND" = C ]; then
      c=~$USERNAME/.config/cosmic
      g "install -d -o $USERNAME -g users $c $c/com.system76.CosmicComp $c/com.system76.CosmicComp/v1 &&
         echo true > $c/com.system76.CosmicComp/v1/autotile && chown $USERNAME:users $c/com.system76.CosmicComp/v1/autotile" \
        && ok "cosmic-comp autotile on" || bad "writing cosmic-comp's autotile key"
    fi
    ;;
esac
g "test -f /usr/share/wayland-sessions/$SESSION" && ok "SDDM lists $SESSION" || bad "no /usr/share/wayland-sessions/$SESSION"
# openSUSE's SDDM takes the autologin user from sysconfig (DISPLAYMANAGER_AUTOLOGIN; empty there
# turns autologin off whatever sddm.conf says), the session from sddm.conf (2026-12-27).
g "sed -i 's/^DISPLAYMANAGER_AUTOLOGIN=.*/DISPLAYMANAGER_AUTOLOGIN=\"$USERNAME\"/' /etc/sysconfig/displaymanager"
# VM only: wlroots refuses llvmpipe (-vga std has no GPU) unless told to accept it. The user
# manager reads this when the session starts it (Umbriel runs as a user service).
g "install -d -o $USERNAME -g users ~$USERNAME/.config/environment.d &&
   echo WLR_RENDERER_ALLOW_SOFTWARE=1 > ~$USERNAME/.config/environment.d/90-bakeoff-vm.conf &&
   chown $USERNAME:users ~$USERNAME/.config/environment.d/90-bakeoff-vm.conf"
g "install -d /etc/sddm.conf.d && printf '[Autologin]\nUser=$USERNAME\nSession=$SESSION\n' > /etc/sddm.conf.d/99-bakeoff.conf"
g "systemctl restart display-manager"
# The session's environment, from Noctalia's process (the compositor starts it).
shell_pid() { g "pgrep -u $USERNAME -x noctalia | head -1" 2>/dev/null; }
for _ in $(seq 60); do [ -n "$(shell_pid)" ] && break; sleep 3; done
sleep 10   # let the bar draw
png session
case $CAND in B) keys esc; sleep 1 ;; esac   # Umbriel shows its keybind sheet at the first start
pid=$(shell_pid)
if [ -z "$pid" ]; then
  bad "no noctalia process after 3 min; compositor: $(g "pgrep -a -u $USERNAME $COMP" | tr '\n' ' ')"
  g "journalctl -b --no-pager -u display-manager; journalctl -b --no-pager _UID=\$(id -u $USERNAME)" > "$W/journal.log" 2>&1
  exit 1
fi
g "pgrep -u $USERNAME -x $COMP" >/dev/null && ok "$COMP running, noctalia running (pid $pid)" || bad "$COMP not running"
g "loginctl list-sessions --no-legend | awk '\$3 == \"$USERNAME\" {print \$1}' | while read -r s; do
     loginctl show-session \$s -p Type -p Desktop -p Active | tr '\n' ' '; echo; done" > "$W/sessions.txt"
info "logind: $(tr '\n' ' ' < "$W/sessions.txt")"
g "tr '\0' '\n' < /proc/$pid/environ | grep -E '^(WAYLAND_DISPLAY|DISPLAY|XDG_CURRENT_DESKTOP|XDG_SESSION_TYPE|XDG_SESSION_DESKTOP|XDG_RUNTIME_DIR|DBUS_SESSION_BUS_ADDRESS|UMBRIEL_SOCKET|NIRI_SOCKET|HYPRLAND_INSTANCE_SIGNATURE)=' > /root/sess.env"
info "session env: $(g 'tr "\n" " " < /root/sess.env')"
# shellcheck disable=SC2016  # expanded in the guest
in_s() { g 'runuser -u '"$USERNAME"' -- env $(cat /root/sess.env) '"$*" </dev/null; }
# Starts an app as a transient user unit with the session's environment; $1 is a unit name.
app() {
  local u=$1; shift
  # shellcheck disable=SC2016
  g 'systemd-run --user -M '"$USERNAME"'@ -q --unit=bakeoff-'"$u"' $(sed "s/^/--setenv=/" /root/sess.env) -- '"$*" </dev/null
}
alive() { g "systemctl --user -M $USERNAME@ is-active -q bakeoff-$1" 2>/dev/null; }
stop_app() { g "systemctl --user -M $USERNAME@ stop bakeoff-$1" >/dev/null 2>&1; }
# Window list, where the compositor has a query; app ids, one per line.
windows() {
  case $CAND in
    B) in_s "umbriel windows --json" 2>/dev/null | python3 -c '
import json, sys
try: d = json.load(sys.stdin)
except Exception: sys.exit(0)
for w in (d if isinstance(d, list) else d.get("windows", [])):
    print(w.get("app_id") or w.get("class") or w.get("title") or "?",
          "(X11)" if w.get("xwayland") else "",
          "(fullscreen)" if w.get("fullscreen") else "")' ;;
  esac
}
# XDG autostart also runs in the candidate's session (systemd's xdg-autostart-generator).
info "windows at start: $(windows | tr '\n' ' ')"

echo "== 3. protocols (wayland-info)"
in_s wayland-info > "$W/wayland-info.txt" 2>&1
globals=$(grep -oE "interface: '[a-z0-9_]+'" "$W/wayland-info.txt" | cut -d"'" -f2 | sort -u)
[ -n "$globals" ] || bad "wayland-info printed no globals: $(head -3 "$W/wayland-info.txt")"
has() { grep -qx "$1" <<<"$globals"; }
has zwlr_layer_shell_v1 && ok "layer-shell" || bad "no layer-shell (Noctalia can't draw)"
yes="" no=""
for p in wp_tearing_control_manager_v1 wp_color_manager_v1 wp_linux_drm_syncobj_manager_v1 \
  wp_fifo_manager_v1 wp_commit_timing_manager_v1 ext_workspace_manager_v1 \
  zwlr_screencopy_manager_v1 ext_image_copy_capture_manager_v1 ext_data_control_manager_v1 \
  zwlr_data_control_manager_v1 zwlr_gamma_control_manager_v1 zwlr_foreign_toplevel_manager_v1 \
  ext_foreign_toplevel_list_v1 zwp_pointer_constraints_v1 zwp_relative_pointer_manager_v1 \
  ext_session_lock_manager_v1 wp_content_type_manager_v1 wp_presentation \
  zxdg_decoration_manager_v1 org_kde_plasma_virtual_desktop_management; do
  has "$p" && yes+=" $p" || no+=" $p"
done
info "advertised:$yes"
info "absent:${no:- none} (syncobj needs a DRM device with syncobj; -vga std has none)"

echo "== 4. Noctalia"
in_s "noctalia msg --help" > "$W/noctalia-msg-help.txt" 2>&1
in_s "noctalia msg status" > "$W/noctalia-status.json" 2>&1 \
  && ok "noctalia msg status answers ($W/noctalia-status.json)" || bad "noctalia msg status: $(head -2 "$W/noctalia-status.json")"
owner() {   # the process that owns a session-bus name
  local p; p=$(in_s "busctl --user status $1" 2>/dev/null | sed -n 's/^PID=//p')
  [ -n "$p" ] && g "ps -o comm= -p $p" || echo none
}
info "notifications daemon: $(owner org.freedesktop.Notifications)"
info "tray watcher (StatusNotifierWatcher): $(owner org.kde.StatusNotifierWatcher)"
in_s "busctl --user call org.freedesktop.Notifications /org/freedesktop/Notifications \
  org.freedesktop.Notifications Notify susssasa{sv}i bakeoff 0 '' 'Bake-off' 'test notification' 0 0 8000" \
  > "$W/notify.txt" 2>&1 && ok "notification sent (id $(awk '{print $2}' "$W/notify.txt"))" \
  || bad "Notify: $(cat "$W/notify.txt")"
sleep 2; png notification
for p in launcher control-center session; do
  in_s "noctalia msg panel-open $p" > "$W/panel.txt" 2>&1 \
    && { sleep 2; png "panel-$p"; ok "panel $p opens (panel-$p.png)"; } || bad "panel $p: $(cat "$W/panel.txt")"
  in_s "noctalia msg panel-close" >/dev/null 2>&1; sleep 1
done
in_s "noctalia msg volume-up" > "$W/volume.txt" 2>&1 \
  && { sleep 0.5; png osd-volume; info "volume up: OSD in osd-volume.png"; } \
  || info "volume-up: $(cat "$W/volume.txt")"
# Lock through logind, as idle and the lid would; then unlock by typing the password.
sid=$(g "loginctl list-sessions --no-legend | awk '\$3 == \"$USERNAME\" && \$0 ~ /seat0/ {print \$1; exit}'")
g "loginctl lock-session $sid"; sleep 4; png locked
g "loginctl show-session $sid -p LockedHint" > "$W/lockedhint.txt" 2>&1
info "after lock-session: $(cat "$W/lockedhint.txt") (screen in locked.png)"
info "lock screen processes: $(g "pgrep -a -u $USERNAME -f 'kscreenlocker|noctalia' | awk '{print \$2}' | xargs -n1 basename" 2>/dev/null | sort -u | tr '\n' ' ')"
if grep -qx LockedHint=yes "$W/lockedhint.txt"; then
  typetext "$USERPW"; keys ret; sleep 4; png unlocked
  grep -qx LockedHint=no <<<"$(g "loginctl show-session $sid -p LockedHint")" \
    && ok "lock screen from logind's lock-session; unlocked with the password" \
    || bad "after typing the password: $(g "loginctl show-session $sid -p LockedHint") (unlocked.png)"
else
  bad "logind's lock-session locked nothing (locked.png; noctalia: $(g "journalctl -b --no-pager -o cat _UID=\$(id -u $USERNAME) | grep -m1 'session lock monitor'" 2>/dev/null))"
fi

echo "== 5. apps"
# A Brave restored by Plasma's session restore (XDG autostart, runs in KDE sessions) would take
# the new window and exit ("Opening in existing browser session").
g "pkill -u $USERNAME -f /opt/brave" 2>/dev/null && sleep 3
app dolphin dolphin; app zenity zenity --info --text=GTK4; app xeyes xeyes; app brave brave-browser
sleep 25
for a in dolphin zenity xeyes brave; do alive $a && ok "$a still running after 25 s" || bad "$a exited: $(g "journalctl -b --no-pager -n 5 _SYSTEMD_USER_UNIT=bakeoff-$a.service" 2>&1 | tr '\n' ' ')"; done
info "windows: $(windows | tr '\n' ' ')"
case $CAND in
  B) grep -qi '^xeyes (X11)' <<<"$(windows)" && ok "xeyes runs through Xwayland" || bad "xeyes not an Xwayland window" ;;
  A|C) g "pgrep -u $USERNAME -x Xwayland" >/dev/null && ok "Xwayland running (no window list CLI; xeyes alive above)" \
       || bad "no Xwayland process" ;;
esac
png apps
for a in dolphin zenity xeyes brave; do stop_app $a; done
g "pkill -u $USERNAME -f /opt/brave" 2>/dev/null   # Chromium moves itself to its own scope
if [ "$STEAM" = 1 ]; then
  app steam steam
  for _ in $(seq 120); do g "pgrep -u $USERNAME -f steamwebhelper" >/dev/null 2>&1 && break; sleep 5; done
  sleep 30; png steam
  g "pgrep -u $USERNAME -f steamwebhelper" >/dev/null 2>&1 \
    && ok "Steam's web helper is up (login window in steam.png)" || bad "no steamwebhelper after 10 min (steam.png)"
  stop_app steam
fi

echo "== 6. portals"
g "pgrep -a -f -u $USERNAME /usr/libexec/xdg-desktop-portal" > "$W/portals.txt" 2>&1
info "portal processes: $(awk '{print $2}' "$W/portals.txt" | xargs -n1 basename 2>/dev/null | tr '\n' ' ')"
desk=$(g "sed -n 's/^XDG_CURRENT_DESKTOP=//p' /root/sess.env")
info "portals.conf for '$desk': $(g "ls /usr/share/xdg-desktop-portal/ | grep -i portals.conf" | tr '\n' ' ')"
for i in ScreenCast:AvailableSourceTypes Screenshot:version FileChooser:version; do
  v=$(in_s "busctl --user get-property org.freedesktop.portal.Desktop /org/freedesktop/portal/desktop org.freedesktop.portal.${i%%:*} ${i#*:}" 2>&1)
  [[ $v == [a-z]\ * ]] && ok "${i%%:*} ${i#*:}: $v" || bad "${i%%:*}: $v"
done

echo "== 7. games"
in_s "vulkaninfo --summary" > "$W/vulkaninfo.txt" 2>&1
info "Vulkan: $(grep -m1 -E 'deviceName' "$W/vulkaninfo.txt" | xargs)"
app vkcube vkcube --wsi wayland; sleep 10
alive vkcube && ok "vkcube windowed (Wayland) runs" || bad "vkcube: $(g "journalctl -b --no-pager -n 5 _SYSTEMD_USER_UNIT=bakeoff-vkcube.service" 2>&1 | tr '\n' ' ')"
png vkcube
case $CAND in B)
  in_s "umbriel msg window-toggle-fullscreen" >/dev/null 2>&1; sleep 3; png vkcube-fullscreen
  grep -q '^vkcube.*(fullscreen)' <<<"$(windows)" && ok "vkcube fullscreen (compositor action)" \
    || bad "vkcube not fullscreen: $(windows | tr '\n' ' ')" ;;
  A|C) info "vkcube fullscreen: not scripted on $COMP (no action CLI; stage 2 checks it by hand)" ;;
esac
stop_app vkcube
if g "command -v gamescope" >/dev/null 2>&1; then
  app gamescope gamescope -W 800 -H 600 -- vkcube; sleep 15
  alive gamescope && ok "gamescope nested with vkcube runs" || info "gamescope nested: $(g "journalctl -b --no-pager -n 4 _SYSTEMD_USER_UNIT=bakeoff-gamescope.service" 2>&1 | tr '\n' ' ')"
  png gamescope; stop_app gamescope
else info "gamescope not installed"; fi

echo "== 8. settings"
case $CAND in B)
  for q in outputs color tearing; do in_s "umbriel $q" > "$W/umbriel-$q.txt" 2>&1; done
  info "umbriel outputs, color, tearing: $W/umbriel-*.txt" ;;
  A)
    in_s "busctl --user call org.kde.KWin /KWin org.kde.KWin supportInformation" > "$W/kwin-support.txt" 2>&1
    info "KWin support information: $W/kwin-support.txt" ;;
  C) info "COSMIC Settings not installed (cosmic-settings pulls most of COSMIC): $(g "rpm -q --whatrequires cosmic-comp" 2>&1 | head -3 | tr '\n' ' ')" ;;
esac
app systemsettings systemsettings; sleep 15
alive systemsettings && info "KDE System Settings opens (systemsettings.png): which modules work is stage 2" \
  || info "systemsettings exited"
png systemsettings; stop_app systemsettings

echo "== core dumps"
# A dump from a test tool's unit (bakeoff-*) is INFO: e.g. vkcube under gamescope on lavapipe.
g "journalctl --no-pager -o json --since='$BOOT_TS' MESSAGE_ID=fc2e22bc6ee647b6b90729ab34a250b1" > "$W/coredumps.json" 2>/dev/null
dumps=$(python3 -c '
import json, sys
for l in open(sys.argv[1]):
    try: e = json.loads(l)
    except ValueError: continue
    u = e.get("COREDUMP_USER_UNIT") or e.get("COREDUMP_UNIT") or "?"
    print("tool" if u.startswith("bakeoff-") else "session", e.get("COREDUMP_EXE", "?") + "(" + u + ")")
' "$W/coredumps.json")
tool=$(awk '$1 == "tool" {print $2}' <<<"$dumps" | xargs); sess=$(awk '$1 == "session" {print $2}' <<<"$dumps" | xargs)
[ -n "$tool" ] && info "core dumps of test tools: $tool"
[ -z "$sess" ] && ok "no core dumps from the session" || bad "core dumps: $sess"
g "journalctl -b --no-pager" > "$W/journal.log" 2>&1

echo "== $CAND: $fails failure(s); logs and screenshots in $W/"
[ "$KEEP" = 1 ] && echo "VM left running: ssh -i $W/key -p $PORT root@127.0.0.1; stop: kill \$(cat $W/qemu.pid)"
[ "$fails" = 0 ]
exit
}
