#!/bin/bash
# SPDX-License-Identifier: MIT
# Does a vendor zypp drop-in with download.min_download_speed make zypper leave a slow
# mirror for another one from MirrorCache's mirror list? (docs/research/mirrors.md)
# Run from the repo root, in a throwaway container:
#   docker run --rm --security-opt label=disable -v "$PWD/tests/mirrors:/t:ro" opensuse/tumbleweed bash /t/slow-mirror-test.sh
# download.opensuse.org is mapped to 127.0.0.1, where fake-mirror.py plays MirrorCache: it
# redirects every RPM to a slow mirror (16 KB/s) and lists mirrors in ?mirrorlist.
# Prints one line per case: "[case] -> exit, seconds, RPM requests per port, zypp log lines".
set -uo pipefail

N=6          # packages
SIZE=3M      # random payload each: about 190 s apiece from a slow mirror
LIMIT=90     # seconds per zypper run
MINSPEED=200000
MINTIME=5

zypper -n -q in -y rpm-build createrepo_c python3 >/dev/null || { echo "setup failed"; exit 1; }

# --- a repo of N unsigned noarch packages
rb=/tmp/rb
mkdir -p "$rb/SPECS" /srv/root/repo
for i in $(seq 1 $N); do
  cat >"$rb/SPECS/fake$i.spec" <<EOF
Name: fake$i
Version: 1
Release: 1
Summary: test payload
License: MIT
BuildArch: noarch
%description
payload
%install
mkdir -p %{buildroot}/usr/share/fake
head -c $SIZE /dev/urandom > %{buildroot}/usr/share/fake/p$i
%files
/usr/share/fake/p$i
EOF
  rpmbuild -bb --quiet --define "_topdir $rb" --define '_binary_payload w0.ufdio' \
    "$rb/SPECS/fake$i.spec" >/dev/null 2>&1 || { echo "rpmbuild fake$i failed"; exit 1; }
done
cp "$rb"/RPMS/noarch/*.rpm /srv/root/repo/
createrepo_c -q /srv/root/repo >/dev/null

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

srvpid=
start_server() {  # $1 = mirror ports for ?mirrorlist
  [ -n "$srvpid" ] && kill "$srvpid" 2>/dev/null && wait "$srvpid" 2>/dev/null
  : >/tmp/req.log
  python3 -I /t/fake-mirror.py /srv/root /tmp/req.log "$1" &
  srvpid=$!
  sleep 1
}

run_case() {  # $1 = name, $2 = mirror ports, $3 = 1 for the drop-in, $4 = dl (download only) or install
  local name=$1 mode=(--download-only)
  [ "$4" = install ] && mode=()
  rm -f /usr/etc/zypp/zypp.conf.d/90-speed.conf
  if [ "$3" = 1 ]; then
    printf '[main]\ndownload.min_download_speed = %s\ndownload.min_download_speed_time = %s\n' \
      $MINSPEED $MINTIME >/usr/etc/zypp/zypp.conf.d/90-speed.conf
  fi
  start_server "$2"
  rm -rf /var/cache/zypp/* /var/log/zypper.log
  zypper -n -q ref >/dev/null 2>&1
  local t0=$SECONDS rc
  timeout "$LIMIT" zypper -n --no-gpg-checks in -y "${mode[@]}" $(seq -f 'fake%g' 1 $N) \
    >"/tmp/out-$name.txt" 2>&1
  rc=$?
  local dt=$((SECONDS - t0))
  local got
  got=$(find /var/cache/zypp/packages -name 'fake*.rpm' 2>/dev/null | wc -l)
  local inst
  inst=$(rpm -qa 'fake*' | wc -l)
  rpm -qa 'fake*' | xargs -r rpm -e
  local per
  per=$(grep '\.rpm' /tmp/req.log | grep -v aborted | cut -d' ' -f1 | sort | uniq -c |
        sed -E 's/^ *([0-9]+) ([0-9]+)$/\2:\1/' | tr '\n' ' ')
  local aborted taint ml
  aborted=$(grep -c aborted-by-client /tmp/req.log)
  taint=$(grep -c 'trying to taint mirror' /var/log/zypper.log 2>/dev/null)
  ml=$(grep -c 'mirrorlist' /tmp/req.log)
  echo "[$name] -> exit $rc (124 = killed at ${LIMIT}s), ${dt}s, $got/$N RPMs cached, $inst/$N installed," \
       "RPM GETs per port: ${per:-none}, slow transfers cut: $aborted," \
       "zypp 'taint mirror' lines: $taint, mirrorlist requests: $ml"
}

run_case baseline          8001,8002 0 dl
run_case min-speed         8001,8002 1 dl
cp /var/log/zypper.log /tmp/zypper-min-speed.log
run_case min-speed-install 8001,8002 1 install
run_case allslow           8001,8003 1 dl
run_case allslow-install   8001,8003 1 install
echo "--- allslow-install, zypper's last lines:"
grep -v "^\.*$" /tmp/out-allslow-install.txt | grep -v "trying next mirror" | tail -n 12
echo "--- min-speed, zypp log lines about mirrors:"
grep -E 'Detected opensuse.org baseUrl|trying to taint|Found new mirror' \
  /tmp/zypper-min-speed.log | sed -E 's/^.*\] //; s/fake[0-9]/fakeN/g' | sort | uniq -c
