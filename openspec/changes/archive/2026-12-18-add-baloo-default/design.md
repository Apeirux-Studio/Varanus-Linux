# Design

## Context

See proposal.md "Why". The choice is decisions.md "Baloo default" (2026-12-18); this design
holds the details. `varanus-desktop-kde` 0.2.0 already requires `kf6-baloo-file` and ships
vendor KDE defaults: `/usr/etc/xdg/kdeglobals`, `klassyrc`, `konsolerc` in its `-look`
subpackage, and `/etc/xdg/kwalletrc` in its `-settings` subpackage (decisions.md "KWallet off
by default", "Desktop look").

Tumbleweed behavior this relies on, verified 2026-12-18 in a container (docs/research/baloo.md,
`tests/baloo/test.sh`, kf6-baloo-file 6.33.0):
- Baloo reads `baloofilerc` through KConfig: `/etc/xdg` always, `/usr/etc/xdg` only when
  `XDG_CONFIG_DIRS` names it. Tumbleweed's login profile sets
  `XDG_CONFIG_DIRS=/etc/xdg:/usr/local/etc/xdg:/usr/etc/xdg`.
- `$HOME` in `exclude folders` expands per user; the daemon writes only `dbVersion` to the
  user's file, so the vendor values stay live until the user changes them.
- `only basic indexing=true` stops content terms; names stay searchable.
- Stock Baloo indexes only `$HOME` and skips hidden folders; `~/Games` is indexed.
- A user's change in `balooctl6` writes the changed key to `~/.config/baloofilerc` and wins;
  for `exclude folders` it writes the whole list, vendor entries included.

Verified in a VM (tasks 3.1, 3.4): `baloo_file`, started by the user unit `kde-baloo.service`
in a Plasma session, sees `/usr/etc/xdg`; Plasma's File Search page writes like `balooctl6`
does. Verified in task 1.1: on an existing index, game files and content terms leave
it at the next start; listed folders that don't exist cause no error; Lutris and Heroic install
games in `~/Games` by default.

## Goals / Non-Goals

**Goals:**
- One vendor file, owned by the KDE settings subpackage, that a user's own settings override.
- Prove it in a Plasma session from the installed package, not only in a container.

**Non-Goals:**
- Turning Baloo off, or removing it (Dolphin and the launcher search by name with it).
- Baloo's file-name and MIME filters, `folders`, and hidden-folder indexing: left at Baloo's
  defaults.

## Decisions

### D1. `/usr/etc/xdg/baloofilerc` in `varanus-desktop-kde-settings`
- Why `-settings`: it holds the desktop's behavior defaults (KWallet, SDDM theme), and
  `varanus-desktop-kde` requires it. Not `-look`: this is not appearance. Not
  `varanus-settings`: Baloo is KDE's (decisions.md "Desktop").
- Why `/usr/etc/xdg`: the vendor place, as `kdeglobals`; no `%config` file in `/etc` for the
  admin to merge on update. Baloo starts inside the session, after the login profile, unlike
  `ksecretd`, which PAM starts first (the reason `kwalletrc` is in `/etc/xdg`).
- Fallback if task 3.1 shows `baloo_file` doesn't read `/usr/etc/xdg`: `/etc/xdg/baloofilerc`
  as `%config(noreplace)`, with a `varanus-check: allow-etc` comment like `kwalletrc`.
- Alternatives: `/etc/xdg` from the start (works always, but an `/etc` file the admin owns, and
  not needed if 3.1 passes); a Plasma first-login script writing the user's file (frozen copy
  per user, a later fix doesn't reach them).

### D2. Two keys under `[General]`, nothing else
```ini
[General]
exclude folders[$e]=$HOME/Games/,$HOME/.local/share/Steam/,...
only basic indexing=true
```
- Only the keys Varanus changes, so every other setting keeps following Baloo's defaults and
  their changes upstream.
- `[$e]` kept though `$HOME` expands without it (research): it is how Baloo writes the key
  itself, so the vendor and user files look the same.

### D3. The folder list
`$HOME/Games/` (Lutris and Heroic games), `$HOME/.local/share/Steam/`, `$HOME/.steam/`,
`$HOME/.local/share/lutris/`, `$HOME/.local/share/bottles/`, `$HOME/.config/heroic/`,
`$HOME/.wine/`, and the Flatpak app folders `$HOME/.var/app/com.valvesoftware.Steam/`,
`$HOME/.var/app/net.lutris.Lutris/`, `$HOME/.var/app/com.usebottles.bottles/`,
`$HOME/.var/app/com.heroicgameslauncher.hgl/`.
- The hidden ones are skipped by stock Baloo; listed so they stay out if the user turns on
  hidden folders (user, 2026-12-18).
- Defaults of each launcher; a library the user moves elsewhere in `$HOME` is not covered. Task
  1.1 checks the list's folders in the launcher packages Tumbleweed ships where it can.
- Alternative: only `$HOME/Games/` (the one folder indexed today); rejected by the user,
  2026-12-18.

### D4. Tests
- Container (`tests/baloo/test.sh`, extended): the vendor file as packaged; a folder in the list
  that doesn't exist; an index built before the vendor file appears (what leaves it).
- Package (`tests/varanus-desktop-kde/install-test.sh`): the file is installed and
  `balooctl6 config list` shows the list and content indexing off with the login profile's
  `XDG_CONFIG_DIRS`.
- VM (`tests/installer/agama-vm-test.sh`, `desktop_check`): in the user's session, the running
  `baloo_file` reads the vendor values, a test file in `~/Games` is not indexed and one in
  `~/Documents` is found by name and not by content.

## Risks / Trade-offs

- [A user who edits the excluded folders gets a copy of the list; a later Varanus change to it
  doesn't reach them] → Accepted: their choice wins, as the spec says. Noted in the research note.
- [Folders that don't exist show in Plasma's File Search page as excluded] → Accepted: Baloo ignores
  them (task 1.1); they tell the user what is left out.
- [Content search users lose it silently] → It is one switch in File Search settings; the
  research note says where.
- [`baloo_file` doesn't read `/usr/etc/xdg`] → D1 fallback; task 3.1 decides. Task 3.1: it
  reads it; no fallback.
- [Turning content on doesn't add content for files already indexed by name; only new or
  edited files get it until `balooctl6 purge` (task 3.4, VM)] → Accepted (user, 2026-12-18):
  the research note and the how-to say to run `balooctl6 purge` after turning content on.

## Migration Plan

Existing installs get the file with `varanus-desktop-kde` 0.3.0 at their next `zypper dup`; it
applies from the next start of `baloo_file` (the next login). Rollback: remove the file in a
new version; users fall back to Baloo's defaults. Nothing is written to users' files.
