#!/bin/bash
# SPDX-License-Identifier: MIT
# Time RADV compiling real game pipelines (fossilize-replay of Steam .foz caches) on a fake
# GPU: Mesa's AMDGPU drm-shim (mesa-shim.sh) stands in for the kernel driver, so this is
# the CPU side only (docs/research/optimized.md "Mesa builds"). Mesa's disk shader cache is
# off, so every pipeline is compiled each run.
# Run from the repo root, in a throwaway container. Arguments: a build-out/mesa-<variant>
# directory (or "factory" for Tumbleweed's published RPMs), runs per file, and .foz files
# under /foz. fossilize-replay (built from github.com/ValveSoftware/Fossilize) under /bin2:
#   docker run --rm --security-opt label=disable -v "$PWD:/work:ro" -v <dir with .foz>:/foz:ro -v <dir>:/bin2:ro \
#     opensuse/tumbleweed bash /work/tests/optimized/mesa-bench.sh build-out/mesa-v3 3 /foz/*.foz
# Env: GPU (drm-shim device, default gfx1201 = RX 9070), THREADS (replay threads, default 1).
# Prints one line per run: "<variant> <file> run <n>: <seconds> s".
set -euo pipefail

src=$1 runs=$2; shift 2
GPU=${GPU:-gfx1201} THREADS=${THREADS:-1}
shim=/work/build-out/mesa-shim/libamdgpu_noop_drm_shim.so
[[ -f $shim ]] || { echo "no $shim: run mesa-shim.sh first" >&2; exit 2; }

zypper -n -q in -y libvulkan1 >/dev/null
if [[ $src == factory ]]; then
  zypper -n -q in -y libvulkan_radeon >/dev/null
  variant=factory
else
  variant=${src##*/mesa-}
  # Only the RPMs RADV needs; zypper takes the rest from Tumbleweed. --allow-unsigned-rpm:
  # local builds carry no signature.
  # Globs, not find: the base image has no findutils.
  shopt -s nullglob
  rpms=("/work/$src"/libvulkan_radeon-[0-9]*.rpm "/work/$src"/Mesa-vulkan-device-select-[0-9]*.rpm)
  shopt -u nullglob
  [[ ${#rpms[@]} -ge 1 ]] || { echo "no libvulkan_radeon RPM in $src" >&2; exit 2; }
  zypper -n -q in -y --allow-unsigned-rpm "${rpms[@]}" >/dev/null
fi
echo "# $variant: $(rpm -q libvulkan_radeon), GPU $GPU, $THREADS thread(s), $(nproc) CPUs"

icd=$(ls /usr/share/vulkan/icd.d/radeon_icd.*.json)
for f in "$@"; do
  for ((i = 1; i <= runs; i++)); do
    start=$(date +%s%N)
    LD_PRELOAD=$shim AMDGPU_GPU_ID=$GPU VK_DRIVER_FILES=$icd MESA_SHADER_CACHE_DISABLE=true \
      /bin2/fossilize-replay --num-threads "$THREADS" "$f" >/tmp/replay.log 2>&1 ||
      { echo "replay failed on $f:"; tail -5 /tmp/replay.log; exit 1; }
    end=$(date +%s%N)
    ms=$(((end - start) / 1000000))  # the base image has no awk or bc
    printf '%s %s run %d: %d.%03d s\n' "$variant" "${f##*/}" "$i" $((ms / 1000)) $((ms % 1000))
  done
done
grep -iE 'pipelines|modules' /tmp/replay.log | tail -3 | sed 's/^/# last replay: /'
