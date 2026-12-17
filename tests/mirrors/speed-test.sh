#!/bin/bash
# SPDX-License-Identifier: MIT
# Download speed from Tumbleweed mirrors, as this machine sees them (docs/research/mirrors.md).
# Fetches the same large file (the current Tumbleweed DVD ISO) from each mirror for SECS
# seconds, ROUNDS times, and prints the average speed, the address used and where the
# request ended up after redirects (download.opensuse.org and cdn.opensuse.org are
# MirrorCache: they redirect each file to a mirror of their choice).
# Run on an idle line (no VM installs running):  tests/mirrors/speed-test.sh
#   SECS=20 ROUNDS=2 by default; IPV=4 or IPV=6 forces curl's address family.
#   Extra mirror base URLs can be given as arguments.
set -uo pipefail
SECS=${SECS:-20}
ROUNDS=${ROUNDS:-2}
IPV=${IPV:-}
famflag=(); [ -n "$IPV" ] && famflag=("-$IPV")

iso=$(curl -s -o /dev/null -w '%{redirect_url}' \
  https://download.opensuse.org/tumbleweed/iso/openSUSE-Tumbleweed-DVD-x86_64-Current.iso)
path=${iso#https://download.opensuse.org/}
[ -n "$path" ] && [ "$path" != "$iso" ] || { echo "could not find the current ISO"; exit 1; }
echo "file: /$path"
echo "date: $(date -u +%Y-%m-%dT%H:%MZ)  seconds: $SECS  rounds: $ROUNDS  family: ${IPV:-any}"
echo "host IPv6: global addresses $(ip -6 addr show scope global 2>/dev/null | grep -c inet6)," \
  "default route $(ip -6 route show default 2>/dev/null | grep -c .)"

mirrors=(
  https://download.opensuse.org          # MirrorCache, picks a mirror
  https://cdn.opensuse.org               # MirrorCache behind a CDN name
  https://mirror.umd.edu/opensuse        # US, MirrorCache's pick on 2026-12-16
  http://mirror.siena.edu/opensuse       # US, in MirrorCache's list
  https://mirror.us.leaseweb.net/opensuse
  https://mirrors.nxthost.com/opensuse
  https://ftp.fau.de/opensuse            # Germany, the VM tests' TW_MIRROR
  "$@"
)
printf '%-42s %9s  %-16s %s\n' mirror 'MB/s' address 'ended at'
for m in "${mirrors[@]}"; do
  for _ in $(seq "$ROUNDS"); do
    # curl exits 28 when --max-time cuts the download short; the speed is still the average.
    out=$(curl "${famflag[@]}" -sL -o /dev/null --connect-timeout 10 --max-time "$SECS" \
      -w '%{http_code} %{speed_download} %{remote_ip} %{url_effective}' "$m/$path")
    read -r code bps ip url <<<"$out"
    host=${url#*://}; host=${host%%/*}
    printf '%-42s %9s  %-16s %s (HTTP %s)\n' "${m#*://}" \
      "$(awk -v b="${bps:-0}" 'BEGIN { printf "%.2f", b / 1e6 }')" "${ip:--}" "${host:--}" "${code:-?}"
  done
done
