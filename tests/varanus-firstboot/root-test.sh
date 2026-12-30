#!/bin/bash
# SPDX-License-Identifier: MIT
# Test varanus-firstboot's root helper (add-first-boot-helper task 3.1) in a throwaway
# Tumbleweed container with the 23 codec packages of a Varanus KDE install and
# python313-docutils (docs/research/packman.md), Recommends off, the helper's files at their
# installed paths. Run from the repo root after tools/local-build nvidia:
#   docker run --rm --security-opt label=disable -v "$PWD/firstboot:/src:ro" -v "$PWD/build-out/nvidia:/rpms:ro" \
#     -v "$PWD/tests/varanus-firstboot:/t:ro" opensuse/tumbleweed bash /t/root-test.sh
# Cases: refusals (not root, unknown verb or mirror, nvidia without --accept-license or
# without a supported GPU, or with Secure Boot on and the signing certificate flagged or
# queued, design D8); a
# planted wrong key file stops codecs before any repo or key; a pin of another key: the
# Packman refresh fails, nothing from Packman, the repo it added is gone again; Packman behind
# (repo-oss disabled): exit 10 naming a library, the repo it added gone, an existing one kept; codecs switches exactly the codec packages,
# leaves python313-docutils, installs OpenH264; codecs again is a no-op; nvidia
# --accept-license with a sample sysfs tree (Ampere) installs openSUSE-repos-Tumbleweed-NVIDIA and varanus-nvidia with no
# key question. Time zone (add-timezone-offer task 3.2, design D3): an unknown zone, a path,
# --set with --keep or neither exit 2 and change nothing; --set with no timedated (the
# container has none) fails with "!!" and keeps the marker; --keep removes it, twice exits 0.
# Results: docs/research/firstboot.md
set -uo pipefail
pass=0 fail=0
ok() { echo "PASS: $*"; pass=$((pass + 1)); }
bad() { echo "FAIL: $*"; fail=$((fail + 1)); }
check() { local d=$1; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi; }

OVERLAP="libavcodec62 libavcodec62-32bit libavfilter11 libavfilter11-32bit libavformat62
libavformat62-32bit libavutil60 libavutil60-32bit libfdk-aac2 libfdk-aac2-32bit libheif1
libheif-dav1d libheif-ffmpeg libswresample6 libswresample6-32bit libswscale9 libswscale9-32bit
libvlc5 libvlccore9 vlc vlc-noX vlc-plugins-desktop vlc-qt"
BYSTANDER=python313-docutils
PM_FPR=F8875B880D518B6B8C530D1345A1D0671ABD1AFB
NV_FPR=2FB03195DECD49492BD1C17AB1D0D788DB27FD5A
HELPER=/usr/libexec/varanus-firstboot/root
DATA=/usr/share/varanus-firstboot

printf '[main]\nsolver.onlyRequires = true\n' > /etc/zypp/zypp.conf.d/50-varanus.conf
zypper -n -q refresh >/dev/null 2>&1
# What varanus-firstboot will Require for the root helper: python3, gpg2, rpm, zypper,
# systemd (timedatectl), timezone (in the image already).
zypper -n -q in python313 gpg2 util-linux systemd timezone >/dev/null 2>&1 || { echo "FAIL: base tools"; exit 1; }
# shellcheck disable=SC2086
zypper -n -q in $OVERLAP $BYSTANDER >/dev/null 2>&1 || { echo "FAIL: codec packages"; exit 1; }

# The helper's files where the package puts them.
install_helper() {
  rm -rf "$DATA"
  install -D -m 0755 /src/root "$HELPER"
  install -D -m 0644 /src/varanus_firstboot.py "$DATA/varanus_firstboot.py"
  install -D -m 0644 /src/codecs "$DATA/codecs"
  cp -R /src/vendor-repos "$DATA/"
}
install_helper

# helper NAME WANT_EXIT ARGS...: run the helper (env for VAR=value), keep its output in /tmp/out.
helper() {
  local name=$1 want=$2 rc
  shift 2
  env "$@" > /tmp/out 2>&1
  rc=$?
  sed 's/^/    /' /tmp/out | tail -15
  if [ "$rc" -eq "$want" ]; then ok "$name: exit $rc"; else bad "$name: exit $rc, wanted $want"; fi
}
packman_pkgs() { rpm -qa --qf '%{NAME} %{VENDOR}\n' | grep -ci packman; }
has_repo() { zypper -n -q lr "$1" >/dev/null 2>&1; }
# sysfs tree with one PCI function: sysfs DIR CLASS VENDOR DEVICE
sysfs() {
  mkdir -p "$1/bus/pci/devices/0000:01:00.0"
  printf '%s\n' "$2" > "$1/bus/pci/devices/0000:01:00.0/class"
  printf '%s\n' "$3" > "$1/bus/pci/devices/0000:01:00.0/vendor"
  printf '%s\n' "$4" > "$1/bus/pci/devices/0000:01:00.0/device"
}
sysfs /tmp/sys-ampere 0x030000 0x10de 0x2204
sysfs /tmp/sys-pascal 0x030000 0x10de 0x1b80
sysfs /tmp/sys-amd 0x030000 0x1002 0x73bf
mkdir -p /tmp/sys-empty/bus/pci/devices

echo "== refusals"
helper "not root" 2 setpriv --reuid=65534 --regid=65534 --clear-groups "$HELPER" codecs
helper "unknown verb" 2 "$HELPER" browsers
helper "unknown mirror" 2 "$HELPER" codecs --mirror example.com
helper "nvidia, license not accepted" 8 VARANUS_FIRSTBOOT_SYSFS=/tmp/sys-ampere "$HELPER" nvidia
check "license not accepted: says nothing was changed" grep -q "license wasn't accepted" /tmp/out
check "license not accepted: no key imported" bash -c '! rpm -q gpg-pubkey-db27fd5a'
helper "nvidia, AMD only" 6 VARANUS_FIRSTBOOT_SYSFS=/tmp/sys-amd "$HELPER" nvidia --accept-license
helper "nvidia, Pascal" 6 VARANUS_FIRSTBOOT_SYSFS=/tmp/sys-pascal "$HELPER" nvidia --accept-license
check "Pascal: says it keeps the open driver" grep -q 'keeps the built-in open driver' /tmp/out
helper "nvidia, no PCI devices" 6 VARANUS_FIRSTBOOT_SYSFS=/tmp/sys-empty "$HELPER" nvidia --accept-license
# Secure Boot on and the certificate not enrolled (design D8): flagged by varanus-secureboot,
# or queued in shim's MokNew (a sample efivarfs under the Ampere tree).
mkdir -p /run/varanus-secureboot
echo /etc/uefi/certs/varanus-test.crt > /run/varanus-secureboot/enroll-needed
helper "nvidia, certificate flagged" 9 VARANUS_FIRSTBOOT_SYSFS=/tmp/sys-ampere "$HELPER" nvidia --accept-license
check "flagged: names sudo varanus-secureboot" grep -q 'run sudo varanus-secureboot' /tmp/out
rm /run/varanus-secureboot/enroll-needed
cp -a /tmp/sys-ampere /tmp/sys-queued
python3 -I - <<'PY'
import os, struct
from pathlib import Path
cert = b"0\x82\x03\x10" + os.urandom(300)
Path("/etc/uefi/certs").mkdir(parents=True, exist_ok=True)
Path("/etc/uefi/certs/varanus-test.crt").write_bytes(cert)
ev = Path("/tmp/sys-queued/firmware/efi/efivars")
ev.mkdir(parents=True)
(ev / "SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c").write_bytes(struct.pack("<I", 6) + b"\x01")
esl = bytes.fromhex("a159c0a5e494a74a87b5ab155c2bf072") + struct.pack("<III", 44 + len(cert), 0, 16 + len(cert))
(ev / "MokNew-605dab50-e046-4300-abb6-3dd810dd8b23").write_bytes(struct.pack("<I", 7) + esl + bytes(16) + cert)
PY
helper "nvidia, certificate queued" 9 VARANUS_FIRSTBOOT_SYSFS=/tmp/sys-queued "$HELPER" nvidia --accept-license
check "queued: asks for the confirmation" grep -q 'waits for the confirmation' /tmp/out
# varanus-secureboot's queued list alone (0.3.1; what the window reads, task 3.7).
rm /tmp/sys-queued/firmware/efi/efivars/MokNew-*
echo /etc/uefi/certs/varanus-test.crt > /run/varanus-secureboot/enroll-queued
helper "nvidia, certificate in the queued list" 9 VARANUS_FIRSTBOOT_SYSFS=/tmp/sys-queued "$HELPER" nvidia --accept-license
check "queued list: asks for the confirmation" grep -q 'waits for the confirmation' /tmp/out
rm /run/varanus-secureboot/enroll-queued
rm -f /etc/uefi/certs/varanus-test.crt
check "certificate refusals: no key imported" bash -c '! rpm -q gpg-pubkey-db27fd5a'
check "refusals added no NVIDIA package" bash -c '! rpm -q openSUSE-repos-Tumbleweed-NVIDIA && ! rpm -q varanus-nvidia'

echo "== timezone"
M=/var/lib/varanus-firstboot/timezone-default
mkdir -p "${M%/*}" && echo Europe/Berlin > "$M"
lt=$(readlink /etc/localtime)
echo "INFO: /etc/localtime -> $lt"
tz_unchanged() {
  check "$1: marker kept" grep -qx Europe/Berlin "$M"
  check "$1: /etc/localtime unchanged" test "$(readlink /etc/localtime)" = "$lt"
}
helper "timezone, unknown zone" 2 "$HELPER" timezone --set Mars/Olympus_Mons
check "unknown zone: says nothing was changed" grep -q 'not a time zone this system knows; nothing was changed' /tmp/out
tz_unchanged "unknown zone"
helper "timezone, a path" 2 "$HELPER" timezone --set ../../../etc/passwd
helper "timezone, --set and --keep" 2 "$HELPER" timezone --set UTC --keep
helper "timezone, no option" 2 "$HELPER" timezone
helper "timezone, not root" 2 setpriv --reuid=65534 --regid=65534 --clear-groups "$HELPER" timezone --keep
tz_unchanged "refusals"
helper "timezone --set, no timedated" 1 "$HELPER" timezone --set America/Chicago
check "no timedated: a !! line" grep -q '^!! ' /tmp/out
check "no timedated: the command shown" grep -qx '$ timedatectl set-timezone America/Chicago' /tmp/out
tz_unchanged "no timedated"
helper "timezone --keep" 0 "$HELPER" timezone --keep
check "keep: marker gone" test ! -e "$M"
check "keep: the command shown" grep -qx "\$ rm -f $M" /tmp/out
check "keep: /etc/localtime unchanged" test "$(readlink /etc/localtime)" = "$lt"
helper "timezone --keep, no marker" 0 "$HELPER" timezone --keep

echo "== planted wrong key file (NVIDIA's key under Packman's name)"
cp "$DATA/vendor-repos/nvidia/keys/$NV_FPR.asc" "$DATA/vendor-repos/packman/keys/$PM_FPR.asc"
helper "wrong key file" 4 "$HELPER" codecs
check "wrong key file: names the pin" grep -q "not the pinned key $PM_FPR" /tmp/out
check "wrong key file: no repo packman" bash -c '! zypper -n -q lr packman'
check "wrong key file: no key imported" bash -c '! rpm -q gpg-pubkey-1abd1afb gpg-pubkey-db27fd5a'
check "wrong key file: no Packman package" test "$(packman_pkgs)" -eq 0
install_helper

echo "== pin of another key: Packman's repo is signed by a key Varanus doesn't pin"
export GNUPGHOME=/tmp/fakegpg
mkdir -p "$GNUPGHOME" && chmod 0700 "$GNUPGHOME"
gpg -q --batch --passphrase '' --quick-gen-key 'Not Packman <x@example.invalid>' rsa2048 sign never
fake=$(gpg --with-colons --list-keys | awk -F: '/^fpr/{print $10; exit}')
unset GNUPGHOME
rm "$DATA"/vendor-repos/packman/keys/*.asc
GNUPGHOME=/tmp/fakegpg gpg -q --armor --export "$fake" > "$DATA/vendor-repos/packman/keys/$fake.asc"
echo "$fake" > "$DATA/vendor-repos/packman/fingerprints"
helper "another key" 4 "$HELPER" codecs
check "another key: no key question" bash -c '! grep -q "New repository or package signing key" /tmp/out'
check "another key: no Packman package" test "$(packman_pkgs)" -eq 0
check "another key: Packman's key not trusted" bash -c '! rpm -q gpg-pubkey-1abd1afb'
check "another key: the repo it added is gone again" bash -c '! zypper -n lr packman'
# Undo: the fake key.
rpm -e "gpg-pubkey-${fake: -8}" 2>/dev/null || rpm -e "gpg-pubkey-$(tr 'A-F' 'a-f' <<<"${fake: -8}")"
install_helper

echo "== Packman behind: repo-oss disabled, so libraries Packman's builds need are gone"
# As when Tumbleweed moves a library's soname before Packman rebuilds (openspec change
# explain-codecs-solver-failure; docs/research/packman.md, MODE lag).
zypper -n -q mr -d repo-oss >/dev/null
# Without gpg-pubkey: the pinned key it imports stays (checked on its own below).
vendors_now() { rpm -qa --qf '%{NAME} %{VENDOR}\n' | grep -v '^gpg-pubkey ' | sort; }
before_lag=$(vendors_now)
helper "Packman behind" 10 "$HELPER" codecs
check "Packman behind: the reason names a library" grep -qE "^!! Packman's codecs need lib[^ ]*\.so" /tmp/out
check "Packman behind: the repo it added is gone again" bash -c '! zypper -n lr packman'
check "Packman behind: no package changed vendor" test "$before_lag" = "$(vendors_now)"
diff <(echo "$before_lag") <(vendors_now) | sed 's/^/INFO: changed: /'
check "Packman behind: Packman's pinned key stays (design D3)" rpm -q gpg-pubkey-1abd1afb
grep -E '^(::|!!) ' /tmp/out | sed 's/^/INFO:   /'
echo "== Packman behind, alias packman already there"
PM_URL=https://ftp.fau.de/packman/suse/openSUSE_Tumbleweed/Essentials/
zypper -n -q ar -f -p 90 "$PM_URL" packman >/dev/null
helper "Packman behind, existing repo" 10 "$HELPER" codecs
check "existing repo: still there" has_repo packman
check "existing repo: same URL" bash -c "zypper -n lr packman | grep -Eq '^URI +: ${PM_URL}\$'"
zypper -n -q rr packman >/dev/null
zypper -n -q mr -e repo-oss >/dev/null

echo "== codecs"
before_other=$(rpm -qa --qf '%{NAME} %{VENDOR}\n' | sort)
helper "codecs" 0 "$HELPER" codecs
# shellcheck disable=SC2086
for p in $OVERLAP; do
  v=$(rpm -q --qf '%{VENDOR}' "$p")
  case $v in *[Pp]ackman*) ;; *) bad "codecs: $p has vendor $v"; continue ;; esac
done
# shellcheck disable=SC2086
n=$(rpm -q --qf '%{VENDOR}\n' $OVERLAP | grep -ci packman)
check "codecs: all 23 codec packages from Packman ($n)" test "$n" -eq 23
check "codecs: $BYSTANDER stays Tumbleweed's" bash -c "rpm -q --qf '%{VENDOR}' $BYSTANDER | grep -q '^openSUSE$'"
for p in gstreamer-plugins-bad-codecs gstreamer-plugins-ugly-codecs; do
  check "codecs: $p from Packman" bash -c "rpm -q --qf '%{VENDOR}' $p | grep -qi packman"
done
check "codecs: mozilla-openh264 installed" rpm -q mozilla-openh264
check "codecs: OpenH264 GStreamer plugin installed" rpm -q --whatprovides 'libgstopenh264.so()(64bit)'
check "codecs: GStreamer's FFmpeg plugin installed" rpm -q gstreamer-plugins-libav
check "codecs: Packman's key in rpm" rpm -q gpg-pubkey-1abd1afb
check "codecs: no key question" bash -c '! grep -q "New repository or package signing key" /tmp/out'
check "codecs: repo packman priority 90" bash -c "zypper -n lr packman | grep -Eq '^Priority +: 90'"
# Packages that were installed before and changed vendor, besides the 23 codec packages.
after_other=$(rpm -qa --qf '%{NAME} %{VENDOR}\n' | sort)
moved=$(join <(echo "$before_other") <(echo "$after_other") | awk '$2 != $3 {print $1}' \
  | grep -vxF -f <(tr -s ' \n' '\n' <<<"$OVERLAP") | tr '\n' ' ')
check "codecs: no other installed package changed vendor (${moved:-none})" test -z "$moved"
echo "INFO: from Packman in all: $(packman_pkgs)"
grep -E '^(::|\$) ' /tmp/out | sed 's/^/INFO:   /'

echo "== codecs again"
helper "codecs again" 0 "$HELPER" codecs
check "codecs again: zypper had nothing to do, twice" test "$(grep -c '^Nothing to do\.$' /tmp/out)" -eq 2
check "codecs again: no new transaction" bash -c '! grep -qE "^[0-9]+ (new )?packages? to (install|upgrade|change vendor)" /tmp/out'

echo "== nvidia, Ampere 0x2204"
zypper -n -q ar -f --no-gpgcheck -t plaindir dir:/rpms varanus-local >/dev/null
helper "nvidia" 0 VARANUS_FIRSTBOOT_SYSFS=/tmp/sys-ampere "$HELPER" nvidia --accept-license
for p in openSUSE-repos-Tumbleweed-NVIDIA varanus-nvidia nvidia-video-G07 switcheroo-control; do
  check "nvidia: $p installed" rpm -q "$p"
done
check "nvidia: NVIDIA's key in rpm" rpm -q gpg-pubkey-db27fd5a
check "nvidia: no key question" bash -c '! grep -q "New repository or package signing key" /tmp/out'
check "nvidia: NVIDIA's repo enabled" bash -c "zypper -n lr -u | grep -F download.nvidia.com/opensuse/tumbleweed | grep -q Yes"
grep -E '^(::|\$) ' /tmp/out | sed 's/^/INFO:   /'

echo "root-test: $pass pass, $fail fail"
[ "$fail" -eq 0 ]
