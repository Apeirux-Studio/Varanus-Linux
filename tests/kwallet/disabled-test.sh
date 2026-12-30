#!/bin/bash
# SPDX-License-Identifier: MIT
# Experiment: can a vendor kwalletrc turn KWallet off by default, from which directory is it
# read, which of its two switches matter, does a user's own setting still win, and what do
# apps that use the Secret Service then see?
# Run from the repo root:
#   docker run --rm --security-opt label=disable -v "$PWD/tests/kwallet:/t:ro" opensuse/tumbleweed bash /t/disabled-test.sh
# Results: docs/research/kwallet.md
set -uo pipefail
zypper -n -q ref >/dev/null
zypper -n -q in --no-recommends kwalletd6 kwalletmanager pam_kwallet6 plasma6-nm \
  dbus-1-daemon systemd util-linux libsecret-tools binutils >/dev/null 2>&1
rpm -q kwalletd6 pam_kwallet6 plasma6-nm kwalletmanager binutils
useradd -m gamer; chmod 711 /home/gamer

echo "== settings schema"
grep -vE '^ *$|<\?xml|xmlns|xsi:' /usr/share/config.kcfg/kwalletsettings.kcfg
echo "== who sets XDG_CONFIG_DIRS"
grep -rnsI XDG_CONFIG_DIRS /etc/profile.d /usr/etc/profile.d /etc/X11 /usr/etc/X11 \
  /usr/lib/sddm /usr/lib/environment.d | head
echo "D-Bus service files:"; grep -H . /usr/share/dbus-1/services/org.kde.{kwalletd6,secretservicecompat}.service

# session <XDG_CONFIG_DIRS or empty> <script>: run a script in a fresh session of the user.
session() {
  local dirs=$1 run; run=$(mktemp -d); chown gamer "$run"; chmod 755 "$run"
  runuser -u gamer -- env -i HOME=/home/gamer PATH=/usr/bin QT_QPA_PLATFORM=offscreen \
    XDG_RUNTIME_DIR="$run" ${dirs:+XDG_CONFIG_DIRS="$dirs"} dbus-run-session -- bash -c "$2" 2>/dev/null
  pkill -u gamer; sleep 1
}
# shellcheck disable=SC2016  # expanded by the inner shell
SEEN='echo "   kwalletd6 isEnabled: $(timeout 20 busctl --user call org.kde.kwalletd6 /modules/kwalletd6 org.kde.KWallet isEnabled 2>&1 | head -1)"
  echo "   secret-tool lookup: $(timeout 10 secret-tool lookup k v 2>&1 | tail -1)"
  echo "   daemons running: $(ps -u gamer -o comm= | grep -E "kwalletd|ksecretd" | sort -u | tr "\n" " ")"'
# ksecretd started by hand, as pam_kwallet does before the session (no D-Bus activation).
# shellcheck disable=SC2016
DIRECT='ksecretd >/dev/null 2>&1 & p=$!; sleep 4
  if kill -0 $p 2>/dev/null; then echo "   ksecretd started directly: stays running"; else wait $p; echo "   ksecretd started directly: exits, rc=$?"; fi
  echo "   owns org.freedesktop.secrets: $(busctl --user list --no-legend | grep -c "^org.freedesktop.secrets .*ksecretd")"'
probe() { echo "-- $1"; session "$2" "$SEEN"; session "$2" "$DIRECT"; }

wallet=$'[Wallet]\nEnabled=false\n'
both=$'[Wallet]\nEnabled=false\n\n[KSecretD]\nEnabled=false\n'
conf() { mkdir -p "$(dirname "$1")"; printf '%s' "$2" > "$1"; }
login_dirs=$(bash -lc 'echo "$XDG_CONFIG_DIRS"')

probe "no vendor file" ""
conf /etc/xdg/kwalletrc "$wallet"
probe "/etc/xdg: [Wallet] off; XDG_CONFIG_DIRS unset" ""
conf /home/gamer/.config/kwalletrc $'[Wallet]\nEnabled=true\n'
chown -R gamer /home/gamer/.config
probe "same, the user's ~/.config/kwalletrc turns [Wallet] on" ""
rm -f /home/gamer/.config/kwalletrc
conf /etc/xdg/kwalletrc "$both"
probe "/etc/xdg: [Wallet] and [KSecretD] off; XDG_CONFIG_DIRS unset" ""
probe "/etc/xdg: [Wallet] and [KSecretD] off; XDG_CONFIG_DIRS=$login_dirs" "$login_dirs"
conf /home/gamer/.config/kwalletrc $'[Wallet]\nEnabled=true\n\n[KSecretD]\nEnabled=true\n'
chown -R gamer /home/gamer/.config
probe "same, the user's ~/.config/kwalletrc turns both on" ""
conf /home/gamer/.config/kwalletrc $'[Wallet]\nEnabled=true\n'
probe "same, the user's ~/.config/kwalletrc turns only [Wallet] on" ""
rm -f /home/gamer/.config/kwalletrc /etc/xdg/kwalletrc
conf /usr/etc/xdg/kwalletrc "$both"
probe "/usr/etc/xdg: both off; XDG_CONFIG_DIRS unset" ""
probe "/usr/etc/xdg: both off; XDG_CONFIG_DIRS=$login_dirs" "$login_dirs"

echo "== which programs ask Wallet::isEnabled"
for p in plasma6-nm kwalletmanager; do
  rpm -ql "$p" | while read -r f; do
    [ -f "$f" ] && grep -q '_ZN7KWallet6Wallet9isEnabledEv' "$f" && echo "   $p: $f"
  done
done
echo "== the settings page (which groups it writes)"
rpm -ql kwalletmanager | grep -E 'kcm|\.desktop$'
for f in $(rpm -ql kwalletmanager | grep -E 'kcm.*\.so$'); do strings -el "$f"; strings "$f"; done \
  | grep -iE 'ksecretd|^Enabled|kcfg_' | sort -u
exit 0
