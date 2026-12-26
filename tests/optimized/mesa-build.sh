#!/bin/bash
# SPDX-License-Identifier: MIT
# Build Factory's Mesa-drivers (RADV, the Gallium drivers) locally with obs-build, with one
# of four build setups, for the :Optimized probe (docs/research/optimized.md "Mesa builds").
#   stock: Tumbleweed's build config as is (RPM arch x86_64, -O2).
#   core:  plus obs/core.prjconf for repository x86_64_v3, as :Core/:Optimized build
#          (-march=x86-64-v3, RPM arch x86_64_v3). Misbuilds: the spec's bare
#          "%ifarch x86_64" tests are false under that target (no Vulkan drivers, LTO on).
#   v3:    RPM arch x86_64 (Factory's arch tests hold) with -march=x86-64-v3 in Optflags,
#          as kernel-cachyos is built (decisions.md "CPU check").
#   cachy: as v3, but CachyOS's optimization flags: -O3 -fno-plt in place of -O2
#          (CachyOS makepkg.conf; its other flags match Tumbleweed's hardening set).
# Sources: a checkout of openSUSE:Factory/Mesa in osc/optimized/Mesa (gitignored):
#   mkdir -p osc/optimized && tools/tw bash -c 'cd /work/osc/optimized && osc co -o Mesa openSUSE:Factory Mesa'
# Run from the repo root (each build takes tens of minutes; RPMs and build.log land in
# build-out/mesa-<variant>/):
#   tools/tw --build bash /work/tests/optimized/mesa-build.sh v3
set -euo pipefail

variant=${1:?usage: mesa-build.sh stock|core|v3|cachy}
TW_REPO=${TW_REPO:-https://download.opensuse.org/tumbleweed/repo/oss/}
src=/work/osc/optimized/Mesa
out=/work/build-out/mesa-$variant
[[ -f $src/Mesa.spec ]] || { echo "no $src/Mesa.spec: check out openSUSE:Factory/Mesa first" >&2; exit 2; }

conf=/tmp/dist-$variant.conf
case $variant in
  stock) cat /usr/lib/build/configs/tumbleweed.conf >"$conf" ;;
  core)
    # As OBS does for :Core's x86_64_v3 repository: the backend defines %_repository.
    { echo '%define _repository x86_64_v3'
      cat /usr/lib/build/configs/tumbleweed.conf
      echo; cat /work/obs/core.prjconf; } >"$conf" ;;
  v3 | cachy)
    # Only core.prjconf's Optflags line, not its Target: a later Optflags line for an arch
    # replaces the earlier one.
    { cat /usr/lib/build/configs/tumbleweed.conf
      echo 'Optflags: x86_64 -march=x86-64-v3 -fcf-protection'; } >"$conf"
    if [[ $variant == cachy ]]; then
      # Replace Factory's "Optflags: *" (-O2 ...) with the same line at -O3 plus -fno-plt.
      # A later Optflags line for the same arch replaces the earlier one (as core.prjconf's
      # x86_64 line does). Checked in the build log: grep the compiler lines for -O3.
      star=$(grep -m1 '^Optflags: \* ' /usr/lib/build/configs/tumbleweed.conf)
      [[ $star == *" -O2 "* ]] || { echo "Factory's Optflags * line changed: $star" >&2; exit 1; }
      echo "${star/ -O2 / -O3 -fno-plt }" >>"$conf"
    fi ;;
  *) echo "unknown variant $variant" >&2; exit 2 ;;
esac

root=/var/tmp/build-root/mesa-$variant
rm -rf /tmp/src && mkdir /tmp/src && cp -a "$src"/. /tmp/src/ && rm -rf /tmp/src/.osc
mkdir -p "$out" && rm -rf "${out:?}"/*
cd /tmp/src
rc=0
build --clean --changelog --root "$root" --dist "$conf" --repository "$TW_REPO" \
  --buildflavor drivers --jobs "$(nproc)" Mesa.spec || rc=$?
cp "$root/.build.log" "$out/build.log"
for d in "$root"/home/abuild/rpmbuild "$root"/usr/src/packages; do
  [[ -d $d/RPMS ]] && find "$d/RPMS" -name '*.rpm' -exec cp -t "$out/" {} +
done
echo "== $variant: build exit $rc; optflags in the build:"
grep -m1 -oE 'CFLAGS=.?-[^ ]*.*' "$out/build.log" | cut -c1-300 || true
rpms=("$out"/*.rpm); [[ -e ${rpms[0]} ]] || rpms=()
echo "RPMs: ${#rpms[@]}"
exit $rc
