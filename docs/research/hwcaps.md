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

## For the finder (add-hwcaps-tool tasks 1.2 to 1.4, 2026-12-29)

Same run as above (`tests/hwcaps/test.sh`, last part).

| Case | Result |
|---|---|
| Copies whose Supplements names `<pkg>` and `patterns-glibc-hwcaps-x86_64_vN` (python3-solv, zypp cache) | 119/122 |
| Exceptions: no Supplements at all | `libgcrypt-devel-x86-64-v3`, `libpng16-devel-x86-64-v3`, `libpng16-compat-devel-x86-64-v3` |
| `echo n \| zypper dup` with an update pending | exit 4 |
| `zypper al libzstd1-x86-64-v3` writes | `type: package`, `match_type: glob`, `case_sensitive: on`, `solvable_name: libzstd1-x86-64-v3` |
| `zypper al '*-x86-64-v*'` writes | the same keys, `solvable_name: *-x86-64-v*` |
| `zypper al 'libbz2-1-x86-64-v3 < 99'` adds | `version: < 99` |
| `zypper al -r repo-oss liblz4-1-x86-64-v3` adds | `repo: repo-oss` |

`/etc/zypp/locks` holds blank-line-separated blocks of `key: value` lines. zypper writes
`match_type: glob` even for a plain name. The three `-devel` copies have no Supplements, so
a stock Tumbleweed doesn't install them either; the finder skips them (design D3).

## Reminder (add-hwcaps-tool task 1.1, 2026-12-29)

Question: which text can reach the user from a zypper transaction?
Run: `tools/tw bash -c "$(cat tests/hwcaps/reminder-channel.sh)"` (a probe commit plugin in
`/usr/lib/zypp/plugins/commit/` that writes at `COMMITEND`, and a probe package with
`%transfiletriggerin -- /usr`; `zypper -n in` without a terminal, then under `script` for a pty).

| Channel | No terminal | Terminal (pty) |
|---|---|---|
| Commit plugin, stderr | not shown (in `/var/log/zypper.log`) | not shown |
| Commit plugin, `/dev/tty` | not shown (no tty) | shown, last line, after "Running post-transaction scripts ...done" |
| `%transfiletriggerin` stdout and stderr | shown | shown, inside "Running post-transaction scripts", under `%transfiletriggerin(<pkg>) script output:` |

Chosen for the reminder: the commit plugin, writing to `/dev/tty` (design D6). It runs once,
after rpm is done, prints as the last line with no scriptlet header, can't stall rpm, and
stays silent when nobody is at a terminal. Its stderr goes to zypper's log, so errors land
there. The trigger would also work but runs inside every rpm transaction that adds files
under `/usr`, and its text sits under rpm's script-output header.
Under `sudo zypper` the plugin's `/dev/tty` text is shown too
(`tests/varanus-update/reminder-test.sh`, 2026-12-29).

zypper starts its plugins (and rpm's scriptlets) with
`GLIBC_TUNABLES=glibc.cpu.hwcaps=-SSE4_1,-arch_3_00,-z13`. Under it,
`ld-linux-x86-64.so.2 --help` marks no level `(supported, searched)`, so the finder runs the
loader without that variable (traced in the plugin, tools container, 2026-12-29).

## varanus-hwcaps and the reminder (add-hwcaps-tool, 2026-12-29)

Runs: `tools/local-build update`, then `tar -cC build-out/update . | tools/tw bash -c "$(cat
tests/varanus-update/<test>.sh)"` (each test's header says what it sets up).

| Test | Result |
|---|---|
| `finder-test.sh` (fake repo, stub loader; spec scenarios, removal, version bump) | 19 checks, 0 fail |
| `tw-test.sh`: copies listed on real Tumbleweed, onlyRequires, v3 | 17, the same names as `test.sh`'s count; listed in 0.32 s |
| `tw-test.sh`: `varanus-hwcaps install -y`, then the list | exit 0; empty, 17 copies installed |
| `reminder-test.sh`: note after `zypper in libFLAC++11` on a pty | last line `2 optimized library copies are available ...` (it also brings `libFLAC14`) |
| `reminder-test.sh`: nothing missing; no terminal | no note |
| `reminder-test.sh`: loader hangs, finder crashes, `repo-oss` solv file overwritten | zypper exits 0 each time; the crash is in `zypper.log` |

## Sources
- `tests/hwcaps/test.sh` (run above); `tests/hwcaps/reminder-channel.sh`; `tools/tw-pkg info libzstd1-x86-64-v3`.
- recommends-drift.md "hwcaps" (2026-12-12), installer.md "hwcaps pattern".
