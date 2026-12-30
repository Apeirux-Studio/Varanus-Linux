#!/bin/bash
# SPDX-License-Identifier: MIT
# Where Brave looks for system-wide native messaging hosts, seen by running it: a test
# extension calls connectNative("org.kde.plasma.browser_integration") in headless Brave under
# strace, with Tumbleweed's plasma6-browser-integration installed. Brave reads Google Chrome's
# directory, not Chromium's, and Plasma ships its host file there. docs/research/brave.md.
# Needs network. Run from the repo root:
#   docker run --rm --security-opt label=disable -v "$PWD/tests/brave:/t:ro" opensuse/tumbleweed bash /t/native-messaging-test.sh
set -uo pipefail
fail=0
# shellcheck disable=SC2329  # called through check
not_found() { test -s "$2" && ! grep -q "$1" "$2"; }
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
HOST=org.kde.plasma.browser_integration
CHROME_DIR=/etc/opt/chrome/native-messaging-hosts
CHROMIUM_DIR=/etc/chromium/native-messaging-hosts
# Plasma Integration's ID in the Chrome Web Store, where Brave installs extensions from.
EXT_ID=cimiefiiaegbelhefglklhhakcgmhkai

zlog=$(mktemp)
{ zypper -n --gpg-auto-import-keys addrepo \
    https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo &&
  zypper -n --gpg-auto-import-keys refresh &&
  zypper -n install brave-browser plasma6-browser-integration strace; } >"$zlog" 2>&1 ||
  { echo "== zypper failed:"; tail -15 "$zlog"; }
check "brave-browser installed" rpm -q brave-browser
check "plasma6-browser-integration installed" rpm -q plasma6-browser-integration
echo "  $(rpm -q brave-browser plasma6-browser-integration | tr '\n' ' ')"
check "Plasma ships its host file in Chrome's directory" test -f "$CHROME_DIR/$HOST.json"
sed 's/^/  /' "$CHROME_DIR/$HOST.json"
check "the file allows the Web Store's Plasma Integration" grep -q "chrome-extension://$EXT_ID/" "$CHROME_DIR/$HOST.json"
check "and starts a host that is installed" test -x "$(grep -oE '"path": *"[^"]+"' "$CHROME_DIR/$HOST.json" | cut -d'"' -f4)"

# A minimal MV3 extension whose service worker asks for Plasma's host at once.
ext=$(mktemp -d)
cat >"$ext/manifest.json" <<'EOF'
{"manifest_version": 3, "name": "nm-probe", "version": "1",
 "permissions": ["nativeMessaging"], "background": {"service_worker": "bg.js"}}
EOF
cat >"$ext/bg.js" <<EOF
const p = chrome.runtime.connectNative("$HOST");
p.onDisconnect.addListener(() => console.log("nm-probe: " + chrome.runtime.lastError?.message));
EOF

log=$(mktemp)
timeout 40 strace -f -qq -e trace=openat,newfstatat,stat,access,readlink -o "$log.strace" \
  /usr/bin/brave-browser-stable --headless=new --no-sandbox --disable-gpu --no-first-run \
  --user-data-dir="$(mktemp -d)" --enable-logging=stderr --v=1 \
  --disable-features=DisableLoadExtensionCommandLineSwitch \
  --load-extension="$ext" about:blank >"$log" 2>&1
echo "== Brave's log about the host"
grep -iE "native messaging|$HOST" "$log" | sed 's/^/  /' | head -10
echo "== host paths Brave touched (strace)"
grep -oE '"[^"]*native-messaging-hosts[^"]*"' "$log.strace" | sort | uniq -c | sed 's/^/  /'

check "Brave opened the host file in $CHROME_DIR" grep -q "\"$CHROME_DIR/$HOST.json\"" "$log.strace"
check "Brave didn't look in $CHROMIUM_DIR" not_found "$CHROMIUM_DIR" "$log.strace"
check "Brave's log: manifest found in $CHROME_DIR" grep -q "Found manifest for native messaging host $HOST at $CHROME_DIR/$HOST.json" "$log"
# The probe's own ID isn't in allowed_origins, so Brave refuses it after finding the file.
check "and refused only the probe's ID" grep -q "native messaging host is forbidden" "$log"
exit $fail
