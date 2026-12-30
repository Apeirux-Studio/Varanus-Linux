#!/bin/bash
# SPDX-License-Identifier: MIT
# Where does libzypp keep MirrorCache's mirror list when a repo's refresh fails?
# (openspec/changes/archive/2026-12-27-retry-vendor-install task 3.1; docs/research/installer-app-selection.md
# "Vendor install retry"). Post step 6a removes raw/*/mirrorlist* before each retry, so each
# try asks for a fresh list (design.md D2). The repo starts with no cache, as the target's
# openSUSE:* repos do when step 6a runs (task 1.2). Three failing `zypper install` runs, with
# step 6a's removal before each; per run: files removed, what raw/repo-oss holds, and the
# ?mirrorlist requests the fake MirrorCache saw.
# Same stand-in as tests/installer/vendor-fallback-exp.sh: download.opensuse.org mapped to
# 127.0.0.1, vendor-fallback-mirror.py sends every file to a mirror that lacks the
# appdata-icons file repomd.xml names. About 1 minute:
#   docker run --rm --security-opt label=disable -v "$PWD/tests/installer:/t:ro" opensuse/tumbleweed bash /t/mirrorlist-cache-exp.sh
set -uo pipefail

zypper -n -q in -y rpm-build createrepo_c python3 curl >/dev/null || { echo "setup failed"; exit 1; }
echo "zypper $(rpm -q --qf '%{VERSION}' zypper), libzypp $(rpm -q --qf '%{VERSION}' libzypp)"
rb=/tmp/rb
mkdir -p "$rb/SPECS"
printf 'Name: fake-a\nVersion: 1\nRelease: 1\nSummary: t\nLicense: MIT\nBuildArch: noarch\n%%description\nt\n%%files\n' \
  >"$rb/SPECS/fake-a.spec"
rpmbuild -bb --quiet --define "_topdir $rb" "$rb/SPECS/fake-a.spec" >/dev/null 2>&1 ||
  { echo "rpmbuild failed"; exit 1; }
mkdir -p /srv/snap2/repo
cp "$rb"/RPMS/noarch/*.rpm /srv/snap2/repo/
createrepo_c -q /srv/snap2/repo
mkdir -p /tmp/icons && echo icon >/tmp/icons/x
tar -C /tmp/icons -czf /tmp/appdata-icons.tar.gz .
modifyrepo_c --mdtype=appdata-icons /tmp/appdata-icons.tar.gz /srv/snap2/repo/repodata >/dev/null
for p in pool-good pool-lag; do
  mkdir -p "/srv/$p/repo"
  cp -R /srv/snap2/repo/. "/srv/$p/repo/"
done
rm -f /srv/pool-lag/repo/repodata/*appdata-icons*
st=/tmp/state
mkdir -p "$st"
echo snap2 >"$st/snap"; echo 8001 >"$st/redirect"; echo 8001 >"$st/mirrors"
: >/tmp/req.log
python3 -I /t/vendor-fallback-mirror.py "$st" /tmp/req.log &
srv=$!
trap 'kill $srv 2>/dev/null' EXIT
echo "127.0.0.1 download.opensuse.org" >>/etc/hosts
for _ in $(seq 1 20); do
  curl -sf -o /dev/null http://download.opensuse.org/repo/repodata/repomd.xml && break
  sleep 0.5
done

# The image's own repos off; repo-oss replaced by the stand-in, with no cache.
zypper -n -q mr -da >/dev/null
cat >/etc/zypp/repos.d/repo-oss.repo <<'EOF'
[repo-oss]
name=repo-oss (stand-in, lagging mirror)
enabled=1
autorefresh=1
baseurl=http://download.opensuse.org/repo/
gpgcheck=0
EOF
rm -rf /var/cache/zypp/raw/repo-oss /var/cache/zypp/solv/repo-oss

for i in 1 2 3; do
  n=0
  for f in /var/cache/zypp/raw/*/mirrorlist*; do
    [ -e "$f" ] && rm -f "$f" && n=$((n + 1))
  done
  : >/tmp/req.log
  zypper -n --no-gpg-checks install --no-recommends fake-a >"/tmp/out$i" 2>&1
  rc=$?
  held=$(find /var/cache/zypp/raw/repo-oss -maxdepth 1 -name 'mirrorlist*' -printf '%f ' 2>/dev/null)
  echo "[run $i] removed before: $n, zypper exit $rc," \
       "raw/repo-oss mirror list files after: ${held:-none}," \
       "?mirrorlist requests: $(grep -c 'mirrorlist' /tmp/req.log)," \
       "icons 404s: $(grep -c '^8001 404 .*appdata-icons' /tmp/req.log)"
done
