#!/bin/bash
# SPDX-License-Identifier: MIT
# varanus-hwcaps against a local repo of fake libraries and copies, with a stub loader
# (openspec/changes/archive/2026-12-29-add-hwcaps-tool tasks 2.2 and 5.2; spec optimized-libraries).
# Mutates the container. The built RPM comes in on stdin as a tar:
#   tools/local-build update
#   tar -cC build-out/update . | tools/tw bash -c "$(cat tests/varanus-update/finder-test.sh)"
# (Passed as arguments and stdin: on an SELinux host whose repo disk is unlabeled_t, a
# container can't read the bind mount.)
set -uo pipefail
cd /tmp || exit 1
fail=0
res() { echo "[$1] -> $2"; [[ $2 == "$3" ]] || { echo "  FAIL: want $3"; fail=1; }; }

mkdir -p in && tar -xC in
zypper -q ref >/dev/null
zypper -n -q --no-gpg-checks in in/varanus-update-*.noarch.rpm >/dev/null || { echo "FAIL: install varanus-update"; exit 1; }
zypper -q mr -d --all >/dev/null

# Fake packages: name version [Requires] [Supplements].
t=$(mktemp -d); mkdir -p "$t/SPECS" repo
mk() {
  { printf 'Name: %s\nVersion: %s\nRelease: 1\nSummary: fake\nLicense: MIT\n' "$1" "$2"
    [[ -n ${3:-} ]] && printf 'Requires: %s\n' "$3"
    [[ -n ${4:-} ]] && printf 'Supplements: %s\n' "$4"
    printf '%%description\nfake\n%%files\n'; } > "$t/SPECS/$1-$2.spec"
  rpmbuild -bb --define "_topdir $t" --define "_rpmdir $t/out" "$t/SPECS/$1-$2.spec" >/dev/null 2>&1
  cp "$t/out/x86_64/$1-$2-1.x86_64.rpm" repo/
}
copy() {  # base version level
  mk "$1-x86-64-v$3" "$2" "$1 = $2-1" "($1 = $2 and patterns-glibc-hwcaps-x86_64_v$3)"
}
for l in libfoo libbar libfake libqux; do mk "$l" 1.0; done
mk libnotinst 1.0
copy libfoo 1.0 3; copy libfoo 1.0 4; copy libbar 1.0 3; copy libnotinst 1.0 3
mk libfake-x86-64-v3 1.0 "libfake = 1.0-1"          # looks like a copy, no Supplements
mk libqux 2.0; copy libqux 2.0 3                     # copy only for a newer libqux
rpm -i repo/{libfoo,libbar,libfake,libqux}-1.0-1.x86_64.rpm
createrepo_c -q repo && zypper -q ar -G "$PWD/repo" fake >/dev/null && zypper -q ref fake >/dev/null

# Stub loaders (design D4).
loader() {
  printf '#!/bin/sh\ncat <<EOF\nSubdirectories of glibc-hwcaps directories, in priority order:\n' > "ld-$1"
  for l in 4 3 2; do
    if [[ $1 == *$l* ]]; then echo "  x86-64-v$l (supported, searched)"; else echo "  x86-64-v$l"; fi
  done >> "ld-$1"; echo EOF >> "ld-$1"; chmod 755 "ld-$1"
}
loader v32; loader v432
printf '#!/bin/sh\necho "no such list"\n' > ld-none; chmod 755 ld-none
export VARANUS_HWCAPS_LDSO=$PWD/ld-v32
names() { varanus-hwcaps --names 2>/dev/null | tr '\n' ' ' | sed 's/ $//'; }

# Listing, levels, look-alikes, version match.
res "list, v3 CPU" "$(names)" "libbar-x86-64-v3 libfoo-x86-64-v3"
res "list, v4 CPU" "$(VARANUS_HWCAPS_LDSO=$PWD/ld-v432 names)" "libbar-x86-64-v3 libfoo-x86-64-v3 libfoo-x86-64-v4"
res "list changes nothing" "$(rpm -qa '*-x86-64-v*' | wc -l)" "0"
res "list as nobody" "$(setpriv --reuid=65534 --regid=65534 --clear-groups varanus-hwcaps --names 2>&1 | tr '\n' ' ' | sed 's/ $//')" "libbar-x86-64-v3 libfoo-x86-64-v3"
out=$(VARANUS_HWCAPS_LDSO=$PWD/ld-none varanus-hwcaps install -y 2>&1); rc=$?
res "level unknown: install exit" "$rc" "0"
res "level unknown: says why" "$(grep -c "can't tell which optimized levels" <<<"$out")" "1"
res "level unknown: installed" "$(rpm -qa '*-x86-64-v*' | wc -l)" "0"

# Not root.
out=$(setpriv --reuid=65534 --regid=65534 --clear-groups varanus-hwcaps install -y 2>&1); rc=$?
res "install as nobody: exit" "$rc" "1"
res "install as nobody: says sudo" "$(grep -c 'run it with sudo' <<<"$out")" "1"
res "install as nobody: installed" "$(rpm -qa '*-x86-64-v*' | wc -l)" "0"

# Locks (design D5).
zypper -q al libbar-x86-64-v3 >/dev/null
res "one locked: list" "$(names)" "libfoo-x86-64-v3"
varanus-hwcaps install -y >/dev/null 2>&1
res "one locked: install" "$(rpm -qa --qf '%{NAME}\n' '*-x86-64-v*' | sort | tr '\n' ' ' | sed 's/ $//')" "libfoo-x86-64-v3"
zypper -q rl libbar-x86-64-v3 >/dev/null
zypper -q al '*-x86-64-v*' >/dev/null
res "all locked: list" "$(names)" ""
zypper -q rl '*-x86-64-v*' >/dev/null

# Install leaves nothing missing.
varanus-hwcaps install -y >/dev/null 2>&1; rc=$?
res "install: exit" "$rc" "0"
res "install: list after" "$(names)" ""
res "install: says nothing missing" "$(varanus-hwcaps 2>/dev/null)" "No optimized library copies are missing."

# 5.2: removing a library removes its copy; a version bump leaves no orphan copy.
zypper -n -q rm libfoo >/dev/null 2>&1
res "remove libfoo: copy left" "$(rpm -q libfoo-x86-64-v3 >/dev/null && echo yes || echo no)" "no"
mk libbar 2.0; copy libbar 2.0 3
createrepo_c -q --update repo && zypper -q ref fake >/dev/null
zypper -n -q up libbar >/dev/null 2>&1
res "libbar 1.0 -> 2.0: copies" "$(rpm -q --qf '%{NAME}-%{VERSION}\n' libbar-x86-64-v3)" "libbar-x86-64-v3-2.0"
res "libbar 1.0 -> 2.0: list" "$(names)" ""

echo "[finder test] -> $([[ $fail -eq 0 ]] && echo PASS || echo FAIL)"
exit "$fail"
