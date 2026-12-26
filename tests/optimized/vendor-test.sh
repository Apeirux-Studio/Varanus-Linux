#!/bin/bash
# SPDX-License-Identifier: MIT
# How zypper picks between Tumbleweed's build of a package and a Varanus :Optimized rebuild
# of it (docs/research/optimized.md "Our build next to Factory's").
# Run from the repo root, in a throwaway container (the CPU must be x86-64-v3 or better):
#   docker run --rm -v "$PWD/tests/optimized:/t:ro" opensuse/tumbleweed bash /t/vendor-test.sh
# Two local repos: "tw" (vendor openSUSE, arch x86_64, as Factory) and "var" (vendor
# obs://build.opensuse.org/home:johnny_swingdice, arch x86_64_v3, as our OBS builds). Each
# build has "mesa" and "mesa-drivers" (Requires: mesa = %{version}-%{release}, as a
# subpackage). Prints one line per case: "[case] -> what is installed after each step".
set -uo pipefail

TWV=openSUSE
OURV=obs://build.opensuse.org/home:johnny_swingdice

zypper -n -q in -y rpm-build createrepo_c >/dev/null || { echo "setup failed"; exit 1; }
grep -q avx2 /proc/cpuinfo || { echo "CPU below x86-64-v3: can't test x86_64_v3 RPMs"; exit 1; }
zypper -n -q mr -da >/dev/null

rb=/tmp/rb
mkdir -p "$rb/SPECS"
# build REPO VERSION RELEASE: one mesa pair into /srv/REPO
build() {
  local repo=$1 ver=$2 rel=$3 vendor arch
  if [ "$repo" = tw ]; then vendor=$TWV arch=x86_64; else vendor=$OURV arch=x86_64_v3; fi
  cat >"$rb/SPECS/mesa.spec" <<EOF
Name: mesa
Version: $ver
Release: $rel
Vendor: $vendor
Summary: test
License: MIT
%description
test
%package drivers
Summary: test
Requires: mesa = %{version}-%{release}
%description drivers
test
%install
mkdir -p %{buildroot}/usr/share/mesa-test
echo "$repo $ver-$rel" > %{buildroot}/usr/share/mesa-test/main
echo "$repo $ver-$rel" > %{buildroot}/usr/share/mesa-test/drivers
%files
/usr/share/mesa-test/main
%files drivers
/usr/share/mesa-test/drivers
EOF
  rpmbuild -bb --quiet --target "$arch-linux" --define "_topdir $rb" \
    --define 'debug_package %{nil}' "$rb/SPECS/mesa.spec" >/dev/null 2>&1 ||
    { echo "rpmbuild $repo $ver-$rel failed"; exit 1; }
  mkdir -p "/srv/$repo"
  mv "$rb"/RPMS/*/mesa-*.rpm "/srv/$repo/"
  createrepo_c -q --update "/srv/$repo" >/dev/null
}

reset() {  # fresh repos and no mesa installed; $1 = var repo priority
  rpm -e mesa-drivers mesa >/dev/null 2>&1
  rm -rf /srv/tw /srv/var /etc/zypp/vendors.d/varanus /var/cache/zypp/*
  zypper -n -q rr tw var >/dev/null 2>&1
  mkdir -p /srv/tw /srv/var
  createrepo_c -q /srv/tw >/dev/null
  createrepo_c -q /srv/var >/dev/null
  zypper -n -q ar -G -p 99 /srv/tw tw >/dev/null
  zypper -n -q ar -G -p "${1:-99}" /srv/var var >/dev/null
}

now() {  # what is installed: "repo ver-rel" of each package
  local m d
  m=$(cat /usr/share/mesa-test/main 2>/dev/null || echo none)
  d=$(cat /usr/share/mesa-test/drivers 2>/dev/null || echo none)
  if [ "$m" = "$d" ]; then echo "$m"; else echo "mesa $m / drivers $d"; fi
}

z() {  # zypper action, non-interactive; prints the result and a short reason on failure
  local out rc
  out=$(zypper -n --no-gpg-checks --gpg-auto-import-keys "$@" 2>&1); rc=$?
  zypper -n -q ref >/dev/null 2>&1
  if [ $rc -ne 0 ]; then
    echo "$(now) (exit $rc: $(echo "$out" | grep -m1 -iE 'problem|nothing provides|conflict|error' | cut -c1-90))"
  else
    now
  fi
}

equiv() {  # vendors.d file treating our vendor as openSUSE
  mkdir -p /etc/zypp/vendors.d
  printf '[main]\nvendors = %s,%s\n' "$TWV" "$OURV" >/etc/zypp/vendors.d/varanus
}

refresh() { zypper -n -q ref >/dev/null 2>&1; }

# Releases: OBS numbers a Factory build like 1.1, 2.1; our link rebuild gets its own counter.
case_run() {  # name, priority, equiv(0/1), then the scenario function
  local name=$1 prio=$2 eq=$3 fn=$4
  reset "$prio"; [ "$eq" = 1 ] && equiv
  echo "[$name] -> $($fn)"
}

# A: fresh install, same version in both; ours has the lower release number.
sc_fresh_lower() { build tw 26.1 3.1; build var 26.1 1.1; refresh; echo "install: $(z in mesa mesa-drivers)"; }
# B: fresh install, same version; ours has the higher release number.
sc_fresh_higher() { build tw 26.1 1.1; build var 26.1 3.1; refresh; echo "install: $(z in mesa mesa-drivers)"; }
# C: user on Factory's build; our rebuild of the same version appears -> up, then dup.
sc_tw_then_ours() {
  build tw 26.1 1.1; refresh; z in mesa mesa-drivers >/dev/null
  build var 26.1 2.1; refresh
  echo "on tw; ours appears: up: $(z up), dup: $(z dup)"
}
# D: user on our build; Factory moves to 26.2 first (our release lag) -> up, dup; then we catch up.
sc_ours_then_tw_newer() {
  build tw 26.1 1.1; build var 26.1 2.1; refresh
  zypper -n -q --no-gpg-checks in -y --from var mesa mesa-drivers >/dev/null 2>&1
  local s0; s0=$(now)
  build tw 26.2 1.1; refresh
  local s1 s2; s1=$(z up); s2=$(z dup)
  build var 26.2 1.1; refresh
  echo "start $s0; tw 26.2 out: up: $s1, dup: $s2; ours 26.2 out: dup: $(z dup)"
}
# E: as D, but Factory's 26.2 also brings a package that needs mesa = 26.2 (e.g. a new dependant).
sc_ours_then_tw_dependant() {
  build tw 26.1 1.1; build var 26.1 2.1; refresh
  zypper -n -q --no-gpg-checks in -y --from var mesa mesa-drivers >/dev/null 2>&1
  build tw 26.2 1.1
  cat >"$rb/SPECS/needs.spec" <<EOF
Name: needs-mesa
Version: 1
Release: 1
Vendor: $TWV
Summary: test
License: MIT
Requires: mesa >= 26.2
%description
test
%files
EOF
  rpmbuild -bb --quiet --target x86_64-linux --define "_topdir $rb" "$rb/SPECS/needs.spec" >/dev/null 2>&1
  mv "$rb"/RPMS/*/needs-mesa-*.rpm /srv/tw/ && createrepo_c -q --update /srv/tw >/dev/null
  refresh
  echo "on ours 26.1; tw 26.2 + needs-mesa: in needs-mesa: $(z in needs-mesa)"
}

for p in 99 90; do
  for e in 0 1; do
    tag="prio$p$([ $e = 1 ] && echo ,equiv)"
    case_run "A fresh, ours lower release, $tag"  $p $e sc_fresh_lower
    case_run "B fresh, ours higher release, $tag" $p $e sc_fresh_higher
    case_run "C on tw, ours appears, $tag"        $p $e sc_tw_then_ours
    case_run "D on ours, tw newer first, $tag"    $p $e sc_ours_then_tw_newer
    case_run "E on ours, tw needs newer, $tag"    $p $e sc_ours_then_tw_dependant
  done
done
