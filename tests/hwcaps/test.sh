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

# --- add-hwcaps-tool findings (openspec/changes/archive/2026-12-29-add-hwcaps-tool, tasks 1.2 to 1.4) ---
cd /tmp || exit 1
# 1.2 Lock file: what `zypper addlock` writes for an exact name and for a glob.
zypper -q al libzstd1-x86-64-v3 >/dev/null; zypper -q al '*-x86-64-v*' >/dev/null
zypper -q al 'libbz2-1-x86-64-v3 < 99' >/dev/null; zypper -q al -r repo-oss liblz4-1-x86-64-v3 >/dev/null
awk 'BEGIN{RS="";FS="\n"} {l=""; for(i=1;i<=NF;i++) if($i!~/^#/) l=l (l?"; ":"") $i; print "[lock block] -> " l}' /etc/zypp/locks
zypper -q cl >/dev/null; rm -f /etc/zypp/locks

# 1.3 `zypper dup` exit code when the user answers no: a local repo with v2 of a package
# that is installed at v1, so dup has something to do.
r=$(mktemp -d); mkdir -p "$r"/{SPECS,repo}
for v in 1 2; do
  printf 'Name: zz-dup-probe\nVersion: %s\nRelease: 0\nSummary: p\nLicense: MIT\nBuildArch: noarch\n%%description\np\n%%files\n' "$v" > "$r/SPECS/p$v.spec"
  rpmbuild -bb --define "_topdir $r" --define "_rpmdir $r/out$v" "$r/SPECS/p$v.spec" >/dev/null 2>&1
done
rpm -i "$r"/out1/noarch/*.rpm
cp "$r"/out2/noarch/*.rpm "$r/repo/"; createrepo_c -q "$r/repo"
zypper -q ar -G "$r/repo" zzprobe >/dev/null; zypper -q ref zzprobe >/dev/null
echo n | zypper dup --from zzprobe >/dev/null 2>&1; echo "[dup, answer n] -> $?"
zypper -q rr zzprobe >/dev/null; rpm -e zz-dup-probe

# 1.4 Every copy follows design D3, read through python3-solv from the zypp cache: name
# <pkg>-x86-64-vN, Supplements naming both <pkg> and patterns-glibc-hwcaps-x86_64_vN.
zypper -n -q in python3-solv >/dev/null 2>&1
python3 -I - <<'EOF'
import configparser, glob, re, solv
pool = solv.Pool(); pool.setarch()
for f in glob.glob('/etc/zypp/repos.d/*.repo'):
    c = configparser.ConfigParser(interpolation=None); c.read(f)
    for alias in c.sections():
        if c[alias].get('enabled', '0') == '1':
            r = pool.add_repo(alias)
            r.add_solv('/var/cache/zypp/solv/%s/solv' % alias)
pool.createwhatprovides()
seen, good, bad = set(), 0, []
for s in pool.solvables_iter():
    m = re.fullmatch(r'(.+)-x86-64-v(\d)', s.name)
    if not m or s.arch in ('src', 'nosrc') or s.name in seen:
        continue
    seen.add(s.name)
    toks = set()
    for d in s.lookup_deparray(solv.SOLVABLE_SUPPLEMENTS):
        toks |= set(re.split(r'[\s()]+', str(d)))
    if m.group(1) in toks and 'patterns-glibc-hwcaps-x86_64_v' + m.group(2) in toks:
        good += 1
    else:
        bad.append('%s: %s' % (s.name, [str(d) for d in s.lookup_deparray(solv.SOLVABLE_SUPPLEMENTS)]))
print('[copies matching D3] -> %d/%d' % (good, len(seen)))
for b in bad:
    print('[not matching D3] -> ' + b)
EOF
