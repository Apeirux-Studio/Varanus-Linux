#!/bin/bash
# SPDX-License-Identifier: MIT
# How Tumbleweed's glibc-hwcaps copies (<pkg>-x86-64-vN) behave under solver.onlyRequires,
# and what metadata identifies them (docs/research/hwcaps.md). Mutates the container.
#   tools/tw bash -c "$(cat tests/hwcaps/test.sh)"
# (On an SELinux host whose repo disk is unlabeled_t, a container can't read the bind
# mount, so the script is passed as an argument instead of a path.)
set -uo pipefail
mkdir -p /etc/zypp/zypp.conf.d
printf '[main]\nsolver.onlyRequires = true\n' > /etc/zypp/zypp.conf.d/50-test.conf
zypper -q ref >/dev/null

names() { zypper -q se -t package -- "$1" | awk -F'|' 'NR>2{gsub(/ /,"",$2);print $2}'; }
for l in v2 v3 v4; do echo "[packages -x86-64-$l] -> $(names "-x86-64-$l" | grep -c -- "-x86-64-$l\$")"; done
echo "[hwcaps patterns] -> $(names patterns-glibc-hwcaps | tr '\n' ' ')"
echo "[pattern Supplements] -> $(zypper -q info --supplements patterns-glibc-hwcaps-x86_64_v3 | sed -n 's/^Supplements *: *//p')"
echo "[libzstd1-x86-64-v3 Supplements] -> $(zypper -q info --supplements libzstd1-x86-64-v3 | sed -n 's/^Supplements *: *//p')"
echo "[se --supplements pattern] -> $(zypper -q se -t package --supplements patterns-glibc-hwcaps-x86_64_v3 2>&1 | grep -c -- '-x86-64-v3') matches"

zypper -n -q in patterns-glibc-hwcaps-x86_64_v3 >/dev/null 2>&1
echo "[pattern installed] -> $(rpm -q patterns-glibc-hwcaps-x86_64_v3)"

rpm -qa --qf '%{NAME}\n' | sort > /tmp/inst
names -x86-64-v3 | sed 's/-x86-64-v3$//' | sort > /tmp/bases
echo "[installed with a v3 copy available] -> $(comm -12 /tmp/inst /tmp/bases | wc -l), v3 copies installed: $(grep -c -- '-x86-64-v3$' /tmp/inst)"

# A library installed later: does onlyRequires bring its v3 copy?
lib=$(comm -13 /tmp/inst /tmp/bases | grep '^lib' | head -1)
plan=$(zypper -n in --dry-run "$lib" 2>&1 | sed -n '/NEW package/,/^$/{/NEW package/d;p}')
echo "[later install of $lib, onlyRequires] -> v3 copy in plan: $(grep -q -- "$lib-x86-64-v3" <<<"$plan" && echo yes || echo no)"
# Control: the same install as stock Tumbleweed (Recommends on).
plan=$(zypper -n --no-refresh in --dry-run --recommends "$lib" 2>&1 | sed -n '/NEW package/,/^$/{/NEW package/d;p}')
echo "[later install of $lib, --recommends] -> v3 copy in plan: $(grep -q -- "$lib-x86-64-v3" <<<"$plan" && echo yes || echo no)"

# install-new-recommends: does it add the v3 copies of installed libraries?
plan=$(zypper -n inr --dry-run 2>&1 | sed -n '/NEW package/,/^$/{/NEW package/d;p}')
echo "[zypper inr] -> $(tr ' ' '\n' <<<"$plan" | grep -c '^[a-zA-Z0-9]') new packages, $(grep -o -- '[^ ]*-x86-64-v3' <<<"$plan" | wc -l) of them v3 copies"
