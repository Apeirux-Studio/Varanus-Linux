#!/bin/bash
# SPDX-License-Identifier: MIT
# Experiment for the move to `:Release` (docs/decisions.md "Release flow", 2026-12-24): the
# varanus service's index changes from three repos (core, gaming, kernel) to one (release), as a
# varanus-repos update would ship it. Questions:
# 1. On the next plain `zypper -n up` (no `refresh-services` by hand), are the three old repos and
#    their .repo files removed and the new one added, with no question?
# 2. A package installed from the old repos in a newer build than the release repo has (built after
#    the last release): what do `zypper up` and `zypper dup` do with it? The others are the same
#    build in both: does anything get reinstalled?
# 3. Does `zypper -n ref` alone also apply the new index?
# Offline after the first package install: local repos signed with a throwaway key stand in for
# OBS. Run from the repo root:
#   docker run --rm --security-opt label=disable -v "$PWD/tests/repos:/t:ro" opensuse/tumbleweed bash /t/service-move-test.sh
# shellcheck disable=SC2015  # `A && B || fail`: either step failing is a setup failure; the rest only echo
set -uo pipefail
zypper -n -q --gpg-auto-import-keys ref >/dev/null
zypper -n -q in -y --no-recommends rpm-build createrepo_c gpg2 >/dev/null 2>&1 ||
  { echo "[setup] -> FAIL: tools"; exit 1; }
zypper -n -q mr -d --all >/dev/null

export GNUPGHOME=/g; mkdir -m700 /g
gpg -q --batch --passphrase '' --quick-gen-key "obs-standin <o@example.invalid>" rsa2048 sign never 2>/dev/null
fpr=$(gpg --with-colons --list-keys obs-standin | awk -F: '/^fpr/ {print $10; exit}')
keyfile=/usr/lib/rpm/gnupg/keys/obs-standin.asc
gpg --armor --export "$fpr" > "$keyfile"
rpm --import "$keyfile"

# pkg <name> <version>: build a signed noarch RPM into /rpms.
pkg() {
  mkdir -p /b/SPECS /rpms
  printf 'Name: %s\nVersion: %s\nRelease: 1.1\nSummary: test\nLicense: MIT\nBuildArch: noarch\n%%description\ntest\n%%files\n' \
    "$1" "$2" > "/b/SPECS/$1-$2.spec"
  rpmbuild -bb -D '_topdir /b' -D '_rpmdir /rpms' "/b/SPECS/$1-$2.spec" >/dev/null 2>&1 &&
    rpmsign --addsign -D "_gpg_name $fpr" /rpms/noarch/"$1-$2"-*.rpm >/dev/null 2>&1 ||
    { echo "[setup] -> FAIL: $1-$2"; exit 1; }
}
# repo <dir> <rpm file names...>: a signed createrepo_c repo holding those RPMs (same bytes).
repo() {
  local d=/srv/x86_64_v3/$1; shift
  mkdir -p "$d"; for f in "$@"; do cp /rpms/noarch/"$f"-*.rpm "$d/"; done
  createrepo_c -q "$d" &&
    gpg -q --batch -u "$fpr" --armor --detach-sign -o "$d/repodata/repomd.xml.asc" "$d/repodata/repomd.xml" &&
    gpg --armor --export "$fpr" > "$d/repodata/repomd.xml.key" || { echo "[setup] -> FAIL: repo $d"; exit 1; }
}
pkg base-a 1; pkg base-a 2; pkg game-g 1; pkg kern-k 1
repo core base-a-1 base-a-2      # base-a 2 built after the last release
repo gaming game-g-1
repo kernel kern-k-1
repo release base-a-1 game-g-1 kern-k-1

echo x86_64_v3 > /etc/zypp/vars.d/varanus_repo_dir
svc=/usr/share/zypp/local/service/varanus
mkdir -p "$svc/repo"
# index <alias...>: write the service's repoindex.xml with those repos, as the package would.
index() {
  { echo '<repoindex ttl="0">'
    for a in "$@"; do
      echo "<repo url=\"dir:/srv/\${varanus_repo_dir}/$a\" gpgkey=\"file://$keyfile\" alias=\"$a\" name=\"Varanus $a\" enabled=\"true\" autorefresh=\"true\"/>"
    done
    echo '</repoindex>'; } > "$svc/repo/repoindex.xml"
}
repos() { zypper -n --no-refresh lr 2>/dev/null | grep -o 'varanus:[a-z]*' | sort -u | tr '\n' ' '; }
files() { find /etc/zypp/repos.d -name 'varanus*' -printf '%f ' | tr -s ' '; }
inst() { rpm -q base-a game-g kern-k --qf '%{NAME}-%{VERSION}-%{RELEASE} ' 2>/dev/null; }
pkgids() { rpm -q base-a game-g kern-k --qf '%{INSTALLTID} ' 2>/dev/null; }

index core gaming kernel
zypper -n -q addservice "$svc" varanus >/dev/null 2>&1 && zypper -n -q refresh-services >/dev/null 2>&1 &&
  zypper -n -q ref >/dev/null 2>&1 || { echo "[setup] -> FAIL: service"; exit 1; }
zypper -n -q in base-a game-g kern-k >/dev/null 2>&1 || { echo "[setup] -> FAIL: install"; exit 1; }
echo "[before] -> repos: $(repos); files: $(files); installed: $(inst)"
tids=$(pkgids)
cp -a /etc/zypp /etc/zypp.before

# 1, 2 (up). The index moves to the single repo; the next command a user runs is `zypper up`.
sleep 2; index release
out=$(zypper -n up 2>&1); rc=$?
echo "[up after the index change] -> exit $rc; question: $(grep -c -i 'trust\|continue?' <<<"$out"); repos: $(repos); files: $(files)"
echo "[up: installed] -> $(inst); reinstalled: $([ "$(pkgids)" = "$tids" ] && echo none || echo some)"
grep -i 'not available\|orphan\|downgrad\|removing repository\|adding repository\|service' <<<"$out" | sed 's/^/    | /'

# 2 (dup). What a Tumbleweed user runs.
out=$(zypper -n dup 2>&1); rc=$?
echo "[dup] -> exit $rc; installed: $(inst)"
grep -i 'downgrad\|reinstall\|not available\|orphan\|package.*to' <<<"$out" | head -8 | sed 's/^/    | /'
echo "[dup: game-g, kern-k reinstalled] -> $( [ "$(rpm -q game-g kern-k --qf '%{INSTALLTID} ')" = "$(cut -d' ' -f2- <<<"$tids")" ] && echo no || echo yes)"

# 3. Back to the three repos, then `zypper -n ref` alone after the index change.
rm -rf /etc/zypp; cp -a /etc/zypp.before /etc/zypp; zypper -n -q clean -a >/dev/null 2>&1
index core gaming kernel; zypper -n -q refresh-services >/dev/null 2>&1
echo "[reset] -> repos: $(repos)"
sleep 2; index release
out=$(zypper -n ref 2>&1); rc=$?
echo "[ref after the index change] -> exit $rc; repos: $(repos); files: $(files)"
