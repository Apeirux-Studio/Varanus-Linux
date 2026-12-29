# Proposal

## Why

Tumbleweed builds 122 libraries a second time for x86-64-v3 (`<lib>-x86-64-v3`, loaded by
glibc on CPUs that support it), and delivers them only through Supplements. Varanus turns
those off with onlyRequires, so `varanus-base` requires 38 of them by name. That list went
stale (`libcodec2-1_2`), misses every library installed later, and a stale entry can stop
`zypper dup` (docs/research/hwcaps.md). decisions.md "Optimized library copies"
(2026-12-29) replaces it with a tool that finds the copies at run time.

## What Changes

- New command `varanus-hwcaps`. With no arguments it lists the optimized copies the system
  could use and doesn't have yet. These are copies of installed packages, at every
  glibc-hwcaps level the CPU supports, from enabled repos. `varanus-hwcaps install` installs
  them in one zypper transaction. A copy the user locked is skipped.
- New command `varanus-update`: refreshes the repos, runs `zypper dup`, then
  `varanus-hwcaps install`.
- A reminder after each zypper transaction (`zypper install`, `dup`, ...) that names how many
  copies are missing and the command to get them. It installs nothing.
- The installer installs the copies on a new system, so every installed library gets its
  copy, not only the 38.
- **BREAKING (for the package set):** `varanus-base` drops its 38 conditional
  `(<lib>-x86-64-v3 if <lib>)` Requires. Copies already installed stay installed.
- `tools/recommends-drift` stops reporting hwcaps copies (a repo tool, not user-visible).

## Capabilities

### New Capabilities
- `optimized-libraries`: how an installed system gets and keeps the glibc-hwcaps copies of
  its packages: finding them by CPU level, listing, installing, skipping locked ones, the
  reminder, and the copies on a fresh install.
- `system-update`: the `varanus-update` command, a single update command for the whole
  system that later update chores can join.

### Modified Capabilities
- None. No shipped spec covers the 38 Requires. `installer-software` still holds: the copies
  are packages, not patterns.

## Impact

- New package `varanus-update` (noarch, `:Core`): `varanus-update`, `varanus-hwcaps`, the
  reminder. Requires `zypper`, `python3`, `python3-solv` (1.6 MiB; everything it links is
  already on any zypper system).
- `varanus-base` (`:Core`): drops the 38 hwcaps Requires, adds `Requires: varanus-update`.
- `varanus-installer` (`:Core`, on the ISO): a post script step installs the copies.
- `tools/recommends-drift`: the hwcaps report goes; `docs/research/recommends-drift.md` is
  already marked superseded.
- The ISO must be rebuilt after the release (`varanus-installer` and `varanus-base` change).
- Decisions relied on: "Optimized library copies" (2026-12-29), "Patterns and recommends"
  (onlyRequires), "Installer post script", "CPU target" (the `ld.so --help` level check),
  "Release flow".
