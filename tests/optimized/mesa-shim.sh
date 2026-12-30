#!/bin/bash
# SPDX-License-Identifier: MIT
# Build Mesa's AMDGPU drm-shim (libamdgpu_noop_drm_shim.so) from Factory's Mesa tarball.
# LD_PRELOADed, it fakes an amdgpu device, so RADV compiles pipelines with no GPU (Mesa
# 26.2 removed AMD_FORCE_FAMILY for this). Factory's Mesa doesn't build it. The shim only
# stubs ioctls; it is built once and used with every Mesa build under test
# (docs/research/optimized.md "Mesa builds").
# Run from the repo root, in a throwaway container (needs osc/optimized/Mesa, see
# mesa-build.sh); the .so lands in build-out/mesa-shim/:
#   docker run --rm --security-opt label=disable -v "$PWD:/work" opensuse/tumbleweed bash /work/tests/optimized/mesa-shim.sh
set -euo pipefail

tarball=$(ls /work/osc/optimized/Mesa/mesa-*.tar.xz)
zypper -n -q ar -f http://download.opensuse.org/source/tumbleweed/repo/oss/ src >/dev/null
zypper -n -q --gpg-auto-import-keys ref >/dev/null
# Mesa-drivers ("si -d Mesa-drivers" exits 104); Mesa's build deps cover RADV without LLVM.
zypper -n -q si -d Mesa >/dev/null
# The spec uses a versioned gcc-NN and python3XX modules for its own python flavor.
zypper -n -q in -y gcc gcc-c++ python3-Mako python3-PyYAML python3-packaging >/dev/null
mkdir -p /tmp/m && tar -xJf "$tarball" -C /tmp/m --strip-components=1
cd /tmp/m
meson setup /tmp/b --buildtype=release --auto-features=disabled -Dtools=drm-shim \
  -Dvulkan-drivers=amd -Dgallium-drivers= -Dplatforms= -Dglx=disabled -Degl=disabled \
  -Dgbm=disabled -Dllvm=disabled -Dopengl=false -Dvideo-codecs= >/tmp/setup.log 2>&1 ||
  { tail -30 /tmp/setup.log; exit 1; }
ninja -C /tmp/b src/amd/drm-shim/libamdgpu_noop_drm_shim.so >/tmp/ninja.log 2>&1 ||
  { tail -30 /tmp/ninja.log; exit 1; }
mkdir -p /work/build-out/mesa-shim
cp /tmp/b/src/amd/drm-shim/libamdgpu_noop_drm_shim.so /work/build-out/mesa-shim/
ls -l /work/build-out/mesa-shim/
