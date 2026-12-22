#!/bin/bash
# SPDX-License-Identifier: MIT
# How should the first-boot helper move codecs to Packman Essentials, and do they stay there?
# Run: docker run --rm -v "$PWD/tests/packman:/t:ro" opensuse/tumbleweed bash /t/test.sh
# Results: docs/research/packman.md
set -u
PM=https://ftp.fau.de/packman/suse/openSUSE_Tumbleweed/Essentials/
PIN=F8875B880D518B6B8C530D1345A1D0671ABD1AFB
# Packages of a Varanus KDE install (ISO Build6.1 install journal) that Packman Essentials
# also has, plus python313-docutils as a non-codec bystander.
OVERLAP="libavcodec62 libavcodec62-32bit libavfilter11 libavfilter11-32bit libavformat62
libavformat62-32bit libavutil60 libavutil60-32bit libfdk-aac2 libfdk-aac2-32bit libheif1
libheif-dav1d libheif-ffmpeg libswresample6 libswresample6-32bit libswscale9 libswscale9-32bit
libvlc5 libvlccore9 vlc vlc-noX vlc-plugins-desktop vlc-qt"
BYSTANDER=python313-docutils

# Varanus' setting (the image's own no-recommends drop-in is the same thing).
printf '[main]\nsolver.onlyRequires = true\n' > /etc/zypp/zypp.conf.d/50-varanus.conf
zypper -n -q refresh >/dev/null 2>&1
zypper -n -q in gawk gpg2 >/dev/null 2>&1
# shellcheck disable=SC2086
zypper -n -q in $OVERLAP $BYSTANDER >/dev/null 2>&1 || echo "!! base install failed"
# shellcheck disable=SC2086
echo "== installed from Tumbleweed: $(rpm -q --qf '%{VENDOR}\n' $OVERLAP $BYSTANDER | sort | uniq -c | tr -s ' ')"

# Pinned key: import only if the repo's published key has the pinned fingerprint.
curl -sSfL -o /tmp/pm.key "${PM}repodata/repomd.xml.key"
got=$(gpg --show-keys --with-colons /tmp/pm.key | awk -F: '/^fpr/{print $10; exit}')
echo "== Packman key ${got} (pin ${PIN}): $([ "$got" = "$PIN" ] && echo match || echo MISMATCH)"
[ "$got" = "$PIN" ] && rpm --import /tmp/pm.key
zypper -n -q ar -f -p 90 "$PM" packman >/dev/null
zypper -n -q refresh packman >/dev/null 2>&1 || echo "!! packman refresh failed"

# Names in a zypper result block whose header matches $1.
block() { awk -v h="$1" '$0 ~ h {f=1; next} /^$/ {f=0} f' | tr -s ' \n' ' '; }
show() {  # show <case> <zypper args...>
  local out; out=$("${@:2}" 2>&1)
  echo "[$1]"
  echo "   vendor change: $(block 'change vendor' <<<"$out")"
  echo "   new:           $(block 'NEW package' <<<"$out")"
  echo "   removed:       $(block 'REMOVED' <<<"$out")"
  echo "   $(grep -E '^[0-9]+ packages? to' <<<"$out" | head -1)"
  grep -q 'Problem:' <<<"$out" && grep -A6 'Problem:' <<<"$out" | sed 's/^/   PROBLEM /'
  return 0
}
# shellcheck disable=SC2086
vendors() { echo "   vendors now: $(rpm -q --qf '%{NAME}=%{VENDOR}\n' $OVERLAP $BYSTANDER | sed 's/=http.*packman.*/=Packman/' | awk -F= '{print $2}' | sort | uniq -c | tr -s ' ')"; }

echo "== dry runs with Packman Essentials at priority 90, nothing switched yet:"
show "a: zypper dup"                                 zypper -n dup -D
show "a2: zypper dup --allow-vendor-change"          zypper -n dup -D --allow-vendor-change
show "b: zypper dup --from packman --allow-vendor-change" zypper -n dup -D --from packman --allow-vendor-change
# shellcheck disable=SC2086
show "c: zypper in --from packman <overlap>"         zypper -n in -D --from packman $OVERLAP
show "d: zypper in ffmpeg-8 (new pkg, both repos)"   zypper -n in -D ffmpeg-8
show "d2: zypper in --from packman ffmpeg-8"         zypper -n in -D --from packman ffmpeg-8

echo "== switch for real with (b), then later updates:"
zypper -n -q dup --from packman --allow-vendor-change >/dev/null 2>&1 || echo "!! switch failed"
vendors
show "e: plain zypper dup after switch"              zypper -n dup -D
show "f: zypper dup --allow-vendor-change after"     zypper -n dup -D --allow-vendor-change
show "g: zypper up after switch"                     zypper -n up -D
echo "== Packman at priority 99 (same as Tumbleweed) after the switch:"
zypper -n -q mr -p 99 packman >/dev/null
show "h: plain zypper dup, priority 99"              zypper -n dup -D
show "i: zypper dup --allow-vendor-change, prio 99"  zypper -n dup -D --allow-vendor-change
echo "== rpmkey-packman in Essentials? $(zypper -n -q se -x rpmkey-packman >/dev/null 2>&1 && echo yes || echo no)"
