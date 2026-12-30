#!/bin/bash
# SPDX-License-Identifier: MIT
# What does zypper do when a Tumbleweed repo's repomd.xml names a file its mirror lacks?
# (openspec/changes/archive/2026-12-27-retry-vendor-install task 1.1, design.md D1 a and c;
# docs/research/installer-app-selection.md "Vendor install retry")
#   a) Does `zypper -n install` drop the repo, or use the metadata it has cached from before?
#   c) With a mirror list of two, does zypper (or a second run) take the other mirror?
# Run from the repo root, in a throwaway container (about 2 minutes):
#   docker run --rm --security-opt label=disable -v "$PWD/tests/installer:/t:ro" opensuse/tumbleweed bash /t/vendor-fallback-exp.sh
# download.opensuse.org is mapped to 127.0.0.1, where vendor-fallback-mirror.py plays
# MirrorCache: it serves repomd.xml, lists mirrors in ?mirrorlist and 302s every other file to
# one mirror. Snapshot snap1 holds fake-a; snap2 adds fake-b and an appdata-icons file, which
# the lagging mirror (8001) lacks, as mirror.siena.edu lacked it on 2026-12-26.
# Each case runs `zypper -n install --no-recommends`, as post step 6a does (autorefresh on).
# Prints one line per case: "[case] -> exit, installed, repodata GETs per port and status".
set -uo pipefail

zypper -n -q in -y rpm-build createrepo_c python3 >/dev/null || { echo "setup failed"; exit 1; }
echo "zypper $(rpm -q --qf '%{VERSION}' zypper), libzypp $(rpm -q --qf '%{VERSION}' libzypp)"

# --- two snapshots of a small unsigned repo
rb=/tmp/rb
mkdir -p "$rb/SPECS"
for p in a b; do
  cat >"$rb/SPECS/fake-$p.spec" <<EOF
Name: fake-$p
Version: 1
Release: 1
Summary: test payload
License: MIT
BuildArch: noarch
%description
payload
%install
mkdir -p %{buildroot}/usr/share/fake
echo $p > %{buildroot}/usr/share/fake/$p
%files
/usr/share/fake/$p
EOF
  rpmbuild -bb --quiet --define "_topdir $rb" "$rb/SPECS/fake-$p.spec" >/dev/null 2>&1 ||
    { echo "rpmbuild fake-$p failed"; exit 1; }
done
mkdir -p /srv/snap1/repo /srv/snap2/repo
cp "$rb"/RPMS/noarch/fake-a-*.rpm /srv/snap1/repo/
cp "$rb"/RPMS/noarch/fake-*.rpm /srv/snap2/repo/
createrepo_c -q /srv/snap1/repo >/dev/null
createrepo_c -q /srv/snap2/repo >/dev/null
mkdir -p /tmp/icons/64x64 && echo icon >/tmp/icons/64x64/fake-b.png
tar -C /tmp/icons -czf /tmp/appdata-icons.tar.gz .
modifyrepo_c --mdtype=appdata-icons /tmp/appdata-icons.tar.gz /srv/snap2/repo/repodata >/dev/null
icons=$(basename /srv/snap2/repo/repodata/*appdata-icons*)
# Mirrors hold both snapshots' files (repodata names carry their checksum, so none collide),
# as a mirror keeps the old files for a while; the lagging one lacks snap2's appdata-icons.
for pool in pool-good pool-lag; do
  mkdir -p "/srv/$pool/repo/repodata"
  cp /srv/snap2/repo/*.rpm "/srv/$pool/repo/"
  for f in /srv/snap1/repo/repodata/* /srv/snap2/repo/repodata/*; do
    [ "${f##*/}" = repomd.xml ] || cp -f "$f" "/srv/$pool/repo/repodata/"
  done
done
rm -f "/srv/pool-lag/repo/repodata/$icons"

zypper -n -q mr -da >/dev/null
echo "127.0.0.1 download.opensuse.org" >>/etc/hosts
cat >/etc/zypp/repos.d/fake.repo <<EOF
[fake]
name=fake
enabled=1
autorefresh=1
baseurl=http://download.opensuse.org/repo/
gpgcheck=0
repo_gpgcheck=0
pkg_gpgcheck=0
EOF

st=/tmp/state
mkdir -p $st
set_state() { echo "$1" >$st/snap; echo "$2" >$st/redirect; echo "$3" >$st/mirrors; }
set_state snap2 8002 8002
: >/tmp/req.log
python3 -I /t/vendor-fallback-mirror.py $st /tmp/req.log &
srv=$!
trap 'kill $srv 2>/dev/null' EXIT
for _ in $(seq 1 20); do
  curl -sf -o /dev/null http://download.opensuse.org/repo/repodata/repomd.xml && break
  sleep 0.5
done

fresh() { rpm -qa 'fake-*' | xargs -r rpm -e; rm -rf /var/cache/zypp/* /var/log/zypper.log; : >/tmp/req.log; }
# $1 = case name, $2 = package; prints the result line, keeps zypper's output in /tmp/out-<case>
try() {
  local name=$1 pkg=$2 rc inst per
  : >/tmp/req.log
  # shellcheck disable=SC2086  # NOREF is empty or one option
  zypper -n ${NOREF:-} --no-gpg-checks install -y --no-recommends "$pkg" >"/tmp/out-$name" 2>&1
  rc=$?
  inst=$(rpm -qa --qf '%{NAME} ' 'fake-*')
  per=$(grep -E '/repodata/' /tmp/req.log | grep -v repomd | awk '{print $1":"$2}' |
        sort | uniq -c | awk '{print $2"x"$1}' | tr '\n' ' ')
  echo "[$name] install $pkg -> exit $rc, installed: ${inst:-none}," \
       "repodata GETs (port:status x n): ${per:-none}," \
       "repomd.xml GETs: $(grep -c ' 200 .*/repomd.xml$' /tmp/req.log)," \
       "icons asked: $(grep -c "$icons" /tmp/req.log)"
  grep -E 'Skipping repository|Repository .* is invalid|not found|Some of the repositories|Retrieving repository|Problem retrieving|trying next mirror|404' \
    "/tmp/out-$name" | sed 's/^/    /' | sort -u | head -n 8
}

echo "== A baseline: snap2, complete mirror, no cache"
fresh; set_state snap2 8002 8002
try A fake-b
echo "    requests:"; sed 's/^/      /' /tmp/req.log

echo "== B no cache, snap2 sent to the lagging mirror, mirror list: lagging only"
fresh; set_state snap2 8001 8001
try B fake-a

echo "== C snap1 cached (good), then snap2 sent to the lagging mirror, mirror list: lagging only"
fresh; set_state snap1 8001 8001
zypper -n -q ref >/dev/null 2>&1; echo "    snap1 refresh exit $?"
set_state snap2 8001 8001
echo "   C1: zypp's default repo.refresh.delay (10 min) since the snap1 refresh"
try C1 fake-a
rpm -qa 'fake-*' | xargs -r rpm -e
# From here on every zypper run checks repomd.xml, as one long after the last refresh would.
mkdir -p /usr/etc/zypp/zypp.conf.d
printf '[main]\nrepo.refresh.delay = 0\n' >/usr/etc/zypp/zypp.conf.d/90-exp.conf
echo "   C2, C3: repo.refresh.delay = 0"
try C2 fake-a
try C3 fake-b
echo "    cache after C3: solv $(find /var/cache/zypp/solv/fake -mindepth 1 -printf '%f ' 2>/dev/null)"
echo "   C4: the same, with --no-refresh (the snap1 cache kept by the failed refresh)"
NOREF=--no-refresh try C4 fake-a

echo "== D no cache, snap2 sent to the lagging mirror, mirror list: lagging, complete"
fresh; set_state snap2 8001 8001,8002
try D1 fake-a
rpm -qa 'fake-*' | xargs -r rpm -e
try D2 fake-a

echo "== E no cache, snap2 sent to the complete mirror, mirror list: lagging, complete"
fresh; set_state snap2 8002 8001,8002
try E fake-b

