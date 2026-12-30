#!/bin/bash
# SPDX-License-Identifier: MIT
# Does design D5's rule (NVIDIA device ID >= 0x1e00 means the G07 driver supports it) match
# NVIDIA's supported-gpus.json from the newest nvidia-common-G07 in NVIDIA's repo?
# Run: docker run --rm --security-opt label=disable -v "$PWD/tests/packman:/t:ro" opensuse/tumbleweed bash /t/nvidia-gpus.sh
# Results: docs/research/packman.md "NVIDIA GPU detection"
set -u
REPO=https://download.nvidia.com/opensuse/tumbleweed/x86_64/
zypper -n -q in cpio python3 >/dev/null 2>&1 || { echo "!! tool install failed"; exit 1; }
rpm=$(curl -sSf "$REPO" | grep -o "nvidia-common-G07-[0-9][^'\"<]*\.x86_64\.rpm" | sort -uV | tail -1)
echo "== $rpm"
cd /tmp || exit 1
curl -sSfO "$REPO$rpm" || { echo "!! download failed"; exit 1; }
rpm2cpio "$rpm" | cpio -idm --quiet '*/supported-gpus.json'
python3 -I - ./usr/share/doc/packages/*/supported-gpus/supported-gpus.json <<'EOF'
import collections, json, sys
chips = json.load(open(sys.argv[1]))["chips"]
dev = lambda c: int(c["devid"], 16)
cur = [c for c in chips if "legacybranch" not in c]  # supported by this driver branch
leg = [c for c in chips if "legacybranch" in c]
print(f"[entries] {len(chips)}, current branch {len(cur)} ({len({dev(c) for c in cur})} device IDs)")
lo = min(cur, key=dev); hi = max(cur, key=dev)
print(f"[current range] {lo['devid']} {lo['name']} .. {hi['devid']} {hi['name']}")
print(f"[current below 0x1e00] {sorted({c['devid'] for c in cur if dev(c) < 0x1e00}) or 'none'}")
print(f"[legacy at or above 0x1e00] {sorted({c['devid'] for c in leg if dev(c) >= 0x1e00}) or 'none'}")
print(f"[current without kernelopen] {sorted({c['devid'] for c in cur if 'kernelopen' not in c['features']}) or 'none'}")
ko_leg = [c for c in leg if "kernelopen" in c["features"]]
print(f"[legacy with kernelopen] {len(ko_leg)}, branches {dict(collections.Counter(c['legacybranch'] for c in ko_leg))},"
      f" IDs {min(ko_leg, key=dev)['devid']}..{max(ko_leg, key=dev)['devid']}" if ko_leg else "[legacy with kernelopen] none")
newest = max((c for c in leg), key=dev)
print(f"[newest legacy] {newest['devid']} {newest['name']} ({newest['legacybranch']})")
EOF
