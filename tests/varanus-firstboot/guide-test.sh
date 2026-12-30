#!/bin/bash
# SPDX-License-Identifier: MIT
# Run every command block of docs/user/codecs-and-nvidia.md (add-first-boot-helper task 3.6)
# in a throwaway Tumbleweed container set up as root-test.sh's: the 23 codec packages of a
# Varanus KDE install and python313-docutils, Recommends off, plus the varanus-firstboot RPM
# (with the local varanus-secureboot it requires) and build-out/nvidia as a local repo. Run
# from the repo root after tools/local-build firstboot, secureboot and nvidia:
#   docker run --rm --security-opt label=disable -v "$PWD/docs/user:/guide:ro" -v "$PWD/build-out/firstboot:/fb:ro" \
#     -v "$PWD/build-out/secureboot:/sb:ro" \
#     -v "$PWD/build-out/nvidia:/rpms:ro" -v "$PWD/tests/varanus-firstboot:/t:ro" \
#     opensuse/tumbleweed bash /t/guide-test.sh
# Each fenced block in the guide must follow a "<!-- test: NAME -->" line, and every NAME must
# be in ORDER below (the test fails on an untagged or unknown block). Blocks run as root with
# "sudo " dropped; "sudo zypper" becomes "zypper -n", except nvidia-install, which runs in a
# pty and answers zypper's prompts as the guide says (y, q in the license pager, yes).
# Not run here: varanus-firstboot (the window: ui-test.py) and varanus-secureboot (its own
# tests). Results: docs/research/firstboot.md
set -uo pipefail
pass=0 fail=0
ok() { echo "PASS: $*"; pass=$((pass + 1)); }
bad() { echo "FAIL: $*"; fail=$((fail + 1)); }
check() { local d=$1; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi; }

GUIDE=/guide/codecs-and-nvidia.md
ORDER="codecs-key codecs-repo codecs-switch codecs-openh264 packman-list helper dup-retry
mirror back-repo back-install back-remove back-key nvidia-key nvidia-repo nvidia-install
nvidia-remove nvidia-remove-repo"
OVERLAP="libavcodec62 libavcodec62-32bit libavfilter11 libavfilter11-32bit libavformat62
libavformat62-32bit libavutil60 libavutil60-32bit libfdk-aac2 libfdk-aac2-32bit libheif1
libheif-dav1d libheif-ffmpeg libswresample6 libswresample6-32bit libswscale9 libswscale9-32bit
libvlc5 libvlccore9 vlc vlc-noX vlc-plugins-desktop vlc-qt"
BYSTANDER=python313-docutils
B=/tmp/blocks

printf '[main]\nsolver.onlyRequires = true\n' > /etc/zypp/zypp.conf.d/50-varanus.conf
zypper -n -q refresh >/dev/null 2>&1
# shellcheck disable=SC2086
zypper -n -q in $OVERLAP $BYSTANDER util-linux gawk >/dev/null 2>&1 || { echo "FAIL: codec packages"; exit 1; }
zypper -n -q --no-gpg-checks in /fb/varanus-firstboot-*.noarch.rpm /sb/varanus-secureboot-*.noarch.rpm >/dev/null 2>&1 \
  || { echo "FAIL: varanus-firstboot"; exit 1; }
zypper -n -q ar -f --no-gpgcheck -t plaindir dir:/rpms varanus-local >/dev/null
# Blocks: $B/NAME.sh, dedented; $B/untagged counts fences with no tag line before them.
mkdir -p "$B"
awk -v dir="$B" '
  /^[ \t]*<!-- test: [a-z0-9-]+ -->[ \t]*$/ { tag = $3; next }
  /^[ \t]*```/ {
    if (!inblock) {
      inblock = 1; match($0, /^[ \t]*/); ind = RLENGTH
      if (tag == "") { untagged++; file = "/dev/null" } else file = dir "/" tag ".sh"
      tag = ""; next
    }
    inblock = 0; close(file); next
  }
  inblock { print substr($0, ind + 1) >> file; next }
  NF { tag = "" }
  END { print untagged + 0 > (dir "/untagged") }
' "$GUIDE"
check "guide: every block has a test tag" test "$(cat "$B/untagged")" -eq 0
for f in "$B"/*.sh; do
  n=$(basename "$f" .sh)
  check "guide: block '$n' is in ORDER" grep -qw -- "$n" <<<"$ORDER"
done
for n in $ORDER; do check "guide: block '$n' exists" test -s "$B/$n.sh"; done

SYSFS=/tmp/sys-ampere
mkdir -p "$SYSFS/bus/pci/devices/0000:01:00.0"
printf '0x030000\n' > "$SYSFS/bus/pci/devices/0000:01:00.0/class"
printf '0x10de\n' > "$SYSFS/bus/pci/devices/0000:01:00.0/vendor"
printf '0x2204\n' > "$SYSFS/bus/pci/devices/0000:01:00.0/device"

vendors() { rpm -qa --qf '%{NAME} %{VENDOR}\n' | sort; }
from_packman() { rpm -qa --qf '%{NAME}\n' 'vendor=*packman*' | sort; }
# shellcheck disable=SC2086
overlap_packman() { rpm -q --qf '%{VENDOR}\n' $OVERLAP | grep -ci packman; }
state() {
  VARANUS_FIRSTBOOT_SYSFS=$SYSFS python3 -I -c 'import sys
sys.path.insert(0, "/usr/share/varanus-firstboot")
import varanus_firstboot as vf
s = vf.system_state(sys.argv[1])
print("codecs=%s nvidia=%s" % (s["codecs"], s["nvidia"]))' "$SYSFS"
}
export SYSFS
export -f state
no_key_question() { ! grep -q "New repository or package signing key" /tmp/out; }

# block NAME: run the guide's block as root, output in /tmp/out, exit code checked.
block() {
  local n=$1 rc
  sed -E 's/\bsudo zypper /zypper -n /g; s/\bsudo //g' "$B/$n.sh" > "/tmp/$n.run"
  echo "== $n:"; sed 's/^/    $ /' "/tmp/$n.run"
  VARANUS_FIRSTBOOT_SYSFS=$SYSFS bash -e "/tmp/$n.run" > /tmp/out 2>&1
  rc=$?
  tail -8 /tmp/out | sed 's/^/    /'
  if [ "$rc" -eq 0 ]; then ok "$n: exit 0"; else bad "$n: exit $rc"; fi
}

# pty_block NAME: the block's one command in a pty (no -n), answering prompts as a user would.
pty_block() {
  local n=$1 cmd rc
  cmd=$(sed -E 's/\bsudo //g' "$B/$n.sh")
  echo "== $n (in a pty):"; echo "    \$ $cmd"
  rm -f /tmp/in /tmp/out; mkfifo /tmp/in
  script -qfc "$cmd" /tmp/out < /tmp/in > /dev/null 2>&1 &
  local pid=$!
  exec 3> /tmp/in
  answer 'Continue\? \[y/n' 'y\n' && answer -- '--More--' 'q' \
    && answer 'Do you agree with the terms of the license\? \[yes/no\]' 'yes\n'
  wait "$pid"; rc=$?
  exec 3>&-
  sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' /tmp/out | tail -6 | sed 's/^/    /'
  if [ "$rc" -eq 0 ]; then ok "$n: exit 0"; else bad "$n: exit $rc"; fi
}
# answer [--] PATTERN KEYS: wait (up to 10 min) until the pty output has PATTERN past the last
# answer, then type KEYS.
seen=0
answer() {
  [ "$1" = -- ] && shift
  local pat=$1 keys=$2 i
  for ((i = 0; i < 600; i++)); do
    if grep -aqE -- "$pat" < <(tail -c +"$((seen + 1))" /tmp/out 2>/dev/null); then
      seen=$(stat -c %s /tmp/out)
      # shellcheck disable=SC2059
      printf "$keys" >&3
      ok "pty: answered '$pat'"
      return 0
    fi
    sleep 1
  done
  bad "pty: no '$pat' within 10 minutes"
  return 1
}

block codecs-key
check "codecs-key: Packman's key in rpm" rpm -q gpg-pubkey-1abd1afb

block codecs-repo
check "codecs-repo: repo packman, priority 90" bash -c "zypper -n lr packman | grep -Eq '^Priority +: 90'"
check "codecs-repo: no key question" no_key_question

before=$(vendors)
block codecs-switch
check "codecs-switch: the 23 codec packages from Packman ($(overlap_packman))" test "$(overlap_packman)" -eq 23
for p in gstreamer-plugins-bad-codecs gstreamer-plugins-ugly-codecs; do
  check "codecs-switch: $p from Packman" bash -c "rpm -q --qf '%{VENDOR}' $p | grep -qi packman"
done
check "codecs-switch: $BYSTANDER stays Tumbleweed's" bash -c "rpm -q --qf '%{VENDOR}' $BYSTANDER | grep -q '^openSUSE$'"
moved=$(join <(echo "$before") <(vendors) | awk '$2 != $3 {print $1}' \
  | grep -vxF -f <(tr -s ' \n' '\n' <<<"$OVERLAP") | tr '\n' ' ')
check "codecs-switch: no other package changed vendor (${moved:-none})" test -z "$moved"

block codecs-openh264
check "codecs-openh264: mozilla-openh264 installed" rpm -q mozilla-openh264
check "codecs-openh264: OpenH264 GStreamer plugin installed" rpm -q --whatprovides 'libgstopenh264.so()(64bit)'
check "codecs-openh264: GStreamer's FFmpeg plugin installed" rpm -q gstreamer-plugins-libav
check "by hand: the window counts codecs as set up" bash -c 'state | grep -q codecs=True'

block packman-list
check "packman-list: lists what Packman's vendor tag says" test "$(sort /tmp/out)" = "$(from_packman)"
check "packman-list: includes the 23 and the GStreamer plugins" \
  bash -c "[ \$(grep -cxF -f <(tr -s ' \n' '\n' <<<'$OVERLAP gstreamer-plugins-bad-codecs gstreamer-plugins-ugly-codecs') /tmp/out) -eq 25 ]"
echo "INFO: from Packman after the codecs: $(wc -l < /tmp/out)"

block helper
check "helper: zypper had nothing to do, twice" test "$(grep -c '^Nothing to do\.$' /tmp/out)" -eq 2

before=$(vendors)
block dup-retry
changed=$(join <(echo "$before") <(vendors) | awk '$2 != $3 {print $1}' | tr '\n' ' ')
check "dup-retry: no package changed vendor (${changed:-none})" test -z "$changed"

block mirror
check "mirror: repo packman is the Aachen mirror" bash -c "zypper -n lr packman | grep -q halifax.rwth-aachen.de"
check "mirror: still the 23 from Packman ($(overlap_packman))" test "$(overlap_packman)" -eq 23
check "mirror: no key question" no_key_question

block back-repo
check "back-repo: no repo packman" bash -c '! zypper -n -q lr packman'

block back-install
check "back-install: none of the 23 from Packman ($(overlap_packman))" test "$(overlap_packman)" -eq 0
# shellcheck disable=SC2086
check "back-install: the 23 still installed" rpm -q $OVERLAP
check "back-install: says 'is already installed' for the Packman-only ones" grep -q "is already installed" /tmp/out
echo "INFO: from Packman before back-remove: $(from_packman | tr '\n' ' ')"

block back-remove
check "back-remove: nothing from Packman left" test -z "$(from_packman)"
check "back-remove: mozilla-openh264 stays" rpm -q mozilla-openh264
check "back-remove: gstreamer-plugins-libav stays" rpm -q gstreamer-plugins-libav
# shellcheck disable=SC2086
check "back-remove: the 23 still installed" rpm -q $OVERLAP $BYSTANDER

block back-key
check "back-key: Packman's key gone" bash -c '! rpm -q gpg-pubkey-1abd1afb'
check "switched back: the window offers codecs again" bash -c 'state | grep -q codecs=False'
before=$(vendors)
zypper -n dup > /tmp/dup.log 2>&1
changed=$(join <(echo "$before") <(vendors) | awk '$2 != $3 {print $1}' | tr '\n' ' ')
check "switched back: zypper dup changes no vendor (${changed:-none})" test -z "$changed"

block nvidia-key
check "nvidia-key: NVIDIA's key in rpm" rpm -q gpg-pubkey-db27fd5a

block nvidia-repo
check "nvidia-repo: NVIDIA's repo enabled" bash -c "zypper -n lr -u | grep -F download.nvidia.com/opensuse/tumbleweed | grep -q Yes"
check "nvidia-repo: no key question" no_key_question

pty_block nvidia-install
# The pager's first page is zypper's "In order to install ..." lines; q skips the text.
check "nvidia-install: asks to agree to the license" \
  bash -c "sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' /tmp/out | grep -aq 'you must agree to terms of the following license agreement'"
echo "INFO: license lines: $(sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' /tmp/out | grep -ac 'license agreement')," \
  "first: $(sed 's/\x1b\[[0-9;]*[a-zA-Z]//g' /tmp/out | grep -a -m1 'license agreement')"
for p in varanus-nvidia nvidia-video-G07 switcheroo-control; do
  check "nvidia-install: $p installed" rpm -q "$p"
done
check "by hand: the window counts NVIDIA as set up" bash -c 'state | grep -q nvidia=set-up'

block nvidia-remove
for p in varanus-nvidia nvidia-video-G07 nvidia-compute-G07 nvidia-gl-G07 switcheroo-control; do
  check "nvidia-remove: $p removed" bash -c "! rpm -q $p"
done
left=$(rpm -qa --qf '%{NAME}\n' | grep -i nvidia | grep -vx openSUSE-repos-Tumbleweed-NVIDIA | tr '\n' ' ')
check "nvidia-remove: no NVIDIA package left but the repo package (${left:-none})" test -z "$left"

block nvidia-remove-repo
check "nvidia-remove-repo: no NVIDIA service" bash -c '! zypper -n ls | grep -qw NVIDIA'
check "nvidia-remove-repo: no NVIDIA repo" bash -c '! zypper -n lr -u | grep -qF download.nvidia.com'
check "nvidia-remove-repo: NVIDIA's key gone" bash -c '! rpm -q gpg-pubkey-db27fd5a'
check "removed: the window offers NVIDIA's driver again" bash -c 'state | grep -q nvidia=offer'

echo "guide-test: $pass pass, $fail fail"
[ "$fail" -eq 0 ]
