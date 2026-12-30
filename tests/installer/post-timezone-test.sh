#!/bin/bash
# SPDX-License-Identifier: MIT
# Post script step 1b (openspec change add-timezone-offer, design.md D1, task 2.2): with no
# time zone picked in Agama, the marker /var/lib/varanus-firstboot/timezone-default holds the
# zone the target's /etc/localtime links to, or Europe/Berlin; a picked zone writes none.
# The whole post script runs against scratch targets at /mnt in a throwaway container, with a
# stub agama whose `config show` prints /tmp/agama-config.json; the other steps find no target
# system and only log failures. Run under umask 077, so the modes are the script's own.
# Cases, each on a fresh /mnt:
#   default    no l10n, link ../usr/share/zoneinfo/Europe/Berlin (as Agama leaves it): marker Europe/Berlin
#   other      no l10n, link to America/Chicago: the marker names the link's zone, not a constant
#   absolute   no l10n, an absolute link /usr/share/zoneinfo/Asia/Tokyo: marker Asia/Tokyo
#   nolink     no l10n, no /etc/localtime: marker Europe/Berlin, logged as the fallback
#   badlink    no l10n, a link outside zoneinfo/: marker Europe/Berlin, logged as the fallback
#   nul10n     l10n present without timezone ({"l10n":{"locale":...}}): as not picked
#   picked     l10n.timezone Europe/Berlin (the default, picked): no marker, no directory
#   pickedus   l10n.timezone America/Chicago: no marker
# Each case checks the RESULT timezone line, and for a marker: one line, mode 0644, its
# directory 0755.
# Run from the repo root after tools/local-build installer:
#   docker run --rm --security-opt label=disable -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/installer:/t:ro" \
#     opensuse/tumbleweed bash /t/post-timezone-test.sh
# shellcheck disable=SC2015  # `test && ok || bad`: ok only echoes, so bad runs only on a failed test
set -uo pipefail

post=/usr/libexec/varanus-installer/varanus-post.sh
log=/var/log/varanus-post.log
marker=/mnt/var/lib/varanus-firstboot/timezone-default
pass=0 fail=0
ok() { echo "PASS: $*"; pass=$((pass + 1)); }
bad() { echo "FAIL: $*"; fail=$((fail + 1)); }

zypper -n -q in --no-recommends jq util-linux findutils >/dev/null && command -v find >/dev/null || { echo "FAIL: tools"; exit 1; }
rpm -i --nodeps /rpms/installer/varanus-installer-*.noarch.rpm || { echo "FAIL: install"; exit 1; }
mkdir -p /usr/local/bin
cat >/usr/local/bin/agama <<'EOF'
#!/bin/bash
case "$1 $2" in
  "config show") cat /tmp/agama-config.json ;;
  *) exit 1 ;;
esac
EOF
chmod 0755 /usr/local/bin/agama
export PATH=/usr/local/bin:$PATH
umask 077

# $1 case, $2 config JSON, $3 link target ("" for none). Runs the post script on a fresh /mnt.
run() {
  find /mnt -mindepth 1 -delete; rm -f "$log"
  mkdir -p /mnt/etc
  printf '%s\n' "$2" >/tmp/agama-config.json
  [ -n "$3" ] && ln -s "$3" /mnt/etc/localtime
  bash "$post"; rc=$?
  [ "$rc" = 0 ] && ok "$1: exit 0" || bad "$1: exit $rc"
  result=$(grep '^RESULT timezone' "$log")
  echo "-- $1: ${result:-no RESULT timezone line}"
}
# $1 case, $2 zone, $3 text the RESULT line must hold
has_marker() {
  local mode dmode
  if [ -f "$marker" ]; then
    [ "$(cat "$marker")" = "$2" ] && [ "$(wc -l <"$marker")" = 1 ] && ok "$1: marker is $2, one line" \
      || bad "$1: marker holds: $(head -c 200 "$marker" | tr '\n' '|')"
    mode=$(stat -c %a "$marker") dmode=$(stat -c %a "${marker%/*}")
    [ "$mode" = 644 ] && ok "$1: marker mode 0644" || bad "$1: marker mode $mode"
    [ "$dmode" = 755 ] && ok "$1: directory mode 0755" || bad "$1: directory mode $dmode"
  else
    bad "$1: no marker"
  fi
  grep -qF "$3" <<<"$result" && ok "$1: log says \"$3\"" || bad "$1: log: $result"
}
# $1 case, $2 picked zone
no_marker() {
  [ -e "$marker" ] && bad "$1: marker written: $(cat "$marker")" || ok "$1: no marker"
  [ -e "${marker%/*}" ] && bad "$1: marker directory created" || ok "$1: no marker directory"
  [ "$result" = "RESULT timezone picked: $2, no marker" ] && ok "$1: log names the pick" || bad "$1: log: $result"
}

rel=../usr/share/zoneinfo
echo "== default"; run default '{}' "$rel/Europe/Berlin"
has_marker default Europe/Berlin "marker Europe/Berlin (from /mnt/etc/localtime)"
echo "== other"; run other '{}' "$rel/America/Chicago"
has_marker other America/Chicago "marker America/Chicago (from /mnt/etc/localtime)"
echo "== absolute"; run absolute '{}' /usr/share/zoneinfo/Asia/Tokyo
has_marker absolute Asia/Tokyo "marker Asia/Tokyo (from /mnt/etc/localtime)"
echo "== nolink"; run nolink '{}' ""
has_marker nolink Europe/Berlin "marker Europe/Berlin (fallback, link: none)"
echo "== badlink"; run badlink '{}' /nowhere/UTC
has_marker badlink Europe/Berlin "marker Europe/Berlin (fallback, link: /nowhere/UTC)"
echo "== nul10n"; run nul10n '{"l10n":{"locale":"en_US.UTF-8"}}' "$rel/Europe/Berlin"
has_marker nul10n Europe/Berlin "marker Europe/Berlin (from /mnt/etc/localtime)"
echo "== picked"; run picked '{"l10n":{"timezone":"Europe/Berlin"}}' "$rel/Europe/Berlin"
no_marker picked Europe/Berlin
echo "== pickedus"; run pickedus '{"l10n":{"timezone":"America/Chicago"}}' "$rel/America/Chicago"
no_marker pickedus America/Chicago

echo "pass: $pass fail: $fail"
[ "$fail" = 0 ]
