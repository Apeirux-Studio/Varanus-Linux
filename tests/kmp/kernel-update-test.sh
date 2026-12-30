#!/bin/bash
# SPDX-License-Identifier: MIT
# Controller KMPs installed by hand (decisions.md "KMP install", changed 2026-12-25): what
# happens to an installed xone-kmp-cachyos when kernel-cachyos updates to a version xone has
# no build for, and what `zypper purge-kernels` does with it later?
# Each step swaps the repos for the next published state of :Kernel: 7.3.8 kernel and KMPs,
# then 7.3.10 with KMPs, then 7.4.0 with no xone build (xone 0.5.8 fails on 7.4). OBS keeps
# a failed package's last binaries published (seen 2026-12-25: :Kernel had 7.4.0 and
# xone-kmp-cachyos 0.5.8_k7.3.10_1), so the 7.4.0 state also has the 7.3.10 xone KMP; a
# dry run shows the case where it is gone (orphaned). Then purge-kernels. kernel-default is
# installed throughout, as on Varanus.
# Runs in a throwaway Tumbleweed container (no systemd, no boot: module files, depmod and
# modprobe's dry run only), with the OBS RPMs (tools/tw osc getbinaries):
#   docker run --rm --security-opt label=disable \
#     -v "$PWD/build-out/obs-kernel-7.3.8:/k738:ro" -v "$PWD/build-out/obs-kmp:/m738:ro" \
#     -v "$PWD/build-out/obs-kernel-7.3.10:/k7310:ro" -v "$PWD/build-out/obs-kmp-7.3.10:/m7310:ro" \
#     -v "$PWD/build-out/obs-kernel-7.4.0:/k740:ro" -v "$PWD/build-out/obs-kmp-7.4.0:/m740:ro" \
#     -v "$PWD/tests/kmp:/t:ro" opensuse/tumbleweed bash /t/kernel-update-test.sh
# The container sees the host's /sys: packages with modalias Supplements for the host's
# hardware (ucode-amd, ryzen_smu-kmp-default, Mesa) can show up in a solve.
# Results: docs/research/kmp.md "Kernel update with no matching KMP"
set -uo pipefail
z() { zypper -n --no-gpg-checks "$@"; }
KVERS="7.3.8-1-cachyos 7.3.10-1-cachyos 7.4.0-1-cachyos"

repos() {   # repos() <kernel dir> <kmp dir>...: the published state of :Kernel
  local d i=0
  z -q rr kernel kmp0 kmp1 >/dev/null 2>&1
  z -q ar -f -t plaindir "dir:$1" kernel; shift
  for d in "$@"; do z -q ar -f -t plaindir "dir:$d" "kmp$i"; i=$((i + 1)); done
  z -q ref >/dev/null
}
pkgs() {    # installed versions of the watched packages
  rpm -q --qf '%{NAME}-%{VERSION}\n' kernel-cachyos xone-kmp-cachyos xpadneo-kmp-cachyos xone xpadneo \
    kernel-default xone-kmp-default 2>&1 | sed 's/package \(.*\) is not installed/no \1/' | xargs
}
mods() {    # per kernel: where xone_dongle is found and whether modprobe would load it
  local k f out=""
  for k in $KVERS; do
    [ -d "/usr/lib/modules/$k/kernel" ] || { out+="$k: no kernel; "; continue; }
    f=$(find "/usr/lib/modules/$k" -name 'xone_dongle.ko*' 2>/dev/null | sed "s|/usr/lib/modules/$k/||" | xargs)
    if modprobe -n -S "$k" xone_dongle >/dev/null 2>&1; then
      out+="$k: ${f:-?} modprobe-ok; "
    else
      out+="$k: ${f:-none} modprobe-fails; "
    fi
  done
  echo "$out"
}
step() { echo "[$1] -> installed: $(pkgs)"; echo "[$1] -> modules: $(mods)"; }
section() { sed -n "/$2/,/^\$/p" "$1" | tail -n +2 | xargs; }
removed() { section "$1" 'to be REMOVED'; }
new() { section "$1" 'NEW packages are going to be installed'; }

z -q in --no-recommends findutils gcc >/dev/null || { echo "setup install failed"; exit 1; }
# kernel-cachyos has Requires(pre): varanus-cpu-check, which comes from :Core.
z -q ar -f https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Core/x86_64_v3/ core
z -q --gpg-auto-import-keys ref >/dev/null

repos /k738 /m738
# Varanus installs kernel-default too (the fallback until the MOK is enrolled).
z in --no-recommends kernel-default kernel-cachyos xone-kmp-cachyos xpadneo-kmp-cachyos >/tmp/1.log 2>&1 || { tail -20 /tmp/1.log; exit 1; }
step "7.3.8 by hand"

repos /k7310 /m7310
z dup --no-recommends >/tmp/2.log 2>&1 || { tail -20 /tmp/2.log; exit 1; }
echo "[dup to 7.3.10] -> new: $(new /tmp/2.log)"
step "dup to 7.3.10"

repos /k740 /m740
z dup --no-recommends -D >/tmp/3o.log 2>&1
echo "[dry-run dup to 7.4.0, old xone KMP orphaned] -> exit $?, new: $(new /tmp/3o.log)"
repos /k740 /m740 /m7310
z dup --no-recommends >/tmp/3.log 2>&1 || { tail -20 /tmp/3.log; exit 1; }
echo "[dup to 7.4.0, old xone KMP still published] -> exit 0, new: $(new /tmp/3.log); removed: $(removed /tmp/3.log)"
step "dup to 7.4.0, no xone build"
z up --no-recommends >/tmp/3b.log 2>&1
echo "[up after] -> exit $?, $(grep -E 'Nothing to do|NEW packages' /tmp/3b.log | head -1)"
echo "[7.4.0 weak-updates] -> xone links: $(find /usr/lib/modules/7.4.0-1-cachyos/weak-updates -name 'xone*' 2>/dev/null | wc -l)"

# purge-kernels keeps the running kernel, which libzypp finds from uname -r. A container
# sees the host's kernel, so a preloaded uname() sets what zypper sees: first the 7.4.0
# kernel's real uname, then the uname a version scheme matching libzypp would give.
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
purge() {   # purge() <uname -r> <log>
  FAKE_UNAME_R=$1 LD_PRELOAD=/tmp/uname.so zypper -n --no-gpg-checks purge-kernels >"$2" 2>&1
}
why() { grep -E 'NOT removing|Found possible running|should not be removed|Failed to resolve|is in keep spec' /var/log/zypper.log |
  sed 's/^.*PurgeKernels[^ ]* *//' | tail -n 1 | sed 's/^/    /'; }

purge 7.4.0-1-cachyos /tmp/4.log
echo "[purge-kernels, running 7.4.0-1-cachyos (real uname)] -> exit $?, $(grep -m1 Configuration /tmp/4.log), removed: $(removed /tmp/4.log)"
why
step "after purge, real uname"

purge 7.4.0.1-1-cachyos /tmp/5.log
echo "[purge-kernels, running 7.4.0.1-1-cachyos (uname matching the edition)] -> exit $?, removed: $(removed /tmp/5.log)"
why
step "after purge, matching uname"

# A drop-in needs the [main] section header, or libzypp ignores it.
printf '[main]\nmultiversion.kernels = latest,running\n' >/usr/etc/zypp/zypp.conf.d/90-test.conf
purge 7.4.0.1-1-cachyos /tmp/6.log
echo "[purge-kernels latest,running, matching uname] -> exit $?, $(grep -m1 Configuration /tmp/6.log), removed: $(removed /tmp/6.log)"
why
step "after purge of the last xone KMP"
echo "[xone-kmp provided by] -> $(rpm -q --whatprovides xone-kmp 2>&1 | sort -u | xargs)"
