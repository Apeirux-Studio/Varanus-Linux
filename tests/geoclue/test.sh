#!/bin/bash
# SPDX-License-Identifier: MIT
# Experiment: can a geoclue2 drop-in turn every location source off, and can a user's
# drop-in turn them back on? (decisions.md "Location service off by default",
# docs/research/geoclue.md). Runs geoclue on a private system bus in a throwaway
# Tumbleweed container, as its own user, and asks for a location with the where-am-i demo
# (authorized by the demo agent, as on Plasma).
#   docker run --rm --security-opt label=disable -v "$PWD/tests/geoclue:/t:ro" opensuse/tumbleweed bash /t/test.sh
# Per case it prints the sources geoclue reports enabled, whether it contacted beaconDB
# (the network lookup service in Tumbleweed's build), and whether where-am-i got a location.
set -uo pipefail
zypper -n -q in geoclue2 dbus-1-daemon >/dev/null 2>&1 || { echo "install failed"; exit 1; }
echo "geoclue2: $(rpm -q geoclue2)"
echo "paths in /usr/libexec/geoclue: $(grep -aoE '/etc/geoclue[[:print:]]*|/usr/(etc|share|lib)/geoclue[[:print:]]*' /usr/libexec/geoclue | sort -u | xargs)"
mkdir -p /run/dbus
dbus-daemon --system --fork

# The file varanus-settings ships (settings/ in the repo is the source of truth once it exists).
VARANUS='[network-nmea]
enable=false
[3g]
enable=false
[cdma]
enable=false
[modem-gps]
enable=false
[wifi]
enable=false
[ip]
enable=false'
USER_ON='[wifi]
enable=true
[ip]
enable=true'

# case <name>: geoclue with whatever is in /etc/geoclue/conf.d/ now.
case_() {
  local log=/tmp/$1.log out=/tmp/$1.out pid
  G_MESSAGES_DEBUG=all setpriv --reuid=srvGeoClue --regid=srvGeoClue --clear-groups \
    /usr/libexec/geoclue >"$log" 2>&1 &
  pid=$!
  sleep 2
  # where-am-i waits for an agent of the user to authorize it; on Plasma that is the demo
  # agent, which Tumbleweed's geoclue2 autostarts in every desktop but GNOME.
  timeout 25 dbus-run-session -- bash -c '/usr/libexec/geoclue-2.0/demos/agent & sleep 2
    timeout 20 /usr/libexec/geoclue-2.0/demos/where-am-i -t 12' >"$out" 2>&1
  kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
  local on loaded loc net
  on=$(sed -n 's/.*Geoclue-DEBUG: [0-9:.]*: \(.*\) source: enabled/\1/p' "$log" | xargs)
  loaded=$(sed -n 's/.*Loading config: //p' "$log" | xargs)
  net=$(grep -c 'lookup.*api\.beacondb\.net' "$log")
  grep -q '^Latitude:' "$out" && loc="yes ($(grep -m1 '^Accuracy:' "$out" | xargs))" || loc="no"
  echo "[$1] config: $loaded"
  echo "[$1] enabled sources: ${on:-none}"
  echo "[$1] beaconDB lookups: $net; where-am-i location: $loc"
}

rm -f /etc/geoclue/conf.d/*.conf /etc/geolocation
case_ stock

printf '%s\n' "$VARANUS" > /etc/geoclue/conf.d/20-varanus-location.conf
case_ varanus

printf '%s\n' "$USER_ON" > /etc/geoclue/conf.d/90-location.conf
case_ varanus+user-90

rm /etc/geoclue/conf.d/90-location.conf
printf '%s\n' "$USER_ON" > /etc/geoclue/conf.d/10-location.conf
case_ varanus+user-10

rm /etc/geoclue/conf.d/10-location.conf
# The static source stays on: it reads only /etc/geolocation, which the user writes.
printf '48.8566\n2.3522\n35\n1000\n' > /etc/geolocation
case_ varanus+geolocation-file
