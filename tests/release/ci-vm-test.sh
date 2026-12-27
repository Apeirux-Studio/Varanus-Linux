#!/bin/bash
# SPDX-License-Identifier: MIT
# The release test (openspec/changes/archive/2026-12-26-add-release-flow design.md D4; decisions.md "Release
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
#   5. As the post script: drop the selinux pattern packages, run `varanus-secureboot default`.
#   5a. Each user pattern the product doesn't preselect (Heroic): `zypper --dry-run install
#      -t pattern`. A failure is a NOTE, never a FAIL: the cause is in Tumbleweed, and an
#      install with it unchecked still works (openspec/changes/archive/2026-12-27-add-heroic design.md D3).
#   5b. The optional controller KMPs, which users install by hand (task 8.4; decisions.md "KMP
#      install"): each one the candidate has a build of for its kernel-cachyos is installed,
#      as `zypper install <kmp>`; one with no such build gives a NOTE, never a FAIL.
#   6. Reboot, enroll the MOK over the QEMU monitor (kernel-default runs), reboot again, check
#      kernel-cachyos runs by default and each *-kmp-cachyos module loads or fails only with
#      "No such device".
# Desktop (task 2.2): a test user's login on SDDM's Varanus theme, Plasma's splash and
# plasmashell running (look_login, tests/installer/look-check.sh). Screenshots in $W.
# Update half (task 2.3): a second VM installs the same way from BASE_REPO (the last release),
# then its Varanus repos are replaced by the candidate and `zypper -n dup` runs: exit 0, no
# key question, no installed package changes vendor, our packages are the candidate's files.
# A BASE_REPO with no varanus-release (an empty :Release, before the first release) gives a
# NOTE and no FAIL.
# Not done here: the Brave pattern's post step (adds Brave's repo and app; a vendor's
# package, not ours). The pattern package itself is installed.
# Inputs:
#   CANDIDATE  repo URLs, space separated (default: :Testing). The guest reaches the host as 10.0.2.2.
#   SERVE=dir  serve dir on 127.0.0.1:$SERVE_PORT; with no CANDIDATE, each subdir of dir that has
#              repodata/repomd.xml is a candidate repo. E.g. SERVE=build-out/vm/varanus-mirror
#              (tests/installer/mirror-repos.py: the OBS repos with their signed metadata).
#   BASE_REPO  repo URLs of the last release (default: :Release; with SERVE and no CANDIDATE,
#              the served repos, so the update has nothing to do but must still pass).
#   FORCE_MISSING=pkg  test the test: a zypper lock in the install VM hides pkg as if the
#              candidate lacked it (the repos stay signed); the run must FAIL naming pkg.
#   FORCE_UNINSTALLABLE=pkg  test the test: a zypper lock on pkg before the dry runs (5a), so
#              a pattern that requires pkg gives the NOTE; the lock goes after them.
#   SECUREBOOT (default 1), W, PORT (the update VM uses PORT+1), KEEP=1 (leave the last VM
#   running), BASE and OVMF (tests/lib/vm.sh).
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
[ -n "$SERVE" ] && BASE_REPO=${BASE_REPO:-$CANDIDATE}
BASE_REPO=${BASE_REPO:-$OBS/Release/x86_64_v3/}
read -ra bases <<<"$BASE_REPO"
FORCE_MISSING=${FORCE_MISSING:-}
FORCE_UNINSTALLABLE=${FORCE_UNINSTALLABLE:-}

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
# The user patterns the product doesn't preselect (step 5a).
mapfile -t unchecked < <(python3 -I - installer/varanus.yaml <<'EOF'
import re, sys
text = open(sys.argv[1]).read()
m = re.search(r"^(\s*)user_patterns:\s*\n((?:\1\s+.*\n|\s*\n)+)", text, re.M)
for name, sel in re.findall(r"-\s*name:\s*(\S+)\s*\n\s*selected:\s*(\S+)", m.group(2) if m else ""):
    if sel != "true":
        print(name)
EOF
)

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
W0=$W
vm_start || exit 1
mkdir -p "$W"
if [ -n "$SERVE" ]; then
  python3 -m http.server --bind 127.0.0.1 --directory "$SERVE" "$SERVE_PORT" > "$W/serve.log" 2>&1 & srv=$!
fi
# shellcheck disable=SC2329  # run by the EXIT trap
cleanup() {
  # The summary, also after an early exit (a FAIL that stops the run).
  echo "run time: $((SECONDS / 60)) min $((SECONDS % 60)) s"
  echo "fails: $fails (logs and sha256.txt in $W0)"
  for f in "${failed[@]}"; do echo "  failed: $f"; done
  [ "$KEEP" = 1 ] && echo "VM left running: W=$W PORT=$PORT" || stop_vm
  # The install VM, if the update VM is the current one.
  [ "$KEEP" != 1 ] && [ -f "$W0/qemu.pid" ] && kill "$(cat "$W0/qemu.pid")" 2>/dev/null
  [ -n "$srv" ] && kill "$srv" 2>/dev/null
}
trap cleanup EXIT
# z <log> <zypper arguments>: zypper in the guest, its output to $W/<log>.log; zypper's exit code.
z() { local log=$1; shift; g "zypper -n $*" > "$W/$log.log" 2>&1; }

echo "== candidate: ${cands[*]}; secure boot: $SB"
echo "== base (last release): ${bases[*]}"
echo "== packages: ${want[*]}"

# install_set <tag> <url>...: in the current VM, install the product from the repos <url>
# (aliases <tag>-1, -2, ...) the way the installer does, then the post script's steps.
# Returns 2, with a NOTE, if the repos have no varanus-release (an empty :Release).
install_set() {
local tag=$1 n=0 t0 url; shift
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

echo "== $tag repos, key $(basename "$KEY")"
gput "$KEY" || exit 1
g "rpm --import /root/$(basename "$KEY")" && ok "key imported" || bad "rpm --import $(basename "$KEY")"
for url in "$@"; do
  n=$((n + 1))
  z "ar-$n" ar -f -k -p 90 "$url" "$tag-$n" || { bad "zypper ar $url: $(tail -2 "$W/ar-$n.log" | tr '\n' ';')"; exit 1; }
done
# No --gpg-auto-import-keys: the repos must be signed with the pinned key.
z "ref-$tag" ref && ok "zypper ref: $tag metadata signed with the pinned key" \
  || { bad "zypper ref with the $tag repos: $(grep -iE 'signature|key|error' "$W/ref-$tag.log" | head -3 | tr '\n' ';')"; exit 1; }
g "zypper -n --no-refresh lr -P -u" > "$W/repos.txt" 2>&1
local r; r=$(seq -f "$tag-%g" "$n" | paste -sd, -)
if ! g "zypper -n --no-refresh se -x -t package -r ${r//,/ -r } varanus-release" >/dev/null 2>&1; then
  echo "  NOTE the $tag repos have no varanus-release (nothing released yet): skipped"; return 2
fi
if [ "$tag" = candidate ] && [ -n "$FORCE_MISSING" ]; then
  z lock al "$FORCE_MISSING" && echo "  NOTE FORCE_MISSING: $FORCE_MISSING locked, as if the candidate lacked it"
fi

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
  || { bad "zypper install: $( { grep -E '^Problem|requires|nothing provides|providing|lock' "$W/install.log" | head -4; tail -2 "$W/install.log"; } | tr '\n' ';')"; exit 1; }
grep -qiE 'reject the key|trust the key|\[r/t/a|Signature verification failed' "$W/install.log" \
  && bad "a key question or signature failure in the install log" || ok "no key question"
# Patterns by their pattern() value: rpm --whatprovides can't match a versioned capability
# ("pattern() = x" finds nothing), so list the providers, as the post script's pattern_pkg does.
g "rpm -q --whatprovides 'pattern()' --qf '[%{=NAME} %{PROVIDENAME} %{PROVIDEVERSION}\n]'" 2>/dev/null \
  | awk '$2 == "pattern()" {print $3}' | sort -u > "$W/patterns.txt"
for p in "${want[@]}"; do
  case $p in
    pattern:*) grep -qxF "${p#pattern:}" "$W/patterns.txt" || bad "not installed: $p" ;;
    *) g "rpm -q $p" >/dev/null 2>&1 || bad "not installed: $p" ;;
  esac
done
ok "the product's ${#want[@]} packages and patterns: checked (a FAIL above names any missing)"
# As the post script (installer/varanus-post.sh steps 4 and 5): drop the selinux pattern
# packages (their contents stay, Required by varanus-base), and set the default boot kernel
# with varanus-secureboot (kernel-default while the cert is only queued).
# The cloud image also has patterns-base-base (requires minimal_base; seen 2026-12-25), which
# an installer's empty root never gets: it goes too.
pats="patterns-base-selinux patterns-base-minimal_base"
g "rpm -q patterns-base-base" >/dev/null 2>&1 && pats+=" patterns-base-base"
g "rpm -e $pats" && ok "selinux pattern packages removed" || bad "rpm -e $pats"
# Agama writes GRUB_DEFAULT=saved (docs/research/installer.md); the cloud image keeps
# Tumbleweed's GRUB_DEFAULT=0 (boot-default.md), where no default can be set. Do as Agama.
g "sed -i 's/^GRUB_DEFAULT=.*/GRUB_DEFAULT=saved/' /etc/default/grub && update-bootloader --refresh" > "$W/grub-saved.log" 2>&1 \
  && ok "GRUB_DEFAULT=saved, as Agama writes it" || bad "GRUB_DEFAULT=saved: $(tail -2 "$W/grub-saved.log" | tr '\n' ';')"
g "varanus-secureboot default" > "$W/secureboot-default.log" 2>&1 \
  && grep -q '^default: boot entry set to' "$W/secureboot-default.log" \
  && ok "varanus-secureboot $(grep '^default:' "$W/secureboot-default.log" | tr '\n' ' ')" \
  || bad "varanus-secureboot default: $(tail -2 "$W/secureboot-default.log" | tr '\n' ';')"
# The cloud image sets its own default target in /etc; an installer's empty root has none, so
# the vendor's (graphical.target) applies. Drop the image's link, as for kernel-default-base.
local img_target; img_target=$(g "readlink /etc/systemd/system/default.target")
[ -n "$img_target" ] && { echo "  NOTE the cloud image's default.target -> $img_target: removed"; g "rm -f /etc/systemd/system/default.target"; }
[ "$(g systemctl get-default)" = graphical.target ] && ok "default target graphical.target" \
  || bad "default target: $(g systemctl get-default)"
}

install_set candidate "${cands[@]}" || { bad "the candidate has no varanus-release"; exit 1; }
uname_r=$(g "rpm -q --provides kernel-cachyos | sed -n 's/^kernel-uname-r = //p'")

if [ ${#unchecked[@]} -gt 0 ]; then
  echo "== user patterns not preselected: dry run (${unchecked[*]})"
  [ -n "$FORCE_UNINSTALLABLE" ] && z lock-u al "$FORCE_UNINSTALLABLE" \
    && echo "  NOTE FORCE_UNINSTALLABLE: $FORCE_UNINSTALLABLE locked for the dry runs"
  for p in "${unchecked[@]}"; do
    if z "dryrun-$p" in --dry-run --no-recommends --auto-agree-with-licenses -t pattern "$p"; then
      ok "user pattern $p can be installed (dry run: $(grep -E '^[0-9]+ new packages? to install' "$W/dryrun-$p.log" | head -1))"
    else
      echo "  NOTE user pattern $p can't be installed now; a user who checks it gets zypper's problem: $(grep -E '^- |nothing provides|not found' "$W/dryrun-$p.log" | head -3 | tr '\n' ';')"
    fi
  done
  [ -n "$FORCE_UNINSTALLABLE" ] && z unlock-u rl "$FORCE_UNINSTALLABLE"
fi

echo "== optional controller KMPs (installed by hand; task 8.4)"
# A KMP built for uname_r 7.3.10-1-cachyos has version <upstream>_k7.3.10_1 (Factory's kmp
# naming). With none for this kernel, `zypper install` would pull an older kernel-cachyos
# the candidate doesn't have, or fail: the release must not wait on it (xone on 7.4).
kv=${uname_r%-cachyos}; kv=${kv//-/_}
cr=(); for i in $(seq "${#cands[@]}"); do cr+=(-r "candidate-$i"); done
optional=()
for k in xpadneo-kmp-cachyos xone-kmp-cachyos; do
  vers=$(g "zypper -n --no-refresh se -s -x -t package ${cr[*]} $k" 2>/dev/null \
    | awk -F'|' -v k="$k" '{gsub(/ /, "", $2); gsub(/ /, "", $4)} $2 == k {print $4}' | sort -u)
  if grep -q "_k${kv}-" <<<"$vers"; then
    optional+=("$k")
  else
    echo "  NOTE optional KMP $k: no build for $uname_r in the candidate (has: $(echo "${vers:-none}" | tr '\n' ' ')): not installed"
  fi
done
if [ ${#optional[@]} -gt 0 ]; then
  z optional in --no-recommends "${optional[@]}" \
    && ok "optional KMP by hand: zypper install ${optional[*]}" \
    || bad "optional KMP install: $( { grep -E '^Problem|requires|nothing provides|locked' "$W/optional.log" | head -4; tail -2 "$W/optional.log"; } | tr '\n' ';')"
  [ "$(g "rpm -q --provides kernel-cachyos | sed -n 's/^kernel-uname-r = //p'")" = "$uname_r" ] \
    && ok "kernel-cachyos unchanged by the optional KMPs ($uname_r)" || bad "the optional KMPs changed kernel-cachyos"
fi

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
# The installer's first user is in wheel (sudo-policy-wheel-auth-self); SDDM preselects the only one.
g "useradd -m -G wheel $USERNAME && echo '$USERNAME:$USERPW' | chpasswd" && ok "test user $USERNAME" || bad "useradd $USERNAME"
if [ "$SB" = 1 ]; then
  g "mokutil --list-new 2>/dev/null | grep -q 'OBS Project'" && ok "kernel-cachyos %post queued the OBS cert" \
    || bad "the OBS cert is not queued for MOK enrollment"
fi

# decisions.md "Default boot kernel", as tests/installer/agama-vm-test.sh: under Secure Boot
# the first boot enrolls the cert in MokManager and runs kernel-default; its
# varanus-secureboot-default unit then moves the default to kernel-cachyos for the next boot.
if [ "$SB" = 1 ]; then
  echo "== boot 2: MOK enrollment, kernel-default"
  reboot_vm mok || { bad "no ssh after the reboot"; exit 1; }
  running=$(g uname -r)
  [[ $running == *-default ]] && ok "first boot: kernel-default $running (cert not enrolled at install)" \
    || bad "first boot is $running, not kernel-default"
  grep -q 'SecureBoot enabled' <<<"$(g mokutil --sb-state)" && ok "SecureBoot enabled" || bad "SB state after the reboot: $(g mokutil --sb-state 2>&1)"
  g "mokutil --list-enrolled | grep -q 'OBS Project'" && ok "OBS cert enrolled in MOK" || bad "OBS cert not enrolled"
  g "systemctl is-system-running --wait" >/dev/null 2>&1
  echo "  unit: $(g "journalctl -b -u varanus-secureboot-default -o cat --no-pager | grep '^default:'" | tr '\n' ' ')"
  echo "== boot 3: the default after enrollment"
else
  echo "== boot 2: the default boot kernel"
fi
reboot_vm || { bad "no ssh after the reboot"; exit 1; }
running=$(g uname -r)
[ "$running" = "$uname_r" ] && ok "booted kernel-cachyos $running by default" || bad "default boot is $running, not kernel-cachyos $uname_r"
state=$(g "systemctl is-system-running --wait" 2>/dev/null)
[ "$state" = running ] && ok "system running" \
  || { bad "system state: $state"; g "systemctl --failed --no-legend" | sed 's/^/    /'; }

if [ "$running" = "$uname_r" ]; then
  mapfile -t kmps < <(g "rpm -qa --qf '%{NAME}\n' '*-kmp-cachyos'" | sort)
  if [ ${#kmps[@]} -gt 0 ]; then
    ok "KMPs installed: ${kmps[*]}"
  elif [ ${#optional[@]} -gt 0 ]; then
    bad "no *-kmp-cachyos package installed (the optional ones were)"
  else
    echo "  NOTE no *-kmp-cachyos installed: no optional KMP fits $uname_r, no NVIDIA driver"
  fi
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
  look_login cachyos
  if wait_for 300 plasma_up; then
    # Login to Plasma: the age of the user's systemd (started by the login) minus plasmashell's.
    ages=$(g "ps -u $USERNAME -o etimes=,comm=")
    lt=$(awk '$2 == "systemd" {print $1; exit}' <<<"$ages"); pt=$(awk '$2 == "plasmashell" {print $1; exit}' <<<"$ages")
    ok "plasmashell runs as $USERNAME, started $((lt - pt)) s after the login"
    sleep 20; shot desktop
  else
    bad "no plasmashell for $USERNAME after the login"; shot no-plasma
  fi
else
  bad "no SDDM greeter"; shot no-greeter
fi
command -v magick >/dev/null && for f in "$W"/*.ppm; do [ -e "$f" ] && magick "$f" "${f%.ppm}.png" && rm -f "$f"; done

echo "== update half (task 2.3): the last release, then the candidate"
# An empty :Release has no repomd.xml (OBS publishes no metadata for an empty repo; 404 seen
# 2026-12-25), so zypper can't refresh it: that is "nothing released yet", checked from here
# before a second VM is booted.
base_meta=0
for url in "${bases[@]}"; do
  u=${url//10.0.2.2/127.0.0.1}
  curl -fsS -o /dev/null --max-time 60 "${u%/}/repodata/repomd.xml" 2>/dev/null && base_meta=1
done
if [ "$base_meta" = 0 ]; then
  echo "  NOTE the base repos have no metadata (nothing released yet): update half skipped"
  exit "$fails"
fi
stop_vm   # the install VM; its logs stay in $W0, its disk goes (the runner's disk is small)
rm -f "$W0/disk.qcow2"
W=$W0/update PORT=$((PORT + 1))
vm_start || exit 1
trap cleanup EXIT
mkdir -p "$W"
install_set base "${bases[@]}"; rc=$?
if [ $rc = 0 ]; then
  echo "== update: the candidate replaces the base repos"
  for ((i = 1; i <= ${#bases[@]}; i++)); do z "rr-$i" rr "base-$i" || bad "zypper rr base-$i"; done
  n=0
  for url in "${cands[@]}"; do
    n=$((n + 1)); z "ar-cand-$n" ar -f -k -p 90 "$url" "candidate-$n" || bad "zypper ar $url"
  done
  z ref-cand ref || bad "zypper ref with the candidate: $(grep -iE 'signature|key|error' "$W/ref-cand.log" | head -3 | tr '\n' ';')"
  vendors() { g "rpm -qa --qf '%{NAME} %{VENDOR} %{VERSION}-%{RELEASE}\n' | sort"; }
  vendors > "$W/dup-before.txt"
  # As a user's update: no --allow-vendor-change, so vendor stickiness applies.
  g "zypper -n dup --no-recommends --auto-agree-with-licenses" > "$W/dup-cand.log" 2>&1; rc=$?
  echo "    zypper -n dup exit $rc; $(grep -E '^[0-9]+ packages? to (upgrade|install|remove|downgrade)|^Nothing to do' "$W/dup-cand.log" | tr '\n' ';')"
  # 102/103: done, a reboot or zypper restart needed (zypper's informational exits).
  case $rc in 0|102|103) ok "update: zypper dup finished (exit $rc)" ;; *) bad "update: zypper dup exit $rc: $(tail -3 "$W/dup-cand.log" | tr '\n' ';')" ;; esac
  grep -qiE 'reject the key|trust the key|\[r/t/a|Signature verification failed|^Problem' "$W/dup-cand.log" \
    && bad "update: a question or signature failure in the log" || ok "update: no question"
  vendors > "$W/dup-after.txt"
  changed=$(python3 -I - "$W/dup-before.txt" "$W/dup-after.txt" <<'EOF'
import sys
def load(p):
    d = {}
    for ln in open(p):
        parts = ln.split()
        if len(parts) >= 3:
            d.setdefault(parts[0], " ".join(parts[1:-1]))
    return d
b, a = load(sys.argv[1]), load(sys.argv[2])
print(" ".join(f"{n}: {b[n]} -> {a[n]};" for n in sorted(b) if n in a and a[n] != b[n]))
EOF
)
  [ -z "$changed" ] && ok "update: no installed package changed vendor" || bad "update: vendor changes: $changed"
  # Our installed packages must now be the candidate's builds: the files the install VM got.
  g "rpm -qa --qf '%{VENDOR}\t%{NAME}\t%{NAME}-%{VERSION}-%{RELEASE}.%{ARCH}.rpm\n'" |
    awk -F'\t' -v v="$VENDOR" '$1 == v {print $2 "\t" $3}' | sort -k2 > "$W/ours-named.txt"
  cut -f2 "$W/ours-named.txt" > "$W/ours.txt"
  # Kernels and KMPs are multiversion: dup installs the new build next to the old one,
  # which purge-kernels removes later (run 51982493863). An old build of such a package
  # is expected when the candidate's build of the same name is installed too.
  g "rpm -q --whatprovides 'multiversion(kernel)' --qf '%{NAME}\n' 2>/dev/null | sort -u" > "$W/multiversion.txt"
  # One line per installed file that isn't the candidate's: "kept <file>" or "stale <file>".
  awk -F'\t' 'FILENAME == ARGV[1] {cand[$0] = 1; next}
    FILENAME == ARGV[2] {mv[$0] = 1; next}
    {name[FNR] = $1; file[FNR] = $2; if ($2 in cand) has[$1] = 1}
    END {for (i in file) if (!(file[i] in cand))
      print ((name[i] in mv && name[i] in has) ? "kept " : "stale ") file[i]}' \
    "$W0/cached.txt" "$W/multiversion.txt" "$W/ours-named.txt" | sort > "$W/not-candidate.txt"
  kept=$(awk '$1 == "kept" {printf "%s ", $2}' "$W/not-candidate.txt")
  stale=$(awk '$1 == "stale" {printf "%s ", $2}' "$W/not-candidate.txt")
  [ -z "$kept" ] || echo "  NOTE update: old multiversion builds kept next to the candidate's: $kept"
  [ -z "$stale" ] && ok "update: our $(wc -l < "$W/ours.txt") packages are the candidate's files" \
    || bad "update: not the candidate's build: $stale"
elif [ $rc != 2 ]; then
  bad "update half: install from the base repos failed"
fi

# W stays the update VM's, so the EXIT trap stops it (and prints the summary).
exit "$fails"
