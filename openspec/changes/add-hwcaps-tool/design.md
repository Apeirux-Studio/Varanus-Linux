# Design

## Context

Tumbleweed behavior this relies on (docs/research/hwcaps.md, 2026-12-29, unless noted):
- Each copy is named `<pkg>-x86-64-vN`. Its Supplements is
  `(<pkg> = <version> and patterns-glibc-hwcaps-x86_64_vN)`, and it Requires `<pkg>` at the
  exact version-release, so `dup` moves the pair together (recommends-drift.md, 2026-12-12).
  Tumbleweed has 122 v3 copies, no v2 or v4.
- Under onlyRequires no copy arrives, at install or later. `zypper se --supplements` can't
  find them, and `zypper inr` doesn't add them.
- `/lib64/ld-linux-x86-64.so.2 --help` marks the levels the CPU supports
  `(supported, searched)`. The installer's CPU check already reads it (decisions.md "CPU target").
- zypp keeps a libsolv cache per repo at `/var/cache/zypp/solv/<alias>/solv`, named by the
  repo alias, `varanus:release` included (seen on the user's system, 2026-12-29).
- Commit plugins live in `/usr/lib/zypp/plugins/commit/`; Tumbleweed's
  `btrfs-defrag-plugin.sh` is a shell one, logging only through `logger`.
- Declining zypper's question makes `zypper in` exit 4 (tools container, 2026-12-29).
- The installer's post script runs outside the target (`chroot: false`). It uses the live
  system's zypper with `--root /mnt` for anything that needs the network, and `chroot /mnt`
  with `/proc`, `/sys`, `/dev` bound for local tools (`installer/varanus-post.sh` step 6).

## Goals / Non-Goals

**Goals:** one way to find copies, shared by the listing, the install, the reminder and the
installer; nothing in it can make a zypper transaction fail.

**Non-Goals:** installing copies in the background (deferred, decisions.md "Optimized library
copies"); building v4 copies; other `varanus-update` chores (Flatpak, firmware) in this change;
a desktop notification.

## Decisions

D1. **One package, `varanus-update`** (noarch, `:Core`), with `/usr/bin/varanus-update`,
`/usr/bin/varanus-hwcaps`, a shared Python module, and the reminder. `varanus-base` Requires it,
so every edition gets it. It doesn't depend on the desktop.
Alternatives: two packages (the reminder and the update command both need the finder, so they
always go together); files in `varanus-base` (it is a meta package with no files).

D2. **The finder reads zypp's libsolv cache through `python3-solv`, not zypper.** It loads
the rpm database and the solv file of each enabled repo (`/etc/zypp/repos.d/*.repo`,
`enabled=1`). This needs no zypp lock, so the reminder can run while zypper holds the lock.
One code path then serves all four users. It also reads Supplements as libsolv parsed them,
not as table text. `install` runs `zypper refresh` first, then reads the fresh cache.
Alternatives: zypper's XML (`zypper -x search/info`): it takes the lock, so the reminder
can't use it, and its search can't match inside the rich Supplements. Python stdlib alone has
no reader for solv or zstd-compressed repodata. This refines decisions.md "Optimized library
copies", which said stdlib only; that entry is updated with this change.

D3. **What counts as a missing copy.** A solvable in an enabled repo named `<pkg>-x86-64-vN`,
where:
- level N is one the CPU supports (D4);
- its Supplements names both `patterns-glibc-hwcaps-x86_64_vN` and `<pkg>`;
- `<pkg>` is installed, and no package named `<pkg>-x86-64-vN` is installed;
- no zypp lock matches it (D5).

The name alone is never enough. A package that only looks like a copy is skipped and logged.
zypper picks the version at install. Arch is the system's (`x86_64`).

D4. **CPU levels come from `ld.so --help`**, the lines under "Subdirectories of glibc-hwcaps
directories" ending in `(supported, searched)`, matched as `x86-64-vN`. Output that doesn't
match gives no levels: list and install nothing, say why, exit 0. This is what glibc itself
uses to pick the copy, and the parsing is the same as `installer/cpu-check`'s.

D5. **Locks come from `/etc/zypp/locks`**, the file `zypper addlock` writes. Blocks of
`key: value` lines; a block with `solvable_name` and an optional `match_type` (exact, glob,
substring, regex; zypper's default for a name with `*` is glob) and `type` package or none.
Reading the file, not `zypper locks`, keeps D2's no-lock rule. A lock type the finder doesn't
know is treated as matching nothing. The finder logs it. Unverified: the exact keys `zypper
addlock` writes. Task 1.2 checks them.

D6. **Reminder: a zypp commit plugin, unless its output can't reach the user.** At
`COMMITEND` it runs the finder and, if copies are missing, prints one line: `N optimized
library copies are available for this CPU: sudo varanus-hwcaps install`. It always ACKs,
under a 5 s time limit, and errors are logged, never raised. Not verified: whether libzypp
shows a commit plugin's text in zypper's output. Task 1.1 tests it first. If it doesn't, the
fallback is a `%transfiletriggerin` on `/usr` in `varanus-update`. That runs inside the rpm
transaction, and zypper shows scriptlet output (assumed, also tested in 1.1). It costs a run
on every transaction that touches `/usr`.
Alternative: `systemd-run` after the transaction (its output can't reach the terminal).

D7. **Installer, after step 6c of `installer/varanus-post.sh`**, in three parts with the
target bound as in step 6:
1. Live `zypper --root /mnt -n refresh`, which has the network and writes the target's
   cache under `/mnt/var/cache/zypp`.
2. `chroot /mnt varanus-hwcaps --names`: no network needed, one name per line.
3. Live `zypper --root /mnt -n install --no-recommends <names>`, within the step-6 timeout
   (15 minutes).

Failures are logged (`RESULT hwcaps ...`) and never stop the install. This keeps step 6's
rule: the network from the live system, local reads in the chroot. Not verified: step 1
writing solv files the chroot side can read. Task 4.2 checks it in the VM.
Alternatives: Agama's package list (fixed at build time, so it misses what the user picks);
zypper in the chroot (whether DNS works there is not known); running the finder in the live
system (whether the live ISO has Python is not known).

D8. **`varanus-update` is a short bash script.** If not root, `exec sudo "$0" "$@"`. Then
`zypper refresh` and `zypper dup`. If `dup` exits 103 (zypper updated itself), it runs `dup`
once more. On 0, 102 (reboot needed), 106 (some repo skipped) or 107 (a scriptlet failed but
packages were installed), it runs `varanus-hwcaps install --no-refresh`; on any other code it
stops. It exits with `dup`'s code, whatever the copies step did. Option `-y` maps to
`--no-confirm` for both steps; there are no others in this change.
Alternative: Python (nothing in it needs structure).

D9. **`varanus-hwcaps` interface.** `varanus-hwcaps [--names]` lists. `varanus-hwcaps
install [--no-refresh] [-y]` installs as root with `zypper install --no-recommends`, so a
user's Recommends override doesn't add extras. Exit codes: 0 when nothing was missing or the
install succeeded; zypper's code when it failed; 1 for a usage error or not root. It reports
the copies that a lock skipped.

D10. **`tools/recommends-drift` drops its hwcaps report** (`HWCAPS` handling). Those copies
are now outside Requires on purpose, so they would count as a gap forever. They are filtered
out with a comment pointing at decisions.md.

## Risks / Trade-offs

- [No copy arrives until something runs the finder] → the reminder after every transaction,
  and `varanus-update`. A background service stays deferred (decisions.md).
- [Copies installed by `zypper install` count as installed by the user] → after their library
  goes, zypper removes them too, because they Require it; at a soname bump the old copy goes
  with the old library. Not tested; task 5.2.
- [The 38 copies `varanus-base` pulled in become "unneeded" when it stops requiring them] →
  they stay installed (`cleandepsOnRemove` off), but `zypper packages --unneeded` lists
  them. `varanus-hwcaps install` treats installed copies as done and doesn't re-mark them.
  Whether to clear the mark is checked in task 5.1 (`zypper install` on an installed package
  may not change it).
- [A stale solv cache gives a wrong count in the reminder] → it reads what zypper just used.
  `install` refreshes first.
- [`python3-solv` must match the system Python] → Tumbleweed's `python3-solv` provide follows
  the default flavor. The package Requires `python3-solv` and `/usr/bin/python3`.
- [Lock parsing differs from zypp's] → only the common forms. Anything else matches nothing
  and is logged. A lock that the finder misses still stops zypper, which then reports it.

## Migration Plan

1. Release `varanus-update`, then `varanus-base` without the 38 and with
   `Requires: varanus-update`, in one release flow run (`:Testing`, then `:Release`). Then
   `varanus-installer`, and check the ISO rebuilt (roadmap note).
2. Existing systems: the next `dup` installs `varanus-update` and keeps every copy
   (spec `optimized-libraries`, "Copies already installed stay installed").
3. Rollback: the previous `varanus-base` brings the 38 Requires back; `varanus-update` can
   stay.

## Open Questions

- The reminder's wording, final after task 1.1 shows where it appears.
