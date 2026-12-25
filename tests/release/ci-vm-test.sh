#!/bin/bash
# SPDX-License-Identifier: MIT
# The release test (openspec/changes/add-release-flow design.md D4; decisions.md "Release
# flow"): install a release candidate in a Tumbleweed cloud VM the way the installer would,
# then boot it under Secure Boot and check it. Runs on the host and on the GitHub runner
# (.github/workflows/release.yml); QEMU only, Tumbleweed tooling runs in the guest.
# Install half (task 2.1):
#   1. `zypper dup` the cloud image (the installer installs from today's Tumbleweed).
#   2. Add the candidate repos with the key varanus-repos ships (from this repo, not the
#      network) and keep-packages on.
#   3. Switch to varanus-release (--force-resolution; archived add-release-package task 2.5),
#      then install installer/varanus.yaml's mandatory_patterns, mandatory_packages and the
#      user patterns it preselects, with --no-recommends (solver.onlyRequires).
#   4. Every installed RPM with our vendor must be a file from the candidate repos (keep-packages
#      cache); their sha256 go to $W/sha256.txt.
#   5. Reboot, enroll the MOK over the QEMU monitor, check kernel-cachyos runs, Secure Boot is
#      on, and each *-kmp-cachyos module loads or fails only with "No such device".
# Desktop (task 2.2): a test user's login on SDDM's Varanus theme, Plasma's splash and
# plasmashell running (look_login, tests/installer/look-check.sh). Screenshots in $W.
# Not done here: the Brave pattern's post step (adds Brave's repo and app; a vendor's
# package, not ours). The pattern package itself is installed.
# Inputs:
#   CANDIDATE  repo URLs, space separated (default: :Testing). The guest reaches the host as 10.0.2.2.
#   SERVE=dir  serve dir on 127.0.0.1:$SERVE_PORT; with no CANDIDATE, each subdir of dir that has
#              repodata/repomd.xml is a candidate repo. E.g. SERVE=build-out/vm/varanus-mirror
#              (tests/installer/mirror-repos.py: the OBS repos with their signed metadata).
#   SECUREBOOT (default 1), W, PORT, KEEP=1 (leave the VM running), BASE and OVMF (tests/lib/vm.sh).
# Usage: [SERVE=build-out/vm/varanus-mirror] tests/release/ci-vm-test.sh > build-out/vm/ci-release.out 2>&1
# Logs and the sha256 list: $W (default build-out/vm/ci-release). Results: docs/research/release-flow.md.
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); failed+=("$*"); }
fails=0 failed=()

OBS=https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:
KEY=repos/gpg-pubkey-017f0948-6b11fde0.asc   # the key varanus-repos ships (repoindex.xml)
VENDOR=obs://build.opensuse.org/home:johnny_swingdice
W=${W:-build-out/vm/ci-release}
PORT=${PORT:-2246}
SERVE=${SERVE:-}
SERVE_PORT=${SERVE_PORT:-8091}
KEEP=${KEEP:-0}
SB=${SECUREBOOT:-1}
SIZE=${SIZE:-30G}   # Plasma, Steam and two kernels
MEM=${MEM:-6G}
ROOTPW=varanus   # MOK password = root's (kernel-cachyos %post: mokutil --root-pw); throwaway VM only
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
MOKPW=$ROOTPW
srv=""
if [ -n "$SERVE" ]; then
  [ -d "$SERVE" ] || { echo "SERVE: no directory $SERVE"; exit 1; }
  if [ -z "${CANDIDATE:-}" ]; then
    CANDIDATE=""
    for d in "$SERVE"/*/; do
      [ -f "$d/repodata/repomd.xml" ] && CANDIDATE+=" http://10.0.2.2:$SERVE_PORT/$(basename "$d")/"
    done
    [ -n "$CANDIDATE" ] || { echo "SERVE: no repo (repodata/repomd.xml) under $SERVE"; exit 1; }
  fi
fi
CANDIDATE=${CANDIDATE:-$OBS/Testing/x86_64_v3/}
read -ra cands <<<"$CANDIDATE"

# The installer's package set: installer/varanus.yaml, read as tools/recommends-drift reads it.
mapfile -t want < <(python3 -I - installer/varanus.yaml <<'EOF'
import re, sys
text = open(sys.argv[1]).read()
def block(key):
    m = re.search(rf"^(\s*){key}:\s*\n((?:\1\s+.*\n|\s*\n)+)", text, re.M)
    return m.group(2) if m else ""
m = re.search(r"^\s*mandatory_patterns:\s*\[([^\]]*)\]", text, re.M)
for p in (m.group(1).split(",") if m else []):
    if p.strip():
        print("pattern:" + p.strip())
for ln in block("mandatory_packages").splitlines():
    m = re.match(r"\s*-\s*([A-Za-z0-9_.+-]+)\s*$", ln)
    if m:
        print(m.group(1))
for name, sel in re.findall(r"-\s*name:\s*(\S+)\s*\n\s*selected:\s*(\S+)", block("user_patterns")):
    if sel == "true":
        print("pattern:" + name)
EOF
)
[ ${#want[@]} -gt 3 ] || { echo "could not read the package list from installer/varanus.yaml"; exit 1; }

USERNAME=rtest USERPW=varanustest
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
# The desktop checks (look_login) call these; screenshots need no ImageMagick (PPM is kept).
wait_for() { local end=$(($(date +%s) + $1)); shift; until "$@"; do (( $(date +%s) > end )) && return 1; sleep 2; done; }
# shellcheck disable=SC2329  # called by the sourced checks
as_user() { g "systemd-run --user -M $USERNAME@ --pipe --wait -q -- $*" </dev/null; }
# shellcheck disable=SC2329  # called through wait_for
greeter_up() { g "pgrep -u sddm -f greeter" >/dev/null 2>&1; }
# shellcheck disable=SC2329  # called through wait_for
plasma_up() { g "pgrep -u $USERNAME -x plasmashell" >/dev/null 2>&1; }
# shellcheck disable=SC1091  # sourced from the repo root
. tests/installer/boot-check.sh
# shellcheck disable=SC1091
. tests/installer/look-check.sh
vm_start || exit 1
mkdir -p "$W"
if [ -n "$SERVE" ]; then
  python3 -m http.server --bind 127.0.0.1 --directory "$SERVE" "$SERVE_PORT" > "$W/serve.log" 2>&1 & srv=$!
fi
# shellcheck disable=SC2329  # run by the EXIT trap
cleanup() {
  [ "$KEEP" = 1 ] && echo "VM left running: W=$W PORT=$PORT" || stop_vm
  [ -n "$srv" ] && kill "$srv" 2>/dev/null
}
trap cleanup EXIT
# z <log> <zypper arguments>: zypper in the guest, its output to $W/<log>.log; zypper's exit code.
z() { local log=$1; shift; g "zypper -n $*" > "$W/$log.log" 2>&1; }

echo "== candidate: ${cands[*]}; secure boot: $SB"
echo "== packages: ${want[*]}"
echo "== boot 1: stock Tumbleweed ($(basename "$BASE"))"
wait_ssh || exit 1
g cloud-init status --wait >/dev/null 2>&1
g "echo root:$ROOTPW | chpasswd 2>/dev/null"
echo "  kernel $(g uname -r)"
if [ "$SB" = 1 ]; then
  z mokutil in --no-recommends mokutil || { bad "install mokutil"; exit 1; }
  grep -q 'SecureBoot enabled' <<<"$(g mokutil --sb-state)" && ok "SecureBoot enabled" || bad "SB state: $(g mokutil --sb-state 2>&1)"
fi

echo "== zypper dup (Tumbleweed as the installer finds it today)"
t0=$(date +%s)
z ref ref && z dup dup --no-recommends --auto-agree-with-licenses \
  && ok "zypper dup ($(( $(date +%s) - t0 )) s): $(grep -E '^[0-9]+ packages? to upgrade' "$W/dup.log" | head -1)" \
  || { bad "zypper dup: $(tail -3 "$W/dup.log" | tr '\n' ';')"; exit 1; }

echo "== candidate repos, key $(basename "$KEY")"
gput "$KEY" || exit 1
g "rpm --import /root/$(basename "$KEY")" && ok "key imported" || bad "rpm --import $(basename "$KEY")"
n=0
for url in "${cands[@]}"; do
  n=$((n + 1))
  z "ar-$n" ar -f -k -p 90 "$url" "candidate-$n" || { bad "zypper ar $url: $(tail -2 "$W/ar-$n.log" | tr '\n' ';')"; exit 1; }
done
# No --gpg-auto-import-keys: the candidate must be signed with the pinned key.
z ref-cand ref && ok "zypper ref: candidate metadata signed with the pinned key" \
  || { bad "zypper ref with the candidate: $(grep -iE 'signature|key|error' "$W/ref-cand.log" | head -3 | tr '\n' ';')"; exit 1; }
g "zypper -n --no-refresh lr -P -u" > "$W/repos.txt" 2>&1

echo "== install (as the installer: varanus-release first, then the product's list)"
t0=$(date +%s)
z release in -y --no-recommends --force-resolution varanus-release \
  && ok "switch to $(g "rpm -q varanus-release")" || { bad "switch to varanus-release: $(tail -3 "$W/release.log" | tr '\n' ';')"; exit 1; }
g "rpm -q openSUSE-release" >/dev/null 2>&1 && bad "openSUSE-release still installed" || ok "openSUSE-release removed"
# The cloud image has packages a fresh install never has (seen 2026-12-25): kernel-default-base,
# which conflicts with kernel-default, goes in the same transaction; openSUSE's branding
# packages are replaced by ours across vendors (--allow-vendor-change). On an empty root, as
# the installer's, no installed vendor exists to stick to. The update half keeps the vendor check.
drop=(); g "rpm -q kernel-default-base" >/dev/null 2>&1 && drop=('!kernel-default-base')
z install in --no-recommends --auto-agree-with-licenses --allow-vendor-change "${want[@]}" "${drop[@]}" \
  && ok "zypper install ($(( $(date +%s) - t0 )) s): $(grep -E '^[0-9]+ new packages? to install' "$W/install.log" | head -1)" \
  || { bad "zypper install: $(tail -5 "$W/install.log" | tr '\n' ';')"; exit 1; }
grep -qiE 'reject the key|trust the key|\[r/t/a|Signature verification failed' "$W/install.log" \
  && bad "a key question or signature failure in the install log" || ok "no key question"
for p in "${want[@]}"; do
  case $p in pattern:*) q="--whatprovides 'pattern() = ${p#pattern:}'" ;; *) q=$p ;; esac
  g "rpm -q $q" >/dev/null 2>&1 || bad "not installed: $p"
done
ok "the product's ${#want[@]} packages and patterns: checked (a FAIL above names any missing)"

echo "== where our packages came from"
# Cached candidate RPMs (keep-packages) by file name, and the installed packages with our vendor.
g "cd /var/cache/zypp/packages && find candidate-* -name '*.rpm' -printf '%f\n' | sort -u" > "$W/cached.txt"
g "rpm -qa --qf '%{VENDOR}\t%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}.rpm\n'" | awk -F'\t' -v v="$VENDOR" '$1 == v {print $2}' | sort > "$W/ours.txt"
nours=$(wc -l < "$W/ours.txt")
[ "$nours" -gt 0 ] && ok "$nours installed packages have our vendor" || bad "no installed package has vendor $VENDOR"
missing=$(comm -23 "$W/ours.txt" "$W/cached.txt")
[ -z "$missing" ] && ok "each of them is a file from the candidate repos" || bad "not from the candidate: $(tr '\n' ' ' <<<"$missing")"
g "cd /var/cache/zypp/packages && find candidate-* -name '*.rpm' -exec sha256sum {} + | sed 's|  candidate-[0-9]*/[^/]*/|  |' | sort -k2" > "$W/sha256-all.txt"
awk 'NR == FNR {want[$1]; next} $2 in want' "$W/ours.txt" "$W/sha256-all.txt" > "$W/sha256.txt"
[ "$(wc -l < "$W/sha256.txt")" = "$nours" ] && ok "sha256 of the $nours RPMs in $W/sha256.txt" \
  || bad "sha256.txt has $(wc -l < "$W/sha256.txt") lines, want $nours"
others=$(g "rpm -qa --qf '%{VENDOR}\n'" | grep -c 'johnny_swingdice' | tr -d ' ')
[ "$others" = "$nours" ] || bad "packages from our OBS home with another vendor string: $((others - nours))"
uname_r=$(g "rpm -q --provides kernel-cachyos | sed -n 's/^kernel-uname-r = //p'")
# The installer's first user is in wheel (sudo-policy-wheel-auth-self); SDDM preselects the only one.
g "useradd -m -G wheel $USERNAME && echo '$USERNAME:$USERPW' | chpasswd" && ok "test user $USERNAME" || bad "useradd $USERNAME"
[ "$(g systemctl get-default)" = graphical.target ] && ok "default target graphical.target" \
  || bad "default target: $(g systemctl get-default)"
if [ "$SB" = 1 ]; then
  g "mokutil --list-new 2>/dev/null | grep -q 'OBS Project'" && ok "kernel-cachyos %post queued the OBS cert" \
    || bad "the OBS cert is not queued for MOK enrollment"
fi

echo "== boot 2: reboot with no bootloader changes"
if [ "$SB" = 1 ]; then reboot_vm mok; else reboot_vm; fi || { bad "no ssh after the reboot"; exit 1; }
running=$(g uname -r)
[ "$running" = "$uname_r" ] && ok "booted kernel-cachyos $running by default" || bad "default boot is $running, not kernel-cachyos $uname_r"
if [ "$SB" = 1 ]; then
  grep -q 'SecureBoot enabled' <<<"$(g mokutil --sb-state)" && ok "SecureBoot enabled" || bad "SB state after the reboot: $(g mokutil --sb-state 2>&1)"
  g "mokutil --list-enrolled | grep -q 'OBS Project'" && ok "OBS cert enrolled in MOK" || bad "OBS cert not enrolled"
fi
state=$(g "systemctl is-system-running --wait" 2>/dev/null)
[ "$state" = running ] && ok "system running" \
  || { bad "system state: $state"; g "systemctl --failed --no-legend" | sed 's/^/    /'; }

if [ "$running" = "$uname_r" ]; then
  mapfile -t kmps < <(g "rpm -qa --qf '%{NAME}\n' '*-kmp-cachyos'" | sort)
  [ ${#kmps[@]} -gt 0 ] && ok "KMPs installed: ${kmps[*]}" || bad "no *-kmp-cachyos package installed"
  for name in "${kmps[@]}"; do
    for mod in $(g "rpm -ql $name | grep -E '/$uname_r/.*\\.ko(\\.[a-z]+)?\$' | xargs -rn1 basename | sed 's/\\.ko.*//'"); do
      out=$(g "modprobe $mod 2>&1"); rc=$?
      if [ $rc = 0 ]; then
        t=$(g "cat /sys/module/${mod//-/_}/taint")
        [[ $t != *E* ]] && ok "$name: modprobe $mod: loaded, signature accepted (taint '$t')" \
          || bad "$name: modprobe $mod: loaded unsigned (taint '$t')"
      elif grep -q 'No such device' <<<"$out"; then
        ok "$name: modprobe $mod: signature accepted, no hardware (ENODEV)"
      else
        bad "$name: modprobe $mod: $out"
      fi
    done
    g "rpm -ql $name | grep -qE '/$uname_r/.*\\.ko'" || bad "$name has no module for $uname_r"
  done
  g "journalctl -k -b | grep -iE 'LoadPin.*denied|module verification failed|Key was rejected'" | sed 's/^/    dmesg: /'
fi

echo "== desktop (task 2.2)"
if wait_for 180 greeter_up; then
  look_login boot2
  if wait_for 300 plasma_up; then
    ok "plasmashell runs as $USERNAME"
    sleep 20; shot desktop
  else
    bad "no plasmashell for $USERNAME after the login"; shot no-plasma
  fi
else
  bad "no SDDM greeter"; shot no-greeter
fi
command -v magick >/dev/null && for f in "$W"/*.ppm; do [ -e "$f" ] && magick "$f" "${f%.ppm}.png" && rm -f "$f"; done

echo "fails: $fails (logs and sha256.txt in $W)"
for f in "${failed[@]}"; do echo "  failed: $f"; done
exit "$fails"
