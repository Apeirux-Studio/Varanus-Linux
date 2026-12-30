#!/bin/bash
# SPDX-License-Identifier: MIT
# How should the first-boot helper move codecs to Packman Essentials, and do they stay there?
# Run: docker run --rm --security-opt label=disable -v "$PWD/tests/packman:/t:ro" opensuse/tumbleweed bash /t/test.sh [MODE]
#   (no MODE)    cases a to i: ways to switch, and what later updates do
#   d3           design add-first-boot-helper D3's exact steps
#   other-alias  D3 when full Packman is already there under another alias (packman-gwdg)
#   same-alias   D3 when alias packman already exists (full Packman, as opi or the wiki set it)
#   lag          step 4 with repo-oss disabled: zypper's exit code and "nothing provides" lines
#   newer-tw     D3, with Tumbleweed shipping a newer FFmpeg and fdk-aac than Packman's: the
#                installed Tumbleweed builds repackaged with the version bumped, vendor kept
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
  if [ "$MODE" = newer-tw ]; then
    echo "   upgraded:      $(block 'to be upgraded' <<<"$out")"
    echo "   downgraded:    $(block 'to be downgraded' <<<"$out")"
  fi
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
# MODE lag (openspec change explain-codecs-solver-failure task 1.1): what zypper prints when
# Packman's builds need libraries no enabled repo has, as when Tumbleweed moves a library's
# soname before Packman rebuilds. repo-oss is disabled, so Tumbleweed's GStreamer libraries
# the codecs plugins need are gone. Step 4 runs for real, in the root helper's locale.
if [ "$MODE" = lag ]; then
  mapfile -t list < <(switch_list)
  zypper -n -q mr -d repo-oss >/dev/null
  echo "[lag] repo-oss disabled; enabled: $(zypper -n -q lr -E | awk -F'|' 'NR>2 && $2 !~ /Alias/ {gsub(/ /, "", $2); printf "%s ", $2}')"
  out=$(LC_ALL=C.UTF-8 zypper -n install --from packman "${list[@]}" \
    gstreamer-plugins-bad-codecs gstreamer-plugins-ugly-codecs 2>&1); rc=$?
  echo "[lag] step 4 exit code: $rc"
  grep -E '^Problem: |nothing provides' <<<"$out" | head -12 | sed 's/^/   /'
  vendors
  exit 0
fi
# MODE newer-tw: Tumbleweed's FFmpeg libraries and fdk-aac, rebuilt from the installed packages
# with the last version component raised by one (8.1.3 -> 8.1.4) in Version and in versioned
# dependencies, vendor openSUSE kept, in an unsigned local repo at Tumbleweed's priority. The
# image installs no docs (rpm.install.excludedocs), so the doc files are left out of the spec.
NEWER=$(tr -s ' \n' '\n' <<<"$OVERLAP" | grep -E '^lib(av|sw|fdk)')
if [ "$MODE" = newer-tw ]; then
  zypper -n -q in rpm-build rpmrebuild createrepo_c >/dev/null 2>&1 || echo "!! tools install failed"
  mkdir -p /tmp/newer
  for p in $NEWER; do
    old=$(rpm -q --qf '%{VERSION}' "$p"); new=${old%.*}.$(( ${old##*.} + 1 )); o=${old//./\\.}
    printf 's/^(Version:[[:space:]]*)%s$/\\1%s/\ns/([=<>][[:space:]]*)%s(-|$)/\\1%s\\2/g\n%s\n' \
      "$o" "$new" "$o" "$new" '\|/usr/share/doc/packages/|d' > "/tmp/bump-$p.sed"
    # UTF-8: in the C locale rpmbuild rejects the non-ASCII names in the changelog.
    LC_ALL=C.UTF-8 rpmrebuild --batch --notest-install --directory=/tmp/newer \
      --change-spec-whole="sed -E -f /tmp/bump-$p.sed" "$p" >/dev/null 2>&1 || echo "!! rebuild $p failed"
  done
  createrepo_c -q /tmp/newer
  zypper -n -q ar -G -p 99 dir:/tmp/newer tw-newer >/dev/null
  zypper -n -q refresh tw-newer >/dev/null 2>&1 || echo "!! refresh tw-newer failed"
  echo "== newer Tumbleweed builds in repo tw-newer:"
  rpm -qp --qf '   %{NAME}-%{VERSION}-%{RELEASE} %{VENDOR}\n' /tmp/newer/*/*.rpm 2>/dev/null
  show "newer-tw control, nothing switched yet: zypper up" zypper -n up -D
fi
if [ "$MODE" != cases ]; then
  mapfile -t list < <(switch_list)
  echo "[$MODE step 3] ${#list[@]} installed packages to switch: ${list[*]}"
  extra=(gstreamer-plugins-bad-codecs gstreamer-plugins-ugly-codecs)
  show "$MODE step 4 dry run: zypper in --from packman <list> ${extra[*]}" \
    zypper -n in -D --from packman "${list[@]}" "${extra[@]}"
  out=$(zypper -n -q in --from packman "${list[@]}" "${extra[@]}" 2>&1) \
    || { echo "!! step 4 failed:"; tail -8 <<<"$out" | sed 's/^/   /'; }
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
  if [ "$MODE" = newer-tw ]; then
    show "newer-tw after: zypper dup --allow-vendor-change" zypper -n dup -D --allow-vendor-change
    zypper -n -q up >/dev/null 2>&1 || echo "!! zypper up failed"
    zypper -n -q dup >/dev/null 2>&1 || echo "!! zypper dup failed"
    echo "[newer-tw after a real zypper up and dup]"
    vendors
    # shellcheck disable=SC2086
    rpm -q --qf '   %{NAME}-%{VERSION}-%{RELEASE} %{VENDOR}\n' $NEWER
  fi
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

