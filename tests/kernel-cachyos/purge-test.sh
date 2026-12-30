#!/bin/bash
# SPDX-License-Identifier: MIT
# kernel-cachyos version fix (openspec/changes/fix-kernel-version, decisions.md
# "kernel-cachyos version"): does `zypper purge-kernels` find the running kernel-cachyos and
# remove old builds once `Version:` is the kernel version alone, and do updates still arrive?
# Stub RPMs copy what libzypp's purge reads from kernel-cachyos (zypp/PurgeKernels.cc): name
# kernel-cachyos, Version (old form 7.4.0.5 or new form 7.4.1), Release <checkin>.1,
# multiversion(kernel), kernel-uname-r = <kver>-<checkin>-cachyos and the module directory.
# OBS restarts the checkin counter when Version: changes and counts up within one version
# (seen 2026-12-26: :Release 7.4.0.1-2.1, :Kernel 7.4.0.5-1.1). One stub KMP per kernel,
# tied to it by Requires: kernel-uname-r (real KMPs by ksym()). A preloaded uname() sets the
# running kernel zypper sees (a container sees the host's).
# Run from the repo root (about 1 minute):
#   docker run --rm --security-opt label=disable -v "$PWD/tests/kernel-cachyos:/t:ro" opensuse/tumbleweed bash /t/purge-test.sh
# Prints PASS/FAIL per spec case and NOTE lines for recorded behavior. Exit 1 on any FAIL.
# Results: docs/research/kmp.md "kernel-cachyos version fix".
set -uo pipefail

zypper -n -q in -y rpm-build createrepo_c gcc >/dev/null || { echo "setup failed"; exit 1; }
zypper -n -q mr -da >/dev/null
fails=0

cat >/tmp/uname.c <<'EOF'
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>
#include <sys/utsname.h>
int uname(struct utsname *u) {
  int (*real)(struct utsname *) = (int (*)(struct utsname *))dlsym(RTLD_NEXT, "uname");
  int r = real(u);
  const char *fake = getenv("FAKE_UNAME_R");
  if (r == 0 && fake) strncpy(u->release, fake, sizeof u->release - 1);
  return r;
}
EOF
gcc -shared -fPIC -o /tmp/uname.so /tmp/uname.c -ldl || { echo "shim build failed"; exit 1; }

# --- Stub RPMs. kernel VERSION CHECKIN KVER: kernel-cachyos-VERSION-CHECKIN.1 with uname
# KVER-CHECKIN-cachyos, and its stub-kmp-cachyos.
rb=/tmp/rb
mkdir -p "$rb/SPECS" /srv/all
n=0
kernel() {
  local ver=$1 ci=$2 uname=$3-$2-cachyos kr=$3-$2
  n=$((n + 1))
  cat >"$rb/SPECS/k.spec" <<EOF
Name: kernel-cachyos
Version: $ver
Release: $ci.1
Summary: stub
License: MIT
Provides: multiversion(kernel)
Provides: kernel-uname-r = $uname
Provides: kernel-cachyos-$kr
%description
stub
%package -n stub-kmp-cachyos
Version: 1.0_k${kr//-/_}
Release: $n.1
Summary: stub
Provides: multiversion(kernel)
Provides: stub-kmp = 1.0
Requires: kernel-uname-r = $uname
%description -n stub-kmp-cachyos
stub
%install
mkdir -p %{buildroot}/usr/lib/modules/$uname/kernel %{buildroot}/usr/lib/modules/$uname/updates %{buildroot}/boot
echo "$ver-$ci.1" >%{buildroot}/usr/lib/modules/$uname/kernel/stub.ko
echo "$ver-$ci.1" >%{buildroot}/boot/vmlinuz-$uname
echo "$ver-$ci.1" >%{buildroot}/usr/lib/modules/$uname/updates/stub-kmp.ko
%files
%dir /usr/lib/modules/$uname
/usr/lib/modules/$uname/kernel
/boot/vmlinuz-$uname
%files -n stub-kmp-cachyos
/usr/lib/modules/$uname/updates
EOF
  rpmbuild -bb --quiet --target x86_64-linux --define "_topdir $rb" \
    --define 'debug_package %{nil}' "$rb/SPECS/k.spec" >/dev/null 2>&1 ||
    { echo "rpmbuild $ver-$ci.1 failed"; exit 1; }
  mv "$rb"/RPMS/x86_64/kernel-cachyos-*.rpm "/srv/all/kernel-$ver-$ci.1.rpm"
  mv "$rb"/RPMS/x86_64/stub-kmp-cachyos-*.rpm "/srv/all/kmp-$ver-$ci.1.rpm"
}
# Old form (Version: %{kver}.%{cachy_rel}). 7.4.0.3 and 7.4.0.5 share a uname, as OBS's
# counter restart allows.
kernel 7.4.0.3 1 7.4.0
kernel 7.4.0.3 3 7.4.0
kernel 7.4.0.4 2 7.4.0
kernel 7.4.0.5 1 7.4.0
# New form (Version: %{kver}); 7.4.1-2 is a CachyOS re-tag of 7.4.1 (one more checkin).
kernel 7.4.1 1 7.4.1
kernel 7.4.1 2 7.4.1
kernel 7.4.2 1 7.4.2
kernel 7.4.3 1 7.4.3
kernel 7.4.4 1 7.4.4
# --- State helpers.
installed() {   # installed builds, "kernel VR[+kmp]" per kernel, oldest first
  local vr out="" kmps
  kmps=$(rpm -q --qf '%{VERSION} ' stub-kmp-cachyos 2>/dev/null)
  for vr in $(rpm -q --qf '%{VERSION}-%{RELEASE}\n' kernel-cachyos 2>/dev/null | sort -V); do
    local u
    u=$(rpm -q --qf '[%{PROVIDES} %{PROVIDEVERSION}\n]' "kernel-cachyos-$vr" | sed -n 's/^kernel-uname-r //p')
    u=${u%-cachyos}
    if [[ " $kmps " == *" 1.0_k${u//-/_} "* ]]; then
      out+="$vr+kmp "
    else
      out+="$vr "
    fi
  done
  echo "${out% }"
}
reset() {   # remove every stub build and repo
  rpm -qa 'stub-kmp-cachyos' 'kernel-cachyos' | xargs -r rpm -e --nodeps >/dev/null 2>&1
  zypper -n -q rr old new >/dev/null 2>&1
  rm -rf /srv/old /srv/new /var/cache/zypp/*
}
put() {   # put REPO VERSION-RELEASE...: a repo with those builds
  local repo=$1; shift
  mkdir -p "/srv/$repo"
  local vr
  for vr in "$@"; do cp "/srv/all/kernel-$vr.rpm" "/srv/all/kmp-$vr.rpm" "/srv/$repo/"; done
  createrepo_c -q "/srv/$repo" >/dev/null
  zypper -n -q ar -G "/srv/$repo" "$repo" >/dev/null && zypper -n -q ref >/dev/null
}
have() {   # have VERSION-RELEASE...: install those builds as a system would have them
  put old "$@"
  rpm -i --replacefiles /srv/old/*.rpm >/dev/null 2>&1 || { echo "setup install of $* failed"; exit 1; }
  zypper -n -q rr old >/dev/null
}
check() {   # check NAME WANT GOT
  if [ "$2" = "$3" ]; then echo "PASS [$1] -> $3"; else echo "FAIL [$1] -> want: $2; got: $3"; fails=$((fails + 1)); fi
}
why() {
  grep -E 'NOT removing|Found possible (more recent )?running|Not installed' /var/log/zypper.log |
    sed 's/^.*PurgeKernels[^ ]* *//' | tail -n 2 | xargs
}
purge() {   # purge UNAME: purge-kernels with that running kernel
  : >/var/log/zypper.log
  FAKE_UNAME_R=$1 LD_PRELOAD=/tmp/uname.so zypper -n --no-gpg-checks purge-kernels >/tmp/purge.log 2>&1 ||
    { echo "purge-kernels failed:"; tail -5 /tmp/purge.log; }
}

# --- Purge: the spec's scenarios (default multiversion.kernels = latest,latest-1,running).
reset; have 7.4.1-1.1 7.4.2-1.1 7.4.3-1.1; purge 7.4.3-1-cachyos
check "three versions, 7.4.3 running" "7.4.2-1.1+kmp 7.4.3-1.1+kmp" "$(installed)"

reset; have 7.4.1-1.1 7.4.2-1.1 7.4.3-1.1 7.4.4-1.1; purge 7.4.1-1-cachyos
check "7.4.1 to 7.4.4, 7.4.1 running" "7.4.1-1.1+kmp 7.4.3-1.1+kmp 7.4.4-1.1+kmp" "$(installed)"

reset; have 7.4.0.4-2.1 7.4.0.5-1.1 7.4.1-1.1 7.4.2-1.1; purge 7.4.2-1-cachyos
check "old-form builds, then 7.4.1 and 7.4.2, 7.4.2 running" "7.4.1-1.1+kmp 7.4.2-1.1+kmp" "$(installed)"

# --- The bug: old form only, the newest (7.4.0.5) running. Without the bug 7.4.0.3 would go.
reset; have 7.4.0.3-3.1 7.4.0.4-2.1 7.4.0.5-1.1; purge 7.4.0-1-cachyos
check "old form only, 7.4.0.5 running: nothing removed (the bug)" "7.4.0.3-3.1+kmp 7.4.0.4-2.1+kmp 7.4.0.5-1.1+kmp" "$(installed)"
echo "    zypper.log: $(why)"

# --- Two builds of one kernel version (design.md Open Question): recorded, not specified.
reset; have 7.4.1-1.1 7.4.1-2.1 7.4.2-1.1; purge 7.4.2-1-cachyos
echo "NOTE [7.4.1-1, 7.4.1-2 (re-tag), 7.4.2; 7.4.2 running] -> left: $(installed)"
reset; have 7.4.1-1.1 7.4.1-2.1 7.4.2-1.1; purge 7.4.1-1-cachyos
echo "NOTE [same, the older 7.4.1-1 build running] -> left: $(installed)"
echo "    zypper.log: $(why)"

# --- Updates arrive next to the running kernel, with no question.
upd() {   # upd NAME CMD FROM TO WANT
  reset; have "$3"; put new "$3" "$4"
  zypper -n --no-gpg-checks "$2" --no-recommends >/tmp/upd.log 2>&1
  local rc=$?
  check "$1 ($2, exit $rc)" "$5" "$(installed)"
  [ $rc = 0 ] || tail -8 /tmp/upd.log | sed 's/^/    /'
}
upd "old form 7.4.0.5 to 7.4.1" dup 7.4.0.5-1.1 7.4.1-1.1 "7.4.0.5-1.1+kmp 7.4.1-1.1+kmp"
upd "old form 7.4.0.5 to 7.4.1" up 7.4.0.5-1.1 7.4.1-1.1 "7.4.0.5-1.1+kmp 7.4.1-1.1+kmp"
upd "re-tag cachyos-7.4.1-1 to -2" up 7.4.1-1.1 7.4.1-2.1 "7.4.1-1.1+kmp 7.4.1-2.1+kmp"
upd "re-tag cachyos-7.4.1-1 to -2" dup 7.4.1-1.1 7.4.1-2.1 "7.4.1-1.1+kmp 7.4.1-2.1+kmp"

# --- Old form, same uname (7.4.0.3-1.1 and 7.4.0.5-1.1 both 7.4.0-1-cachyos): recorded.
reset; have 7.4.0.3-1.1; put new 7.4.0.3-1.1 7.4.0.5-1.1
zypper -n --no-gpg-checks dup --no-recommends >/tmp/same.log 2>&1
echo "NOTE [old form, same uname: dup 7.4.0.3-1.1 to 7.4.0.5-1.1] -> exit $?, left: $(installed)"
grep -iE 'conflict|Continue|Problem' /tmp/same.log | head -4 | sed 's/^/    /'

echo "NOTE [zypper versioncmp 7.4.0.5 7.4.1] -> $(zypper versioncmp 7.4.0.5 7.4.1 2>&1 | tail -1)"
echo "fails: $fails"
[ $fails = 0 ]
