# Proposal

## Why

Plasma's file indexer, Baloo, runs for every user on the KDE edition. With no setting it reads
the content of every file under `$HOME` that isn't in a hidden folder, `~/Games` included,
where Lutris and Heroic install games (docs/research/baloo.md, 2026-12-18). Installing or
updating a game there sets off indexing I/O and CPU work while the user may be playing. The
user asked for a vendor default that keeps game folders out and turns off content indexing
(docs/system-config.md "Baloo", 2026-12-12).

## What Changes

- Baloo indexes file names only, not file content, for a user who hasn't changed it. Search by
  name in Dolphin and the launcher keeps working.
- Baloo never indexes game folders: `~/Games` (Lutris and Heroic), and the folders Steam,
  Lutris, Bottles, Heroic and Wine keep their games and prefixes in, native and Flatpak. Stock
  Baloo already skips the hidden ones; listing them keeps them out if the user turns on
  hidden-folder indexing (user, 2026-12-18).
- A user's choice in Plasma's File Search settings wins over both defaults.
- Baloo stays installed and on: turning content indexing back on needs no install.
- Not in scope: game libraries outside `$HOME` (Baloo indexes only `$HOME` by default, so
  they are already out unless the user adds them); Baloo's file-type and file-name filters,
  which stay Baloo's; other desktops (Baloo is KDE's).

## Capabilities

### New Capabilities
(none)

### Modified Capabilities
- `desktop-kde`: a new requirement, file search skips game folders and file content by
  default, next to "KWallet is off by default".

## Impact

- Packages: `varanus-desktop-kde` (its `varanus-desktop-kde-settings` subpackage gets a
  `baloofilerc`; new version 0.3.0), in `home:johnny_swingdice:Varanus:Core`. The ISO
  (`home:johnny_swingdice:Varanus:Images`) picks it up at its next rebuild.
- Existing installs get the default at their next `zypper dup`. A user who already changed
  Baloo's folders keeps their own list (it is in their `~/.config/baloofilerc`). Game files
  and content terms already in an index leave it at Baloo's next start (docs/research/baloo.md,
  task 1.1).
- Decisions relied on: "Desktop" (KDE-only settings in the KDE package, not
  `varanus-settings`), "KWallet off by default" (vendor KDE defaults in
  `varanus-desktop-kde-settings`), "Desktop look" (vendor defaults in `/usr/etc/xdg`),
  "Patterns and recommends", and "Baloo default" (2026-12-18), recorded for this change.
