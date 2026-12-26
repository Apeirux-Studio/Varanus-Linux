# :Optimized (Phase 4)

Probe plan (user's choice, 2026-12-26): Mesa first. Build Factory's Mesa locally three ways
(stock, `:Core`'s flags = Tumbleweed's plus `-march=x86-64-v3`, CachyOS's `-O3 -fno-plt`
set), benchmark its CPU-side work, and test how zypper picks between Factory's build and
ours. Decide the flags and the package list from the results (decisions.md "Open").
Why Mesa first (not verified on Varanus): Steam games, Proton included, run inside the Steam
Linux Runtime container. It brings its own SDL, OpenAL and glibc but uses the host's
graphics drivers (Mesa) and Vulkan loader, so Mesa is where a host rebuild reaches games.

## Our build next to Factory's, tested 2026-12-26
Run from the repo root (about 3 minutes):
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
- Not tested yet: `zypper dup` in case E (only `zypper in`); the real release numbers an
  OBS `_link` rebuild gets; Mesa's real subpackages and `-32bit` (i586) lockstep.

Consequence for the design (not decided): our rebuild has to track Factory's version
closely. Every day it lags, a Factory update that needs the new version fails or is held
on Varanus systems. The release flow's daily cadence and its hold on any failed build make
that lag one day or more.
