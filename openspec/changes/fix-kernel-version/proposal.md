# Proposal

## Why

`zypper purge-kernels` never removes an old kernel-cachyos while a kernel-cachyos is running,
so every build ever installed stays in `/boot` and `/usr/lib/modules`.
The cause is the package version: `Version: %{kver}.%{cachy_rel}` (7.4.0.5) doesn't match the
running uname `7.4.0-<checkin>-cachyos`, and libzypp's purge looks for the running kernel by
that match (docs/research/kmp.md "Kernel update with no matching KMP", found 2026-12-25).
The fix is settled: decisions.md "kernel-cachyos version" (2026-12-25), `Version: %{kver}`,
switched with the next kernel version because 7.4.0 sorts below 7.4.0.5.

## What Changes

- `kernel-cachyos`'s RPM version becomes the kernel version alone (7.4.1), as kernel-default.
  The CachyOS tag release stays in `cachy_tag` and the `.changes` entry. The uname doesn't change.
- The switch happens in the first bump to a new kernel version (7.4.1 or later), made by
  `tools/kernel-bump`, which rewrites the `Version:` line when the kernel version changes.
  That bump goes to a pull request for review, not straight to `main`, even within a series.
- A CachyOS re-tag of the same kernel version (cachyos-7.4.1-2 after -1) still updates: OBS's
  checkin counter in `Release:` grows with each commit.
- Systems on 7.4.0.x update to 7.4.1 with `zypper up` and `dup` as before (7.4.1 sorts above
  7.4.0.5), and purge-kernels then works from that kernel on. Builds with the old version form
  are kept or removed by the same rules once a new-form kernel runs.

## Capabilities

### New Capabilities
- `kernel-updates`: how kernel-cachyos updates arrive on an installed system and how old
  builds are cleaned up by purge-kernels.

### Modified Capabilities
None.

## Impact

- `tools/kernel-bump` and `.github/workflows/kernel-bump.yml` (the review reason; the workflow
  already opens a PR when `review` is set). No spec edit now, so no kernel rebuild now.
- `kernel-cachyos` (`:Kernel`): `Version:` changes with the 7.4.1 bump. KMPs (`xone`,
  `xpadneo`, `nvidia-open-driver-G07-signed`) depend on the uname, not the RPM version
  (their `_k<kernelrelease>` part is unchanged), so they need no change.
- New `tests/kernel-cachyos/purge-test.sh`; `tests/kmp/kernel-update-test.sh` rerun with the
  7.4.1 RPMs from OBS.
- Decisions relied on: "kernel-cachyos version", "kernel-cachyos bumps" (a review reason
  sends a bump to a PR), "KMPs for kernel-cachyos", "Release flow" (the bump reaches users
  only through `:Release`).
