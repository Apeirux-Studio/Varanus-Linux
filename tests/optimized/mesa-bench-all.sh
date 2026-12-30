#!/bin/bash
# SPDX-License-Identifier: MIT
# Run mesa-bench.sh for every Mesa build in an ABC CBA order, so a drift in host speed
# (thermals, other load) falls evenly on all of them (docs/research/optimized.md "Mesa builds").
# Run from the repo root on the host (it starts the containers):
#   tests/optimized/mesa-bench-all.sh <dir with .foz> <dir with fossilize-replay> [runs]
# Env: THREADS, GPU (passed to mesa-bench.sh).
set -euo pipefail

foz=$1 bin=$2 runs=${3:-3}
order=(factory build-out/mesa-stock build-out/mesa-v3 build-out/mesa-cachy)
rev=()
for ((i = ${#order[@]} - 1; i >= 0; i--)); do rev+=("${order[i]}"); done
for v in "${order[@]}" "${rev[@]}"; do
  docker run --rm --security-opt label=disable -e THREADS="${THREADS:-8}" -e GPU="${GPU:-gfx1201}" -v "$PWD:/work:ro" \
    -v "$foz:/foz:ro" -v "$bin:/bin2:ro" opensuse/tumbleweed \
    bash /work/tests/optimized/mesa-bench.sh "$v" "$runs" /foz/witcher3.foz /foz/kcd2.foz /foz/plaguetale.foz
done
