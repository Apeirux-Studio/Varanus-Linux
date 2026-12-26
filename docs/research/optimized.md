# :Optimized (Phase 4)

Probe plan (user's choice, 2026-12-26): Mesa first. Build Factory's Mesa locally three ways
(stock, `:Core`'s flags = Tumbleweed's plus `-march=x86-64-v3`, CachyOS's `-O3 -fno-plt`
set), benchmark its CPU-side work, and test how zypper picks between Factory's build and
ours. Decide the flags and the package list from the results (decisions.md "Open").
Why Mesa first (not verified on Varanus): Steam games, Proton included, run inside the Steam
Linux Runtime container. It brings its own SDL, OpenAL and glibc but uses the host's
graphics drivers (Mesa) and Vulkan loader, so Mesa is where a host rebuild reaches games.

## Our build next to Factory's, tested 2026-12-26
Run from the repo root (about 1 minute):
`docker run --rm -v "$PWD/tests/optimized:/t:ro" opensuse/tumbleweed bash /t/vendor-test.sh`

Setup: libzypp 17.38.19, two local repos of dummy packages. "tw": vendor `openSUSE`, arch
`x86_64`, as Factory. "var": vendor `obs://build.opensuse.org/home:johnny_swingdice` (what
our published RPMs carry), arch `x86_64_v3`, as our OBS builds. Each build has `mesa` and
`mesa-drivers` (`Requires: mesa = %{version}-%{release}`). Variants: "var" at the default
priority 99 or at 90 (preferred); with or without `/etc/zypp/vendors.d/varanus` declaring
`vendors = openSUSE,obs://build.opensuse.org/home:johnny_swingdice`.

| Case | No vendors.d file (both priorities) | With the vendors.d file (both priorities) |
|---|---|---|
| A: fresh install, same version, ours lower release (1.1 vs 3.1) | ours | ours |
| B: fresh install, same version, ours higher release | ours | ours |
| C: on Factory's build, our rebuild of the same version appears | `up` and `dup` keep Factory's | `up` keeps Factory's; `dup` moves to ours |
| D: on ours (26.1), Factory's 26.2 comes out first | `up` and `dup` keep ours 26.1; ours 26.2 then taken by `dup` | the same |
| E: as D, plus a new Factory package that needs `mesa >= 26.2` | `zypper in` it fails, exit 4 (solver problem) | the same |
| F: as D, and an installed Factory package's update needs `mesa >= 26.2` | `up` and `dup` exit 0 and keep its old version | the same |
| G: fresh install while ours lags (Factory's repo has only 26.2, with `mesa-32bit` 26.2 needing `mesa = 26.2`), all three named | fails, exit 4 | the same |
| H: as G, but installing our noarch `vbase` (Requires `mesa-drivers`) and `vgaming` (Requires `mesa-32bit`) | fails, exit 4; works once ours 26.2 is out | the same |

- libzypp's defaults: `solver.allowVendorChange` and `solver.dupAllowVendorChange` are
  both false (`zypp/zypp/ZConfig.cc`). Vendor equivalence is read only from
  `/etc/zypp/vendors.d/` (`ZConfig::vendorPath`), no `/usr/etc` path.
- A fresh install takes our `x86_64_v3` build whatever the release numbers or priority
  (A, B). Inferred: libsolv prefers the better arch on a v3 CPU.
- An installed `x86_64_v3` build stays even when Factory's build is newer and the vendors
  count as one (D). So during the release lag users keep our older build, and a Factory
  package that needs the newer version can't be installed until ours catches up (E).
  Inferred: arch stickiness (`x86_64_v3` to `x86_64` is not taken as an update).
- Without the vendors.d file, systems already on Factory's build never move to ours (C).
  With it, `dup` (what Tumbleweed users run) moves them.
- Arch stickiness is the cause, now shown, not inferred: the solver problem in E to H names
  Factory's build as "has inferior architecture" and offers "install ... despite the
  inferior architecture" as solution 1. The vendors.d file and repo priority change nothing.
- F, the case `dup` meets: the dependant is held back silently. `up` prints "The following
  package update will NOT be installed: needs-mesa", but `dup` prints "Nothing to do".
  Both exit 0, and `zypper lu` lists no update.
- G and H, a fresh install during the lag: the install fails, whether Mesa is named or comes
  only through Requires. H is the installer's case: varanus-base requires the Vulkan drivers
  (from the `Mesa-drivers` source), and varanus-gaming requires `Mesa-libGL1-32bit`.
  Agama would stop at the solver problem. Once our build catches up, the same install works.
- Factory's 32-bit Mesa is locked to the 64-bit version (`tools/tw-pkg info`, Mesa 26.2.8,
  2026-12-26): `Mesa-libGL1-32bit` requires `Mesa-32bit = 26.2.8`, and `Mesa-32bit`
  requires `Mesa = 26.2.8` and `Mesa-dri-32bit = 26.2.8`. These are version only, not
  release, so our rebuild of the same version satisfies them. The -32bit RPMs have arch
  `x86_64`. Mesa is two source packages, `Mesa` and `Mesa-drivers` (Mesa-dri-32bit is
  26.2.8-1.3, Mesa-32bit 26.2.8-1.1). Tumbleweed's repo keeps only the current version, so
  during the lag no 32-bit Mesa that matches ours is left.
- Inferred, not tested: a system that already has Mesa-32bit keeps its old version through
  the lag, as in F, because the old RPM stays installed after it leaves the repo.
- Not tested yet: the real release numbers an OBS `_link` rebuild gets; Mesa's real
  subpackage set.

Consequence for the design (decided 2026-12-26: `:Optimized` shelved, decisions.md
"`:Optimized`"): for any package Factory's other packages pin to
an exact version, as the 32-bit Mesa does, a lag behind Factory isn't just delayed updates.
While it lasts, a new Varanus install fails (H), varanus-gaming can't be installed, and
Factory updates that need the new version are held silently (F). The release flow's daily
cadence and its hold on any failed build make that lag one day or more. Ways out, none
tested: rebuild the 32-bit side too, so the pinned packages come from us at our version;
keep Factory's previous version of the pinned packages in our repo during the lag; or
publish our build of a new version before Factory's reaches users (not possible with a
rebuild that starts from Factory's sources).

## Mesa builds, 2026-12-26
Factory's `Mesa` 26.2.8 (`openSUSE:Factory/Mesa`, flavor `drivers`: RADV, the other Vulkan
drivers, Gallium), built locally with obs-build (`tests/optimized/mesa-build.sh <variant>`;
sources checked out to `osc/optimized/Mesa`, the command is in the script's header).
Build times are on 24 CPUs with other work running, so they don't compare:

| Variant | Build setup | Flags on an ACO compile line | Result |
|---|---|---|---|
| `stock` | Tumbleweed's build config | `-O2` | 15 RPMs, arch `x86_64`, 265 s |
| `core` | plus `obs/core.prjconf` with `%_repository` `x86_64_v3`, as `:Core`/`:Optimized` build | `-march=x86-64-v3 -O2 -flto=auto` | **3 RPMs** (`Mesa-dri` and debug packages), arch `x86_64_v3`, exit 0 |
| `v3` | RPM arch `x86_64`, `Optflags: x86_64 -march=x86-64-v3 -fcf-protection` | `-march=x86-64-v3 -O2` | 15 RPMs, arch `x86_64`, 345 s |
| `cachy` | as `v3`, Factory's `Optflags: *` line with `-O3 -fno-plt` for `-O2` | `-march=x86-64-v3 -O3 -fno-plt` | 15 RPMs, arch `x86_64`, 284 s |

- **A `_link` of Mesa in `:Optimized`, as the project is set up now, would build a gutted
  Mesa with no error.** `Mesa.spec` tests a bare `%ifarch x86_64` (lines 40 to 75 of
  26.2.8: Vulkan on, the Vulkan driver list, LTO off), and under `:Core`'s `Target:
  x86_64_v3-linux` that test is false. The `core` build has no Vulkan driver at all and
  turns LTO on, which Factory turns off on x86_64. This is the bug that keeps
  kernel-cachyos at RPM arch `x86_64` (decisions.md "CPU check": `pesign-obs-integration`).
  Our own specs test `%{x86_64}` (.claude/rules/rpm-packaging.md); Factory's specs don't
  have to. Not checked: how many other Factory specs test a bare `x86_64`.
- The CachyOS flag set is from the host's `/etc/makepkg.conf` (CachyOS, 2026-12-26):
  `-march=native -O3 -pipe -fno-plt -fexceptions -Wp,-D_FORTIFY_SOURCE=3 -Wformat
  -Werror=format-security -fstack-clash-protection -fcf-protection`, LTO `-flto=auto`.
  The `cachy` variant takes only `-O3 -fno-plt` from it (Factory's Mesa turns LTO off on
  x86_64); the rest is Tumbleweed's hardening set, which already matches.
  CachyOS's own Mesa on the host is `26.3.2-2`, arch `x86_64_v3`.
- The `v3` and `cachy` builds are RPM arch `x86_64`, so in a repo they lose the hard CPU gate
  and the arch stickiness of cases D to H above. With the same arch, zypper picks between
  Factory's build and ours by version, release, vendor and priority (not tested).

### RADV pipeline compile time (CPU side), 2026-12-26
`tests/optimized/mesa-bench-all.sh <foz dir> <fossilize-replay dir> 3` (about 20 min): each
build in an ABC CBA order, each game 3 runs per pass, so 6 runs per build and game. Each
run is `fossilize-replay --num-threads 8` in a fresh Tumbleweed container with that build's
`libvulkan_radeon`. Mesa's AMDGPU drm-shim (`tests/optimized/mesa-shim.sh`; Mesa 26.2
removed `AMD_FORCE_FAMILY`, the old fake GPU) exposes a `gfx1201` (RX 9070), and Mesa's disk
shader cache is off. Fossilize is built from github.com/ValveSoftware/Fossilize (556da9f).
Pipelines are the user's Steam caches (`steam_pipeline_cache.foz`; user's OK, 2026-12-26,
copied to the session scratchpad only, never committed): The Witcher 3 Remastered
(11,277 pipelines, 2,598 of them ray tracing), Kingdom Come: Deliverance II (count not
logged) and A Plague Tale: Innocence (32,992). Host: 24 CPUs, idle otherwise.

| Build | Witcher 3 | KCD II | Plague Tale | Total | vs stock |
|---|---|---|---|---|---|
| factory (published 26.2.8-1.3) | 13.58 s | 33.96 s | 22.54 s | 70.08 s | +0.3% |
| stock | 13.62 s | 33.99 s | 22.24 s | 69.85 s | 0 |
| v3 (`-march=x86-64-v3`) | 13.57 s | 33.90 s | 22.16 s | 69.63 s | -0.3% |
| cachy (v3 + `-O3 -fno-plt`) | 13.32 s | 33.34 s | 22.01 s | 68.67 s | -1.7% |

Medians of 6 runs. The runs of one build and game spread by about 0.5% (Plague Tale on
factory 2.5%), and factory and stock, the same code, differ by 0.3%.
- `-march=x86-64-v3` alone: no gain past noise (-0.2% to -0.4% per game).
- CachyOS's `-O3 -fno-plt`: 1.0% to 2.2% faster per game, just past noise.
- Not measured: the driver's per-frame CPU work (draw calls, command buffers). That needs a
  real GPU (hardware checks come last), and it is not the shader compile cost that causes
  stutter. A Steam-precompiled game compiles most pipelines before it runs anyway.
