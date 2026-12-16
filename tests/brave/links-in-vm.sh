#!/bin/bash
# SPDX-License-Identifier: MIT
# Which app opens https links on an installed Varanus KDE system with Brave, through KDE's
# opener (xdg-open) and through GLib's (gio open, as GTK apps do), with and without
# desktop-file-utils. docs/research/brave.md. Run as root in a Varanus VM, while USER is logged
# in to Plasma; it installs Brave with Brave's documented commands if missing, and leaves
# desktop-file-utils as it found it:
#   bash links-in-vm.sh USER
set -uo pipefail
U=${1:?usage: links-in-vm.sh USER}
URL=https://example.org
fail=0
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
as_user() { systemd-run --user -M "$U@" --pipe --wait -q -- "$@" </dev/null; }
braves() { pgrep -u "$U" -c -f '^/opt/brave.com/brave/brave'; }
stop_brave() { pkill -u "$U" -f '^/opt/brave.com/brave/brave'; sleep 3; }
# gio starts the app as its own child, which systemd stops with the helper unit, so count
# Brave's processes inside that unit.
gio_open() { as_user sh -c "gio open $URL; sleep 15; pgrep -c -f '^/opt/brave.com/brave/brave'"; }

if ! rpm -q brave-browser >/dev/null; then
  zypper -n --gpg-auto-import-keys addrepo \
    https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo >/dev/null 2>&1
  zypper -n --gpg-auto-import-keys refresh brave-browser >/dev/null 2>&1
  zypper -n install brave-browser >/dev/null 2>&1
fi
check "brave-browser installed" rpm -q brave-browser
had_dfu=0; rpm -q desktop-file-utils >/dev/null && had_dfu=1
echo "== desktop files that handle https:"
grep -l 'x-scheme-handler/https' /usr/share/applications/*.desktop | sed 's/^/  /'
echo "== Plasma's kde-mimeapps.list ($(rpm -qf /usr/share/applications/kde-mimeapps.list)):"
grep -E '^x-scheme-handler/https?=|^text/html=' /usr/share/applications/kde-mimeapps.list | sed 's/^/  /'
echo "  falkon installed: $(rpm -q falkon >/dev/null && echo yes || echo no)"
echo "  BrowserApplication in kdeglobals: '$(as_user kreadconfig6 --file kdeglobals --group General --key BrowserApplication)'"
echo "  user mimeapps.list: $(as_user sh -c 'ls ~/.config/mimeapps.list 2>/dev/null || echo none')"

stop_brave
as_user xdg-open "$URL"; sleep 15
n=$(braves); echo "== xdg-open (KDE's opener): $n Brave processes"
check "xdg-open $URL starts Brave" test "$n" -gt 0
stop_brave

if (( had_dfu )); then zypper -n rm desktop-file-utils >/dev/null 2>&1; fi
rm -f /usr/share/applications/mimeinfo.cache
echo "== without desktop-file-utils (no mimeinfo.cache):"
as_user gio mime x-scheme-handler/https 2>&1 | sed 's/^/  /'
n=$(gio_open); echo "  gio open: $n Brave processes"
check "gio open starts no browser without the cache" test "$n" -eq 0
stop_brave

zypper -n --no-refresh install desktop-file-utils >/dev/null 2>&1
echo "== with desktop-file-utils ($(rpm -q desktop-file-utils)):"
check "its file trigger builds mimeinfo.cache" test -f /usr/share/applications/mimeinfo.cache
as_user gio mime x-scheme-handler/https 2>&1 | head -1 | sed 's/^/  /'
check "GLib's default for https is brave-browser.desktop" \
  sh -c "systemd-run --user -M $U@ --pipe --wait -q -- gio mime x-scheme-handler/https </dev/null | head -1 | grep -q 'brave-browser.desktop'"
n=$(gio_open); echo "  gio open: $n Brave processes"
check "gio open starts Brave" test "$n" -gt 0
stop_brave

if (( ! had_dfu )); then
  zypper -n rm desktop-file-utils >/dev/null 2>&1; rm -f /usr/share/applications/mimeinfo.cache
fi
exit $fail
