#!/bin/bash
# SPDX-License-Identifier: MIT
# How should the first-boot helper move codecs to Packman Essentials, and do they stay there?
# Run: docker run --rm -v "$PWD/tests/packman:/t:ro" opensuse/tumbleweed bash /t/test.sh [MODE]
#   (no MODE)    cases a to i: ways to switch, and what later updates do
#   d3           design add-first-boot-helper D3's exact steps
#   other-alias  D3 when full Packman is already there under another alias (packman-gwdg)
#   same-alias   D3 when alias packman already exists (full Packman, as opi or the wiki set it)
# Results: docs/research/packman.md
set -u
MODE=${1:-cases}
PM=https://ftp.fau.de/packman/suse/openSUSE_Tumbleweed/Essentials/
FULL=https://ftp.gwdg.de/pub/linux/misc/packman/suse/openSUSE_Tumbleweed/
# Design D3's codecs list: name globs of the packages to switch.
CODECS=('libavcodec[0-9]*' 'libavdevice*' 'libavfilter*' 'libavformat*' 'libavutil*' 'libpostproc*'
  'libswresample*' 'libswscale*' 'ffmpeg-[0-9]*' 'libfdk-aac*' 'libheif*' 'vlc' 'vlc-*' 'libvlc*')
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
case $MODE in
  other-alias) zypper -n -q ar -f -p 90 "$FULL" packman-gwdg >/dev/null ;;
  same-alias)  zypper -n -q ar -f -p 90 "$FULL" packman >/dev/null ;;
esac
# D3 step 2: add packman unless the alias exists (then it is the user's and is kept).
if zypper -n -q lr packman >/dev/null 2>&1; then
  echo "== alias packman exists: $(zypper -n -q lr packman | awk -F': ' '/^URI/{print $2}'), kept"
else
  zypper -n -q ar -f -p 90 "$PM" packman >/dev/null
fi
zypper -n -q refresh >/dev/null 2>&1 || echo "!! refresh failed"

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

# Design D3 steps 3 to 5, for MODE d3, other-alias and same-alias.
# Installed packages that match CODECS and that repo alias packman has.
switch_list() {
  local have n g
  have=$(zypper -n -q se -r packman -t package 2>/dev/null | awk -F'|' 'NR>2 {gsub(/ /, "", $2); print $2}' | sort -u)
  while read -r n; do
    for g in "${CODECS[@]}"; do
      # shellcheck disable=SC2053  # $g is a glob on purpose
      [[ $n == $g ]] && { grep -qx -- "$n" <<<"$have" && echo "$n"; break; }
    done
  done < <(rpm -qa --qf '%{NAME}\n' | sort -u)
}
if [ "$MODE" != cases ]; then
  mapfile -t list < <(switch_list)
  echo "[$MODE step 3] ${#list[@]} installed packages to switch: ${list[*]}"
  extra=(gstreamer-plugins-bad-codecs gstreamer-plugins-ugly-codecs)
  show "$MODE step 4 dry run: zypper in --from packman <list> ${extra[*]}" \
    zypper -n in -D --from packman "${list[@]}" "${extra[@]}"
  zypper -n -q in --from packman "${list[@]}" "${extra[@]}" >/dev/null 2>&1 || echo "!! step 4 failed"
  zypper -n -q in mozilla-openh264 'libgstopenh264.so()(64bit)' gstreamer-plugins-libav >/dev/null 2>&1 \
    || echo "!! step 5 failed"
  vendors
  for p in "${extra[@]}" mozilla-openh264 "$(rpm -q --whatprovides 'libgstopenh264.so()(64bit)' --qf '%{NAME}')"; do
    echo "   $p: $(rpm -q --qf '%{VERSION}-%{RELEASE} %{VENDOR}' "$p" 2>&1)"
  done
  echo "   changed vendor: $(rpm -qa --qf '%{NAME} %{VENDOR}\n' | grep -c packman) packages from Packman in all"
  echo "   from Packman, not in the 23: $(rpm -qa --qf '%{NAME} %{VENDOR}\n' | awk '/packman/{print $1}' | sort | grep -vxF -f <(tr -s ' \n' '\n' <<<"$OVERLAP") | tr '\n' ' ')"
  mapfile -t again < <(switch_list)
  show "$MODE rerun: step 4 again" zypper -n in -D --from packman "${again[@]}" "${extra[@]}"
  show "$MODE after: zypper dup" zypper -n dup -D
  show "$MODE after: zypper up"  zypper -n up -D
  exit 0
fi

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

