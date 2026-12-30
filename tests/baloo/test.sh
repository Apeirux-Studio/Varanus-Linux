#!/bin/bash
# SPDX-License-Identifier: MIT
# Where KF6 Baloo reads a vendor baloofilerc, and which game folders it indexes.
# Run: docker run --rm --security-opt label=disable -v "$PWD/tests/baloo:/t:ro" \
#        -v "$PWD/desktop-kde/baloofilerc:/vendor/baloofilerc:ro" opensuse/tumbleweed bash /t/test.sh
# (without the second -v the cases with the packaged file are skipped)
# No systemd and no Plasma session: config is read by balooctl6 (same KConfig code as
# baloo_file); the daemon runs once under dbus-run-session, not as the user service.
set -uo pipefail
zypper -n -q in kf6-baloo-file kf6-baloo-tools dbus-1-daemon >/dev/null 2>&1
rpm -q kf6-baloo-file kf6-baloo-tools
echo "== XDG_CONFIG_DIRS set by the login profile:"
grep -rh 'XDG_CONFIG_DIRS' /etc/profile.d /usr/etc/profile.d 2>/dev/null | sed 's/^/   /' | head -5
LOGIN_DIRS=$(bash -lc 'echo "$XDG_CONFIG_DIRS"'); echo "   login shell value: '${LOGIN_DIRS}'"

export QT_QPA_PLATFORM=offscreen XDG_RUNTIME_DIR=/run/user/0
mkdir -p "$XDG_RUNTIME_DIR"; chmod 700 "$XDG_RUNTIME_DIR"
H=$HOME
for d in Games/Heroic/Witcher Games/lutris/foo .local/share/Steam/steamapps/common/Game \
         .steam/steam .local/share/bottles/bottles/b1/drive_c .var/app/com.valvesoftware.Steam \
         Documents; do mkdir -p "$H/$d"; done
echo "zebrafish quokka" > "$H/Documents/note.txt"
for f in Games/Heroic/Witcher/data.txt Games/lutris/foo/data.txt \
         .local/share/Steam/steamapps/common/Game/data.txt .steam/steam/data.txt \
         .local/share/bottles/bottles/b1/drive_c/data.txt .var/app/com.valvesoftware.Steam/data.txt; do
  echo "pelican" > "$H/$f"; done

cfg() { for k in excludeFolders contentIndexing hidden; do
          printf '   %-16s %s\n' "$k:" "$(balooctl6 config list "$k" 2>&1 | tr '\n' ' ')"; done; }

# shellcheck disable=SC2016  # $HOME is for KConfig to expand, not the shell
VENDOR='[General]
exclude folders[$e]=$HOME/Games/
only basic indexing=true
'
reset() { rm -f /etc/xdg/baloofilerc /usr/etc/xdg/baloofilerc "$H/.config/baloofilerc"; unset XDG_CONFIG_DIRS; }

echo "== [baseline] no vendor file"; reset; cfg
echo "== [usr-etc, XDG_CONFIG_DIRS unset] /usr/etc/xdg/baloofilerc"
reset; mkdir -p /usr/etc/xdg; printf '%s' "$VENDOR" > /usr/etc/xdg/baloofilerc; cfg
echo "== [usr-etc, XDG_CONFIG_DIRS=/etc/xdg:/usr/etc/xdg] (as in the Plasma session)"
export XDG_CONFIG_DIRS=/etc/xdg:/usr/local/etc/xdg:/usr/etc/xdg; cfg
echo "== [etc, XDG_CONFIG_DIRS unset] /etc/xdg/baloofilerc"
reset; printf '%s' "$VENDOR" > /etc/xdg/baloofilerc; cfg
echo "== [no \$e flag] exclude folders=\$HOME/Games/ in /etc/xdg"
reset
# shellcheck disable=SC2016
printf '[General]\nexclude folders=$HOME/Games/\n' > /etc/xdg/baloofilerc; cfg

echo "== [user adds a folder] vendor in /usr/etc/xdg, balooctl6 config add excludeFolders ~/Music"
reset; export XDG_CONFIG_DIRS=/etc/xdg:/usr/local/etc/xdg:/usr/etc/xdg
printf '%s' "$VENDOR" > /usr/etc/xdg/baloofilerc; mkdir -p "$H/Music"
balooctl6 config add excludeFolders "$H/Music" >/dev/null 2>&1; cfg
echo "   user file:"; sed 's/^/     /' "$H/.config/baloofilerc" 2>/dev/null
echo "== [user turns content on] balooctl6 config set contentIndexing yes"
balooctl6 config set contentIndexing yes >/dev/null 2>&1; cfg
echo "   user file:"; sed 's/^/     /' "$H/.config/baloofilerc" 2>/dev/null

# Reads the index while baloo_file still runs (searches after it stops found no content).
# shellcheck disable=SC2016  # runs in the inner shell
RUN='
  /usr/libexec/kf6/baloo_file >/dev/null 2>&1 & sleep 60
  balooctl6 status 2>&1 | sed -n "3,4s/^/   /p"
  printf "   [plain text terms of note.txt] -> %s\n" "$(balooshow6 -x "$HOME/Documents/note.txt" 2>&1 | sed -n "s/^Plain Text Terms: //p")"
  printf "   [search content word zebrafish] -> %s\n" "$(baloosearch6 zebrafish 2>&1 | grep -v Elapsed | tr "\n" " ")"
  printf "   [search file name note]         -> %s\n" "$(baloosearch6 note 2>&1 | grep -v Elapsed | tr "\n" " ")"
  printf "   [search game file data]         -> %s\n" "$(baloosearch6 data 2>&1 | grep -v Elapsed | tr "\n" " ")"
  [ -f "$HOME/Documents/new.txt" ] && printf "   [plain text terms of new.txt]  -> %s\n" "$(balooshow6 -x "$HOME/Documents/new.txt" 2>&1 | sed -n "s/^Plain Text Terms: //p")"
  kill %1 2>/dev/null; wait
  echo "   user file after the run:"; sed "s/^/     /" "$HOME/.config/baloofilerc" 2>/dev/null || echo "     (none)"
'
for i in $(seq 1 20); do echo "zebrafish quokka line $i"; done > "$H/Documents/note.txt"
echo "== [daemon] vendor in /usr/etc/xdg (session XDG_CONFIG_DIRS), fresh user, baloo_file runs 60 s"
reset; rm -rf "$H/.local/share/baloo"; export XDG_CONFIG_DIRS=/etc/xdg:/usr/local/etc/xdg:/usr/etc/xdg
printf '%s' "$VENDOR" > /usr/etc/xdg/baloofilerc
dbus-run-session -- bash -c "$RUN" 2>/dev/null
echo "== [daemon, baseline] no vendor file, fresh user, baloo_file runs 60 s"
reset; rm -rf "$H/.local/share/baloo"
dbus-run-session -- bash -c "$RUN" 2>/dev/null

P=/vendor/baloofilerc
if [ ! -f "$P" ]; then echo "== packaged file not mounted: skipped the rest"; exit 0; fi
echo "== [packaged file] $P in /usr/etc/xdg, most listed folders don't exist"
reset; export XDG_CONFIG_DIRS=/etc/xdg:/usr/local/etc/xdg:/usr/etc/xdg
cp "$P" /usr/etc/xdg/baloofilerc; cfg
echo "   balooctl6 stderr: '$(balooctl6 config list excludeFolders 2>&1 >/dev/null)'"
echo "== [existing index] the baseline index above kept, packaged file added, new.txt created, baloo_file runs 60 s"
echo "narwhal walrus" > "$H/Documents/new.txt"
dbus-run-session -- bash -c "$RUN" 2>/dev/null
echo "== [hidden on] packaged file, fresh index, user turns on hidden folders, baloo_file runs 60 s"
rm -rf "$H/.local/share/baloo" "$H/.config/baloofilerc"
balooctl6 config set hidden yes >/dev/null 2>&1; cfg
dbus-run-session -- bash -c "$RUN" 2>/dev/null
echo "== [hidden on, no vendor file] the same with no vendor file"
rm -f /usr/etc/xdg/baloofilerc; rm -rf "$H/.local/share/baloo"
dbus-run-session -- bash -c "$RUN" 2>/dev/null
