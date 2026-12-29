#!/bin/bash
# SPDX-License-Identifier: MIT
# varanus-hwcaps against real Tumbleweed repos (openspec/changes/archive/2026-12-29-add-hwcaps-tool task 2.3):
# onlyRequires on, the hwcaps pattern installed as zypp does on a v3 CPU; the list must
# match tests/hwcaps/test.sh's count, and `install` must leave nothing missing. A stub
# loader says v3 and v2, so the result doesn't depend on the build host's CPU.
# Mutates the container. The built RPM comes in on stdin as a tar:
#   tar -cC build-out/update . | tools/tw bash -c "$(cat tests/varanus-update/tw-test.sh)"
set -uo pipefail
cd /tmp || exit 1
mkdir -p in && tar -xC in
mkdir -p /etc/zypp/zypp.conf.d
printf '[main]\nsolver.onlyRequires = true\n' > /etc/zypp/zypp.conf.d/50-test.conf
zypper -q ref >/dev/null
zypper -n -q in patterns-glibc-hwcaps-x86_64_v3 >/dev/null 2>&1
# The count tests/hwcaps/test.sh reports, before varanus-update brings its own Requires.
rpm -qa --qf '%{NAME}\n' | sort > inst
zypper -q se -t package -- -x86-64-v3 | awk -F'|' 'NR>2{gsub(/ /,"",$2);print $2}' \
  | sed -n 's/-x86-64-v3$//p' | sort > bases
echo "[installed with a v3 copy, before] -> $(comm -12 inst bases | wc -l)"
zypper -n -q --no-gpg-checks in in/varanus-update-*.noarch.rpm >/dev/null || { echo "FAIL: install"; exit 1; }
rpm -qa --qf '%{NAME}\n' | sort > inst
expect=$(comm -12 inst bases | sed 's/$/-x86-64-v3/' | grep -vx -e libgcrypt-devel-x86-64-v3 \
  -e libpng16-devel-x86-64-v3 -e libpng16-compat-devel-x86-64-v3)
echo "[installed with a v3 copy, after varanus-update] -> $(wc -l <<<"$expect")"

printf '#!/bin/sh\nprintf "Subdirectories of glibc-hwcaps directories, in priority order:\\n  x86-64-v4\\n  x86-64-v3 (supported, searched)\\n  x86-64-v2 (supported, searched)\\n"\n' > ld
chmod 755 ld; export VARANUS_HWCAPS_LDSO=$PWD/ld
got=$(varanus-hwcaps --names)
echo "[varanus-hwcaps lists] -> $(wc -l <<<"$got")"
if [[ $(sort <<<"$got") == "$(sort <<<"$expect")" ]]; then echo "[same names as expected] -> yes"
else echo "[same names as expected] -> no"; diff <(sort <<<"$expect") <(sort <<<"$got"); fi
s=$(date +%s.%N); varanus-hwcaps --names >/dev/null; e=$(date +%s.%N)
echo "[list time] -> $(python3 -c "print(round($e-$s,2))") s"
varanus-hwcaps install -y >install.out 2>&1; echo "[install] -> exit $?"
echo "[list after install] -> '$(varanus-hwcaps --names | tr '\n' ' ')'"
echo "[copies installed] -> $(rpm -qa '*-x86-64-v3' | wc -l)"
