#!/bin/bash
# SPDX-License-Identifier: MIT
# varanus-update (openspec/changes/archive/2026-12-29-add-hwcaps-tool task 3.2, design D8; spec system-update)
# against a local repo only: an installed probe package with a newer version in the repo
# (so dup has work), a fake library and its copy, and a copy that can't be installed.
# Last, every command docs/user/updating.md shows runs as written (task 3.3).
# Mutates the container. The built RPM and the guide come in on stdin as a tar:
#   tar -c -C build-out/update . -C "$PWD/docs/user" updating.md \
#     | tools/tw bash -c "$(cat tests/varanus-update/update-test.sh)"
set -uo pipefail
cd /tmp || exit 1
fail=0
res() { echo "[$1] -> $2"; [[ $2 == "$3" ]] || { echo "  FAIL: want $3"; fail=1; }; }
mkdir -p in && tar -xC in
zypper -q ref >/dev/null
zypper -n -q --no-gpg-checks in in/varanus-update-*.noarch.rpm >/dev/null || { echo "FAIL: install"; exit 1; }
zypper -q mr -d --all >/dev/null

t=$(mktemp -d); mkdir -p "$t/SPECS" repo
mk() {  # name version [Requires] [Supplements]
  { printf 'Name: %s\nVersion: %s\nRelease: 1\nSummary: fake\nLicense: MIT\n' "$1" "$2"
    [[ -n ${3:-} ]] && printf 'Requires: %s\n' "$3"
    [[ -n ${4:-} ]] && printf 'Supplements: %s\n' "$4"
    printf '%%description\nfake\n%%files\n'; } > "$t/SPECS/$1-$2.spec"
  rpmbuild -bb --define "_topdir $t" --define "_rpmdir $t/out" "$t/SPECS/$1-$2.spec" >/dev/null 2>&1
  cp "$t/out/x86_64/$1-$2-1.x86_64.rpm" repo/
}
copy() { mk "$1-x86-64-v3" "$2" "$1 = $2-1${3:+, $3}" "($1 = $2 and patterns-glibc-hwcaps-x86_64_v3)"; }
mk zzprobe 1; mk libfoo 1.0; mk libbad 1.0
rpm -i repo/zzprobe-1-1.x86_64.rpm repo/libfoo-1.0-1.x86_64.rpm repo/libbad-1.0-1.x86_64.rpm
rm repo/zzprobe-1-1.x86_64.rpm
mk zzprobe 2; copy libfoo 1.0; copy libbad 1.0 no-such-capability
createrepo_c -q repo && zypper -q ar -G -f "$PWD/repo" fake >/dev/null  # -f: plain dup sees each new zzprobe
printf '#!/bin/sh\nprintf "Subdirectories of glibc-hwcaps directories, in priority order:\\n  x86-64-v4\\n  x86-64-v3 (supported, searched)\\n"\n' > ld
chmod 755 ld; export VARANUS_HWCAPS_LDSO=$PWD/ld
ver() { rpm -q --qf '%{VERSION}' zzprobe; }
has() { rpm -q "$1" >/dev/null && echo yes || echo no; }

# The user answers no: nothing after dup runs, zypper's code comes back.
echo n | varanus-update > out 2>&1; rc=$?
res "answer n: exit" "$rc" "4"
res "answer n: zzprobe" "$(ver)" "1"
res "answer n: copy installed" "$(has libfoo-x86-64-v3)" "no"

# dup succeeds, the copies step fails (libbad's copy needs a missing capability).
varanus-update -y > out 2>&1; rc=$?
res "copies fail: exit (dup's)" "$rc" "0"
res "copies fail: zzprobe" "$(ver)" "2"
res "copies fail: says so" "$(grep -c "optimized library copies weren't installed. Retry with: sudo varanus-hwcaps install" out)" "1"

# Without the broken copy: dup, then the copies.
rpm -e libbad
mk zzprobe 3; createrepo_c -q --update repo
varanus-update -y > out 2>&1; rc=$?
res "update: exit" "$rc" "0"
res "update: zzprobe" "$(ver)" "3"
res "update: copy installed" "$(has libfoo-x86-64-v3)" "yes"
res "update: list after" "$(varanus-hwcaps --names)" ""

# Not root: re-runs through sudo; without sudo rights nothing runs.
useradd -m tester && echo 'tester ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/tester
mk zzprobe 4; createrepo_c -q --update repo
su - tester -c 'varanus-update -y' > out 2>&1; rc=$?
res "via sudo: exit" "$rc" "0"
res "via sudo: zzprobe" "$(ver)" "4"
useradd -m nosudo
mk zzprobe 5; createrepo_c -q --update repo
su - nosudo -c 'varanus-update -y' > out 2>&1 </dev/null; rc=$?
res "not authorized: exit non-zero" "$(( rc != 0 ))" "1"
res "not authorized: zzprobe" "$(ver)" "4"

# docs/user/updating.md: the commands in its code blocks, then the inline ones, as tester
# at a terminal (a pty from `script`; through sudo, piped answers reach zypper as EOF),
# answering y to zypper's questions. A newer zzprobe each time, so dup has work; each command
# that runs dup must leave it installed. `su --pty`: plain `su -c` runs the command in a new
# session with no controlling terminal, and zypper under sudo then reads EOF at once.
mapfile -t cmds < <(awk '/^```/{f=!f; next} f && /^(sudo|varanus)/' in/updating.md)
cmds+=("sudo varanus-update -y" "sudo zypper dup")
res "guide: commands found" "${#cmds[@]}" "9"
answer() {
  local asked=0 n
  for _ in $(seq 600); do
    grep -q '^Script done' out 2>/dev/null && return
    n=$(grep -c 'Continue? \[y/n' out 2>/dev/null)
    if [[ ${n:-0} -gt $asked ]]; then asked=$n; printf 'y\n'; fi
    sleep 0.5
  done
}
v=5
for c in "${cmds[@]}"; do
  grep -qF -- "$c" in/updating.md || { echo "  FAIL: not in the guide: $c"; fail=1; }
  v=$((v + 1)); mk zzprobe "$v"; createrepo_c -q --update repo
  # Answer y each time zypper asks, after it asks (earlier input is lost), never with `yes`:
  # script buffers whatever the child doesn't read, and an endless input filled the host's
  # RAM (2026-12-29). Bounded: 300 s, then the feeder and script stop. script needs -f:
  # without it the log stays empty until script ends, the feeder never sees the question, and
  # zypper reads EOF when the feeder gives up.
  rm -f out
  answer | timeout 300 script -qfec "su - tester --pty -c $(printf %q "$c")" out >/dev/null 2>&1
  rc=${PIPESTATUS[1]}
  res "guide: $c" "$rc" "0"; [[ $rc -eq 0 ]] || tail -15 out
  if [[ $c == *varanus-update* || $c == *"zypper dup"* ]]; then res "guide: $c: zzprobe" "$(ver)" "$v"; fi
done

echo "[update test] -> $([[ $fail -eq 0 ]] && echo PASS || echo FAIL)"
exit "$fail"
