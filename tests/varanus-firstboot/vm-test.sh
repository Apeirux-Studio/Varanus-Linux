#!/bin/bash
# SPDX-License-Identifier: MIT
# add-first-boot-helper task 4.1: varanus-firstboot on an installed system, in an overlay of
# the disk of a tests/installer/agama-vm-test.sh run (Secure Boot on) that installed the local
# packages:
#   MIRROR=1 LOCAL_RPMS="build-out/firstboot build-out/desktop-kde build-out/base" \
#     tests/installer/agama-vm-test.sh
# That run's logins already met the window; the overlay starts from the state they left
# (nothing set up: the helper decides from the system, design D5).
# Each login is a real SDDM login (autologin set up, then a display manager restart),
# so XDG autostart runs as at any login. The window is read and pressed through AT-SPI
# (tests/varanus-firstboot/a11y.py; QT_LINUX_ACCESSIBILITY_ALWAYS_ON=1 from a test file in
# /etc/xdg/plasma-workspace/env/); the polkit dialog is raised with a KWin script and gets
# the password through QEMU sendkey. Checks, in this order (the codecs run is last: after it
# no offer is left, so no window opens by itself):
#   fresh system: no Packman repo, key or package; first login of the installer's user opens
#   the window with the codecs offer and no NVIDIA text (QEMU has no NVIDIA GPU, task 4.2);
#   a user not in wheel gets no window; canceling the password prompt changes nothing; with
#   no default route the failure text names Packman's server, and the next login opens the
#   window again; "Show at login" off: no window at the next login, and the app menu entry
#   (kioclient exec, as the menu starts it) still opens it; then the codecs offer through the
#   window: codec packages from Packman, every other package keeps its vendor, GStreamer has
#   avdec_h264 on Packman's libavcodec, and openh264dec; the next login opens no window.
# Time zone (add-timezone-offer task 4.1; needs an install that wrote the marker, so run
# agama-vm-test.sh with the local installer too: LOCAL_RPMS="build-out/firstboot
# build-out/installer ..."): the first login shows the offer with Europe/Berlin; a zone set
# as root (timedatectl, America/Denver) shows no offer at the next login, and Europe/Berlin
# set back brings it back (design D2); canceling the password changes nothing; Detect lists
# the VM's country (the host's address, US), starts no root command and logs no address;
# Set America/Chicago through the window: timedatectl says it, the marker is gone, the
# session's date and a screenshot of the Plasma clock (tz-clock.png) after it; the next
# login (a new session, so the codecs checks get their password dialog) has no time zone box.
# Inputs: build-out/vm/agama-run/{disk.qcow2,vars.bin,key} (SRC=...), build-out/vm/ovmf/,
# build-out/vm/varanus-mirror/ (the installed system's Varanus repos point to it on the host).
# Needs network (Packman's FAU mirror, Tumbleweed). Takes about 30 min.
# Run from the repo root: tests/varanus-firstboot/vm-test.sh > build-out/vm/firstboot.out 2>&1
#   KEEP=1: leave the VM running at the end, for vm-nvidia-test.sh (4.2) and vm-update-test.sh (4.3).
# Logs and screenshots: build-out/vm/firstboot/. Results: docs/research/firstboot.md.
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
{
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0

SRC=${SRC:-build-out/vm/agama-run}
KEEP=${KEEP:-0}
W=build-out/vm/firstboot
PORT=${PORT:-2224}
MIRROR_PORT=${MIRROR_PORT:-8089}
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
SB=1
USERNAME=gamer
USERPW=varanustest   # agama-vm-test.sh's throwaway password
PLAIN=wplain         # a second user, not in wheel
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
# shellcheck disable=SC1091
. tests/varanus-firstboot/vm-lib.sh
for f in disk.qcow2 vars.bin key; do [ -f "$SRC/$f" ] || { echo "missing $SRC/$f (run agama-vm-test.sh first)"; exit 1; }; done
p=$(cat "$SRC/qemu.pid" 2>/dev/null); [ -n "$p" ] && [ -e "/proc/$p" ] && { echo "the VM of $SRC is still running"; exit 1; }

rm -rf "$W"; mkdir -p "$W"
qemu-img create -q -f qcow2 -b "$(realpath "$SRC/disk.qcow2")" -F qcow2 "$W/disk.qcow2"
cp "$SRC/vars.bin" "$W/vars.bin"; cp "$SRC/key" "$W/key"; chmod 600 "$W/key"
srv=""
# shellcheck disable=SC2329  # run by the EXIT trap
cleanup() {
  [ "$KEEP" = 1 ] || stop_vm
  [ -n "$srv" ] && kill "$srv" 2>/dev/null
}
trap cleanup EXIT
fb_mirror
fb_start "$OVMF/ovmf-x86_64-ms-4m-code.bin" || exit 1
echo "== booted $(g uname -r); $(g "rpm -q varanus-firstboot varanus-desktop-kde" | tr '\n' ' ')"

PACKMAN_FPR=$(sed -n '/^[0-9A-Fa-f]\{40\}/p' firstboot/vendor-repos/packman/fingerprints | head -1)
packman_key() { grep -qi "${PACKMAN_FPR: -8}" <<<"$(g "rpm -q gpg-pubkey --qf '%{VERSION}\n'")"; }

echo "== test setup"
SESSION=$(g "ls /usr/share/wayland-sessions/" | grep -m1 '^plasma.*\.desktop$')
echo "    session file: $SESSION"
g "zypper -n --no-refresh lr -u" > "$W/repos-before.txt" 2>&1
# Test tools only: AT-SPI for the window, gst-inspect-1.0 for the codec check.
g "zypper -n in python313-atspi at-spi2-core gstreamer-utils" > "$W/test-tools.log" 2>&1 \
  || { echo "can't install the test tools: $(tail -3 "$W/test-tools.log")"; exit 1; }
g "mkdir -p /etc/xdg/plasma-workspace/env && echo 'export QT_LINUX_ACCESSIBILITY_ALWAYS_ON=1' \
     > /etc/xdg/plasma-workspace/env/zz-varanus-firstboot-test.sh"
g "cat > /var/tmp/fb-a11y.py && chmod 755 /var/tmp/fb-a11y.py" < tests/varanus-firstboot/a11y.py
g "id $PLAIN >/dev/null 2>&1 || useradd -m $PLAIN && echo '$PLAIN:$USERPW' | chpasswd"
echo "    $(g "id $PLAIN")"
g "rm -f /home/$USERNAME/.config/varanus-firstboot.conf"

echo "== fresh system (media-codecs: codecs only on request)"
grep -qi packman <<<"$(g "zypper -n --no-refresh lr")" && bad "a Packman repo before any offer" || ok "no Packman repo"
packman_key && bad "Packman's key is in rpm before any offer" || ok "no Packman key in rpm"
out=$(g "rpm -qa --qf '%{NAME} %{VENDOR}\n'" | grep -i packman)
[ -z "$out" ] && ok "no Packman package" || bad "Packman packages: $(tr '\n' ' ' <<<"$out")"

echo "== login 1: $USERNAME (installer's user, in wheel)"
login "$USERNAME"
if wait_for 60 fb_window; then
  ok "the window opens at login"
  fbpng login1-window
  a11y tree > "$W/login1-tree.txt" 2>&1
  a11y texts > "$W/login1-texts.txt" 2>&1
  grep -qx 'Set up codecs' "$W/login1-texts.txt" && grep -q 'Packman' "$W/login1-texts.txt" \
    && ok "it lists the codecs offer" || bad "no codecs offer: $W/login1-texts.txt"
  grep -qi nvidia "$W/login1-texts.txt" && bad "it mentions NVIDIA with no NVIDIA GPU" \
    || ok "it doesn't mention NVIDIA (task 4.2: QEMU has no NVIDIA GPU)"
else
  bad "no window at the first login; windows: $(windows "$USERNAME" | tr '\n' ';')"; png login1-nowindow
  g "journalctl -b --no-pager" > "$W/login1-journal.log" 2>&1
fi

TZ_MARKER=/var/lib/varanus-firstboot/timezone-default
tz_sys() { g "echo zone=\$(timedatectl show -p Timezone --value) marker=\$(cat $TZ_MARKER 2>/dev/null || echo none)"; }
tz_texts() { a11y texts 'Time zone' 2>/dev/null; }
tz_has() { grep -qF -- "$1" <<<"$(tz_texts)"; }
tz_offer_shown() { tz_has "Current time zone: $1 (the installer's default)" && grep -qx Detect <<<"$(tz_texts)"; }

echo "== time zone: the offer at the first login"
echo "    system: $(tz_sys)"
[ "$(tz_sys)" = "zone=Europe/Berlin marker=Europe/Berlin" ] && ok "the install left Europe/Berlin and its marker" \
  || bad "no marker or another zone: $(tz_sys) (an install with installer 0.5.0 is needed)"
tz_texts > "$W/tz-login1.txt"
tz_offer_shown Europe/Berlin && ok "the window offers the time zone with Europe/Berlin" \
  || bad "no time zone offer: $(tr '\n' ';' < "$W/tz-login1.txt")"
v=$(a11y value 'Time zone')
[ "$v" = Europe/Berlin ] && ok "the zone list shows Europe/Berlin" || bad "the zone list shows '$v'"

echo "== time zone: a zone set as root ends the offer, the marker's zone brings it back"
a11y press Close >/dev/null 2>&1; sleep 2
g "timedatectl set-timezone America/Denver"
login "$USERNAME"
if wait_for 60 fb_window; then
  tz_texts > "$W/tz-denver.txt"
  grep -qx 'Time zone: America/Denver' "$W/tz-denver.txt" && ! grep -qx Detect "$W/tz-denver.txt" \
    && ok "zone America/Denver: no offer, the box says 'Time zone: America/Denver'" \
    || bad "zone America/Denver: $(tr '\n' ';' < "$W/tz-denver.txt")"
else
  bad "no window (the codecs offer is still left)"
fi
a11y press Close >/dev/null 2>&1; sleep 2
g "timedatectl set-timezone Europe/Berlin"
login "$USERNAME"
wait_for 60 fb_window && tz_offer_shown Europe/Berlin && ok "Europe/Berlin again: the offer is back" \
  || bad "Europe/Berlin again: $(tz_texts | tr '\n' ';')"
fbpng tz-offer

echo "== time zone: cancel, Detect, Set"
before=$(tz_sys)
a11y type 'Time zone' America/Chicago
if a11y press Set; then
  answer_polkit esc tzcancel && ok "the password dialog opens" || bad "no password dialog"
  wait_for 30 tz_has 'Authentication was canceled' && ok "the box says: $(grep -m1 'Authentication' <<<"$(tz_texts)")" \
    || bad "no cancel text in the box: $(tz_texts | tr '\n' ';')"
  [ "$(tz_sys)" = "$before" ] && ok "zone and marker unchanged ($before)" || bad "changed: $(tz_sys)"
  tz_offer_shown Europe/Berlin && ok "the offer is still there" || bad "the offer is gone after a cancel"
else
  bad "can't press Set"
fi
if a11y press Detect; then
  wait_for 60 tz_has 'Detected: ' || wait_for 5 tz_has 'Pick the zone from the list'
  st=$(tz_texts | grep -m1 -E '^(Detected: |The location is unknown|Couldn)')
  v=$(a11y value 'Time zone')
  echo "    Detect: $st; selected: $v"
  [[ $st == "Detected: United States, which has "* ]] && [[ $v == America/New_York* ]] \
    && ok "Detect: the US, America/New_York selected" || bad "Detect: '$st', selected '$v'"
  polkit_window && bad "Detect raised a password dialog" || ok "Detect started no root command"
  [ "$(tz_sys)" = "$before" ] && ok "Detect changed nothing ($before)" || bad "Detect changed: $(tz_sys)"
  a11y texts > "$W/tz-detect-texts.txt" 2>&1; fbpng tz-detect
  out=$(grep '^log: ' "$W/tz-detect-texts.txt" | grep -E '([0-9]{1,3}\.){3}[0-9]{1,3}|[0-9a-f]{1,4}:[0-9a-f]{0,4}:[0-9a-f]{1,4}')
  [ -z "$out" ] && ok "the log shows no address" || bad "an address in the log: $out"
else
  bad "can't press Detect"
fi
a11y type 'Time zone' America/Chicago
v=$(a11y value 'Time zone')
[ "$v" = America/Chicago ] && ok "America/Chicago typed in" || bad "the zone list shows '$v'"
echo "    before Set: guest date $(g "date '+%H:%M %Z'"); host Chicago $(TZ=America/Chicago date '+%H:%M %Z')"
if a11y press Set; then
  answer_polkit pw tzset || echo "    (no dialog)"
  wait_for 60 tz_has 'Done. The time zone is now America/Chicago.' && ok "the box says: Done. The time zone is now America/Chicago." \
    || bad "no done text: $(tz_texts | tr '\n' ';')"
  [ "$(tz_sys)" = "zone=America/Chicago marker=none" ] && ok "timedatectl: America/Chicago, the marker is gone" || bad "after Set: $(tz_sys)"
  tz_has 'Time zone: America/Chicago' && ! grep -qx Detect <<<"$(tz_texts)" && ok "the box says 'Time zone: America/Chicago'" \
    || bad "the box: $(tz_texts | tr '\n' ';')"
  d=$(u "$USERNAME" date +%H:%M_%Z)   # one word: u joins its arguments into a command line
  [[ $d == *_CST || $d == *_CDT ]] && ok "date in the session: $d" || bad "date in the session: $d"
  # The panel clock, a minute after the change: compare with the times above (Berlin's is 7 h ahead).
  a11y press Close >/dev/null 2>&1; sleep 60
  png tz-clock
  echo "    Plasma clock screenshot $W/tz-clock.png at Chicago $(TZ=America/Chicago date '+%H:%M'), Berlin $(TZ=Europe/Berlin date '+%H:%M')"
else
  bad "can't press Set"
fi
# A new login: the codecs checks below want a password dialog, and auth_admin_keep remembers
# the Set's password for this session.
a11y press Close >/dev/null 2>&1; sleep 2
login "$USERNAME"
if wait_for 60 fb_window; then
  ok "the next login opens the window (the codecs offer is left)"
  a11y texts 'Time zone' >/dev/null 2>&1 && bad "the time zone box is still there after Set" \
    || ok "no time zone box once the time zone is set"
else
  bad "no window at the login after Set"; png tz-nowindow
fi


echo "== cancel the password prompt"
before=$(sys_state)
if a11y press 'Set up codecs'; then
  answer_polkit esc cancel && ok "the password dialog opens" || bad "no password dialog"
  wait_for 30 status_has 'Authentication was canceled' \
    && ok "the window says: $(grep -m1 'Authentication was canceled' <<<"$(a11y texts)")" \
    || bad "no cancel text: $(a11y texts | tr '\n' ';')"
  fbpng cancel-done
  [ "$before" = "$(sys_state)" ] && ok "no repo, key or package changed" \
    || bad "the system changed: $(diff <(echo "$before") <(sys_state) | tr '\n' ';')"
  grep -qx 'Set up codecs' <<<"$(a11y texts)" && ok "the codecs offer is still listed" || bad "the offer is gone after a cancel"
else
  bad "can't press 'Set up codecs'"
fi

echo "== no network"
routes=$(g "ip route show default; ip -6 route show default | sed 's/^/-6 /'")
echo "    default routes: $(tr '\n' ';' <<<"$routes")"
g "ip route del default; ip -6 route del default 2>/dev/null; true"
if a11y press 'Set up codecs'; then
  answer_polkit pw nonet || true
  if wait_for 300 status_has "weren't set up"; then
    out=$(a11y texts | grep -m1 "weren't set up")
    echo "    $out"
    [[ $out == *"couldn't reach ftp.fau.de"* ]] && ok "the failure names the server (ftp.fau.de)" \
      || bad "the failure doesn't name ftp.fau.de: $out"
  else
    bad "no failure text: $(a11y texts | tail -5 | tr '\n' ';')"
  fi
  a11y texts > "$W/nonet-texts.txt" 2>&1; fbpng nonet-done
  grep -q packman <<<"$(g "zypper -n --no-refresh lr")" && bad "the repo the failed run added is still there" \
    || ok "the failed run removed the repo it added (a retry can take another mirror)"
else
  bad "can't press 'Set up codecs' (no network)"
fi
while read -r line; do
  [ -n "$line" ] || continue
  if [[ $line == -6\ * ]]; then g "ip -6 route add ${line#-6 }"; else g "ip route add $line"; fi
done <<<"$routes"
[ "$(g "curl -sSo /dev/null -w '%{http_code}' https://ftp.fau.de/packman/")" = 200 ] && echo "    network back" \
  || echo "    NOTE: ftp.fau.de not reachable after restoring the routes"
a11y press Close >/dev/null 2>&1; sleep 2

echo "== login 2: offered again after the failure"
login "$USERNAME"
wait_for 60 fb_window && { ok "the window opens again at the next login"; fbpng login2-window; } \
  || { bad "no window after the failed offer"; png login2-nowindow; }
a11y texts 'Time zone' >/dev/null 2>&1 && bad "login 2: a time zone box" || ok "login 2: still no time zone box"

echo "== $PLAIN (not in wheel)"
a11y press Close >/dev/null 2>&1
login "$PLAIN"
sleep 15
if fb_window "$PLAIN"; then bad "$PLAIN gets the window"; else ok "$PLAIN gets no window"; fi
echo "    autostart unit: $(autostart_ran "$PLAIN" | tr -s ' ' | tr '\n' ';')"
png plain-desktop

echo "== Show at login off"
login "$USERNAME"
wait_for 60 fb_window || bad "no window to turn off Show at login in"
a11y checked 'Show at login' && ok "Show at login is on by default" || bad "Show at login is off by default"
a11y toggle 'Show at login'; sleep 1
out=$(g "cat /home/$USERNAME/.config/varanus-firstboot.conf 2>&1")
[ "$out" = autostart=false ] && ok "turning it off writes autostart=false" || bad "the settings file: $out"
a11y press Close; sleep 2
login "$USERNAME"
sleep 15
if fb_window; then bad "the window opens with Show at login off"; fbpng showoff-window; else ok "no window at login with Show at login off"; fi
echo "    autostart unit: $(autostart_ran "$USERNAME" | tr -s ' ' | tr '\n' ';')"
launcher=$(g "command -v kioclient6 kioclient | head -1")
u "$USERNAME" "$launcher" exec /usr/share/applications/varanus-firstboot.desktop >/dev/null 2>&1
wait_for 60 fb_window && { ok "the app menu entry still opens it ($launcher exec)"; fbpng menu-window; } \
  || bad "the app menu entry opens no window"
a11y toggle 'Show at login'; sleep 1
a11y checked 'Show at login' && [ "$(g "cat /home/$USERNAME/.config/varanus-firstboot.conf")" = autostart=true ] \
  && ok "Show at login back on (autostart=true)" || bad "can't turn Show at login back on"

echo "== the codecs offer through the window"
g "rpm -qa --qf '%{NAME} %{VENDOR}\n' | sort" > "$W/vendors-before.txt"
if a11y press 'Set up codecs'; then
  answer_polkit pw codecs || echo "    (password remembered: auth_admin_keep)"
  start=$(date +%s)
  if wait_for 1800 status_has 'Done. Players you start'; then
    ok "the window says: $(a11y texts | grep -m1 '^Done. Players') ($(( $(date +%s) - start )) s)"
  else
    bad "the codecs offer didn't finish: $(a11y texts | grep -vE '^(log|text): ' | tail -3 | tr '\n' ';')"
  fi
  a11y texts > "$W/codecs-texts.txt" 2>&1; fbpng codecs-done
  n=$(grep -c '^log: ' "$W/codecs-texts.txt")
  grep -q '^log: \$ zypper ' "$W/codecs-texts.txt" && ok "the log pane shows the commands ($n lines read)" \
    || bad "no zypper command in the log pane ($n lines read)"
  grep -qiE '^log: .*(reject the key|trust the key|\[r/t/a)' "$W/codecs-texts.txt" \
    && bad "the log shows a key question" || ok "no key question in the log"
else
  bad "can't press 'Set up codecs'"
fi
g "rpm -qa --qf '%{NAME} %{VENDOR}\n' | sort" > "$W/vendors-after.txt"
g "cat /usr/share/varanus-firstboot/codecs" > "$W/codecs-globs.txt"
python3 -I - "$W/vendors-before.txt" "$W/vendors-after.txt" "$W/codecs-globs.txt" > "$W/vendor-diff.txt" <<'EOF'
import fnmatch, sys
def load(p):
    d = {}
    for ln in open(p):
        name, _, vendor = ln.rstrip("\n").partition(" ")
        d[name] = vendor
    return d
before, after = load(sys.argv[1]), load(sys.argv[2])
globs = [g.strip() for g in open(sys.argv[3]) if g.strip() and not g.startswith("#")]
codec = lambda n: any(fnmatch.fnmatchcase(n, g) for g in globs)
pm = lambda v: "packman" in v.lower()
for n in sorted(before):
    if codec(n):
        print(("codec-ok " if pm(after.get(n, "")) else "codec-notpm ") + n + " | " + after.get(n, "(removed)"))
    elif after.get(n) != before[n]:
        print(f"other-changed {n} | {before[n]} -> {after.get(n, '(removed)')}")
for n in sorted(set(after) - set(before)):
    print(f"new {n} | {after[n]}")
EOF
n_ok=$(grep -c '^codec-ok' "$W/vendor-diff.txt"); n_not=$(grep -c '^codec-notpm' "$W/vendor-diff.txt")
echo "    $n_ok codec packages from Packman, $n_not not; new: $(grep -c '^new' "$W/vendor-diff.txt") (in $W/vendor-diff.txt)"
grep '^codec-notpm' "$W/vendor-diff.txt" | sed 's/^/    /'
for p in libavcodec62 vlc; do
  grep -q "^codec-ok $p " "$W/vendor-diff.txt" && ok "$p comes from Packman" || bad "$p: $(grep " $p " "$W/vendor-diff.txt")"
done
out=$(grep '^other-changed' "$W/vendor-diff.txt")
[ -z "$out" ] && ok "every other installed package keeps its vendor" || bad "other packages changed: $(tr '\n' ';' <<<"$out")"
for p in gstreamer-plugins-bad-codecs gstreamer-plugins-ugly-codecs; do
  [[ $(g "rpm -q --qf '%{VENDOR}' $p") == *[Pp]ackman* ]] && ok "$p from Packman" || bad "$p: $(g "rpm -q $p")"
done
# GStreamer's H.264 decoders and the plugin file each comes from, with that package's vendor.
g "su - $USERNAME -c 'gst-inspect-1.0'" > "$W/gst-inspect.txt" 2>&1
grep -iE '264' "$W/gst-inspect.txt" > "$W/gst-h264.txt"
: > "$W/gst-h264-decoders.txt"
while IFS=: read -r _ el _; do
  el=$(xargs <<<"$el")
  info=$(g "su - $USERNAME -c 'gst-inspect-1.0 $el'" </dev/null 2>/dev/null)   # ssh would read the loop's input
  grep -qE 'Klass.*Decoder' <<<"$info" || continue
  file=$(sed -nE 's/^\s*Filename\s+(\S+)/\1/p' <<<"$info" | head -1)
  echo "$el $file $(g "rpm -qf --qf '%{NAME} %{VENDOR}' $file" </dev/null)" >> "$W/gst-h264-decoders.txt"
done < "$W/gst-h264.txt"
sed 's/^/    decoder: /' "$W/gst-h264-decoders.txt"
# Packman's GStreamer packages have no H.264 decoder: avdec_h264 (Tumbleweed's
# gstreamer-plugins-libav) decodes through the libavcodec the codecs offer switched.
plugin=$(awk '$1 == "avdec_h264" {print $2}' "$W/gst-h264-decoders.txt")
if [ -n "$plugin" ]; then
  lib=$(g "ldd $plugin" | awk '/libavcodec/ {print $3}')
  out=$(g "rpm -qf --qf '%{NAME} %{VENDOR}' $lib")
  [[ $out == *[Pp]ackman* ]] && ok "avdec_h264 is listed and decodes with Packman's libavcodec ($lib: $out)" \
    || bad "avdec_h264's libavcodec isn't Packman's: $lib: $out"
else
  bad "no avdec_h264"
fi
grep -q '^openh264dec ' "$W/gst-h264-decoders.txt" && ok "openh264dec is listed" || bad "no openh264dec"
for el in avdec_h265 avdec_aac; do
  g "su - $USERNAME -c 'gst-inspect-1.0 $el'" >/dev/null 2>&1 && ok "$el is listed" || bad "no $el"
done
g "rpm -q mozilla-openh264" >/dev/null && ok "mozilla-openh264 installed ($(g "rpm -q --qf '%{VENDOR}' mozilla-openh264"))" \
  || bad "no mozilla-openh264"
a11y press Close >/dev/null 2>&1; sleep 2

echo "== login 4: everything set up"
login "$USERNAME"
sleep 15
if fb_window; then bad "the window opens with everything set up"; fbpng done-window; else ok "no window once the codecs are set up"; fi
echo "    autostart unit: $(autostart_ran "$USERNAME" | tr -s ' ' | tr '\n' ';')"
png done-desktop
g "journalctl -b --no-pager" > "$W/journal.log" 2>&1
autologin_off

echo "fails: $fails (logs and screenshots in $W)"
[ "$KEEP" = 1 ] && echo "VM left running: W=$W PORT=$PORT"
exit "$fails"
}
