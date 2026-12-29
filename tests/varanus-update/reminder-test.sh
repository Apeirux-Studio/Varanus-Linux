#!/bin/bash
# SPDX-License-Identifier: MIT
# The commit plugin's reminder (openspec/changes/archive/2026-12-29-add-hwcaps-tool task 3.1, design D6) on real
# Tumbleweed repos with onlyRequires: shown on a terminal (a pty from `script`) when copies
# are missing, silent when none are or without a terminal, and never failing zypper, also
# when the finder hangs, crashes, or zypp's cache is broken. A stub loader says v3 and v2;
# the sudo line uses the real loader (sudo resets the environment), so it needs a v3 CPU.
# Mutates the container. The built RPM comes in on stdin as a tar:
#   tar -cC build-out/update . | tools/tw bash -c "$(cat tests/varanus-update/reminder-test.sh)"
set -uo pipefail
cd /tmp || exit 1
fail=0
res() { echo "[$1] -> $2"; [[ $2 == "$3" ]] || { echo "  FAIL: want $3"; fail=1; }; }
mkdir -p in && tar -xC in
mkdir -p /etc/zypp/zypp.conf.d
printf '[main]\nsolver.onlyRequires = true\n' > /etc/zypp/zypp.conf.d/50-test.conf
zypper -q ref >/dev/null
zypper -n -q in patterns-glibc-hwcaps-x86_64_v3 >/dev/null 2>&1
zypper -n -q --no-gpg-checks in in/varanus-update-*.noarch.rpm >/dev/null || { echo "FAIL: install"; exit 1; }
printf '#!/bin/sh\nprintf "Subdirectories of glibc-hwcaps directories, in priority order:\\n  x86-64-v4\\n  x86-64-v3 (supported, searched)\\n  x86-64-v2 (supported, searched)\\n"\n' > ld
chmod 755 ld; export VARANUS_HWCAPS_LDSO=$PWD/ld
varanus-hwcaps install -y >/dev/null 2>&1
note='optimized library cop'
pty() { script -qec "$1" out.tty >/dev/null 2>&1; rc=$?; tr -d '\r' < out.tty | grep -v '^Script ' > out; return $rc; }
last() { grep -v '^$' out | tail -1; }
# Small packages not installed yet, one per transaction below.
pk=(); for c in tree zip unzip nano joe mc lynx cpio pv; do rpm -q "$c" >/dev/null || pk+=("$c"); done
[[ ${#pk[@]} -ge 6 ]] || { echo "FAIL: need 6 packages not installed, have ${pk[*]}"; exit 1; }

pty "zypper -n in ${pk[0]}"; rc=$?
res "nothing missing: exit" "$rc" "0"
res "nothing missing: note" "$(grep -c "$note" out)" "0"

pty "zypper -n in libFLAC++11"; rc=$?
res "libFLAC++11: exit" "$rc" "0"
n=$(varanus-hwcaps --names | wc -l)  # libFLAC++11 also brings libFLAC14
res "libFLAC++11: missing" "$n" "2"
res "libFLAC++11: last line" "$(last)" "$n optimized library copies are available for this CPU: sudo varanus-hwcaps install"
res "libFLAC++11: copy installed" "$(rpm -q libFLAC++11-x86-64-v3 >/dev/null && echo yes || echo no)" "no"

zypper -n in "${pk[1]}" > out 2>&1; rc=$?
res "no terminal: exit" "$rc" "0"
res "no terminal: note" "$(grep -c "$note" out)" "0"

pty "sudo zypper -n in ${pk[2]}"; rc=$?
res "sudo, real loader: exit" "$rc" "0"
res "sudo, real loader: note" "$(grep -c "^$n $note" out)" "1"

# Failure paths: the transaction still succeeds.
printf '#!/bin/sh\nsleep 30\n' > ld-hang; chmod 755 ld-hang
s=$(date +%s); VARANUS_HWCAPS_LDSO=$PWD/ld-hang pty "zypper -n in ${pk[3]}"; rc=$?; e=$(date +%s)
res "loader hangs: exit" "$rc" "0"
res "loader hangs: under 15 s" "$(( e - s < 15 ? 1 : 0 ))" "1"
m=/usr/share/varanus-update/varanus_hwcaps.py; cp "$m" m.bak
echo 'raise RuntimeError("probe crash")' > "$m"
pty "zypper -n in ${pk[4]}"; rc=$?
res "finder crashes: exit" "$rc" "0"
res "finder crashes: logged" "$(grep -c 'varanus-hwcaps-reminder: RuntimeError: probe crash' /var/log/zypper.log)" "1"
cp m.bak "$m"
head -c 4096 /dev/urandom > /var/cache/zypp/solv/repo-oss/solv
pty "zypper -n --no-refresh in ${pk[5]}"; rc=$?
res "broken solv cache: exit" "$rc" "0"

echo "[reminder test] -> $([[ $fail -eq 0 ]] && echo PASS || echo FAIL)"
exit "$fail"
