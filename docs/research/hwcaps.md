# glibc-hwcaps copies under onlyRequires (tested 2026-12-29)

Question: how does Tumbleweed mark and deliver its optimized library copies
(`<pkg>-x86-64-vN`), and can Varanus get them with `solver.onlyRequires` on? Changes
decisions.md "Optimized library copies".

Run: `tools/tw bash -c "$(cat tests/hwcaps/test.sh)"` (throwaway tools container,
onlyRequires set by a drop-in, then the hwcaps pattern installed by hand as zypp does on
a v3 CPU).

## Results

| Case | Result |
|---|---|
| `-x86-64-v2` / `-v3` / `-v4` packages in Tumbleweed | 0 / 122 / 0 |
| hwcaps patterns | `patterns-glibc-hwcaps-x86_64_v3` only |
| Pattern Supplements | `(glibc and namespace:modalias(cpu:...feature...))`, a hardware condition |
| `libzstd1-x86-64-v3` Supplements | `(libzstd1 = 1.6.0 and patterns-glibc-hwcaps-x86_64_v3)` |
| `zypper se --supplements patterns-glibc-hwcaps-x86_64_v3` | 0 matches (no search inside rich dependencies) |
| Installed packages with a v3 copy (bare container) | 17, none of the copies installed |
| Later install of `libFLAC++11`, onlyRequires | v3 copy not in the plan |
| The same with `--recommends` (stock behavior) | v3 copy in the plan |
| `zypper inr` (install-new-recommends) | 34 new packages, 0 of them v3 copies |

RPM headers of `libzstd1` and `libzstd1-x86-64-v3` 1.6.0-2.1, compared field by field
(`rpm -qp --qf`): same Arch (`x86_64`), Group, Distribution, Platform, DistURL (one OBS
build of `zstd`), no DistTag. Optflags show no `-march` in either: the v3 flags are set
inside the spec for that one build. The copy's files are under
`/usr/lib64/glibc-hwcaps/x86-64-v3/`; it Requires `libzstd1 = 1.6.0-2.1` and Provides
`libzstd1-x86-64-v3(x86-64)`.

Solver options (tools container, 2026-12-29): libzypp knows 14 `solver.*` settings
(`strings libzypp.so`); the only one about weak dependencies is `solver.onlyRequires`.
libsolv's flags (`/usr/include/solv/solver.h`) treat weak dependencies as one class:
`SOLVER_FLAG_IGNORE_RECOMMENDED` drops all, `SOLVER_FLAG_ONLY_NAMESPACE_RECOMMENDED` keeps
only `namespace:` (hardware) ones. A Supplements is a reverse Recommends to libsolv.

CPU levels: `/lib64/ld-linux-x86-64.so.2 --help` lists the glibc-hwcaps levels and marks
the ones this CPU supports `(supported, searched)` (user's machine: v3 and v2, not v4).

## Conclusions
- Under onlyRequires no v3 copy arrives, not at install and not later: only the
  hardware-conditioned pattern does. No zypp or libsolv setting enables Supplements
  without Recommends.
- No metadata field tags the level. What marks a copy: its Supplements on
  `patterns-glibc-hwcaps-x86_64_vN` (which also names the base package), its
  `-x86-64-vN` name suffix, and its file paths. Tumbleweed doesn't need a tag: on a stock
  system the solver delivers the copies through those Supplements.
- Inferred, not tested: zypp treats a different RPM arch as a replacement, while hwcaps
  copies must be installed beside the plain library (glibc falls back to it), which is
  why they are separate names, not arch `x86_64_v3`.
- Inferred from solver logic, not tested: a `Requires: (libX-x86-64-v3 if libX)` can't be
  met once Tumbleweed stops building the copy but keeps `libX`, and `zypper dup` then
  stops with a problem.

## Sources
- `tests/hwcaps/test.sh` (run above); `tools/tw-pkg info libzstd1-x86-64-v3`.
- recommends-drift.md "hwcaps" (2026-12-12), installer.md "hwcaps pattern".
