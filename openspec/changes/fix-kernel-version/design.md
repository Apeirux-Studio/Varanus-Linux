# Design

## Context

The fix itself is settled (decisions.md "kernel-cachyos version"); this design is about how it
lands. `kernel-cachyos.spec` today: `Version: %{kver}.%{cachy_rel}` with `kver` 7.4.0 and
`cachy_rel` 5; `Release: 0`, which OBS sets to `<checkin>.<rebuild>`; uname
`%{kver}-<checkin>-cachyos`. The daily `kernel-bump.yml` runs `tools/kernel-bump`, which only
rewrites the `cachy_tag`, `kver` and `cachy_rel` defines and the digests, and then pushes to
`main` when the series (7.4) is unchanged, the `%prep` check passed and `review` is empty;
otherwise it opens a PR (decisions.md "kernel-cachyos bumps").

So a 7.4.0 → 7.4.1 bump would go straight to `main`, and OBS would build and the release flow
would release it within a day, with whatever `Version:` line the spec has then.

## Goals / Non-Goals

**Goals:**
- The first bump to a new kernel version carries `Version: %{kver}`, with no hand edit and no
  race with the daily Action.
- No kernel-cachyos rebuild before then (a spec edit makes a new checkin, a new uname and a
  full 30-minute OBS build for nothing).

**Non-Goals:**
- Changing the uname, `Release:` or the KMP naming.
- Removing old-form builds from users' systems by any other path than purge-kernels.

## Decisions

**D1. `tools/kernel-bump` makes the switch.** When the new tag's kernel version differs from the
spec's `kver`, the tool also rewrites `Version: %{kver}.%{cachy_rel}` to `Version: %{kver}`. On
every later bump the line already reads `%{kver}` and the edit does nothing. The tool change
lands on `main` now and touches only `tools/`, so OBS rebuilds nothing.
Alternatives: a spec conditional (`%if "%{kver}" == "7.4.0"`), landed now (a rebuild now, and a
conditional to remove later); a branch merged by hand when 7.4.1 appears (races the Action,
which pushes the bump to `main` first).

**D2. The switch bump goes to a PR.** When D1 edits the `Version:` line, the tool sets
`review` to a reason naming this change, so the workflow opens a PR even within the series. The
review checks the spec diff (one `Version:` line besides the usual bump). OBS builds from
`main` (scmsync), so the built RPM is checked after the merge (task 4.1); a failure there is no
worse than today, where no kernel-cachyos is purged. Later bumps go straight to `main` again.

**D3. Test with stub kernel RPMs, then with the real ones.** `tests/kernel-cachyos/purge-test.sh`
builds small RPMs in a throwaway container that copy kernel-cachyos's name, version form,
`Release`, `multiversion(kernel)` and `kernel-uname-r` provides and its module directory, plus a
stub KMP, and runs `zypper purge-kernels` with a fake uname (the `LD_PRELOAD` shim from
`tests/kmp/kernel-update-test.sh`). It covers the spec's scenarios in about a minute, including
the old form as a regression check (nothing removed). The stub may miss what libzypp reads from
a real kernel package, so the real 7.4.1 RPMs from OBS repeat the purge in
`tests/kmp/kernel-update-test.sh` once `:Kernel` has built them.

Tumbleweed behavior relied on: libzypp's purge matching (`zypp/PurgeKernels.cc`, read
2026-12-25; docs/research/kmp.md) and `rpmvercmp` order 7.4.0.5 < 7.4.1 (checked in task 2.1 with
`rpmdev-vercmp` or `zypper versioncmp`).

## Risks / Trade-offs

- [The next bump is a series change (7.5) rather than 7.4.1] → Same path: it is already a PR,
  now with one more reason.
- [The PR waits, and the daily Action reopens it] → The workflow already skips an open PR for
  the same branch; a newer tag makes a new branch, carrying the switch again.
- [Two builds of the same kernel version (a CachyOS re-tag) count as one for `latest-1`] →
  Not known; task 2.1 records what purge-kernels does with them. It changes nothing here: the
  bug is that no build matched the running kernel at all.

## Migration Plan

1. Land D1 and D2 and the tests on `main` (no rebuild).
2. The first new-version bump opens a PR. After review, merge it (user's OK); `:Kernel` builds
   it, the release run tests and releases it (decisions.md "Release flow").
3. Check the built RPM's version and uname and run the real-RPM purge (tasks 4.1, 4.2). The D1
   edit stays in the tool as a no-op guard. Rollback: revert the spec's `Version:` line in a later bump;
   a version above 7.4.1 is needed then, since rpm must not go backwards.

## Open Questions

- How purge-kernels treats two builds of the same kernel version under `latest-1` (task 2.1
  answers it; the spec avoids depending on it).
