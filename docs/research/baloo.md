# Baloo vendor default (2026-12-18)

Repro: `docker run --rm -v "$PWD/tests/baloo:/t:ro" -v
"$PWD/desktop-kde/baloofilerc:/vendor/baloofilerc:ro" opensuse/tumbleweed bash /t/test.sh`
(kf6-baloo-file 6.33.0, kf6-kfilemetadata 6.33.0). Plan: docs/system-config.md "Baloo";
change `openspec/changes/add-baloo-default/`.

Question: where KF6 Baloo reads a vendor `baloofilerc`, and which game folders it indexes
with no setting. Expected: `/usr/etc/xdg` works like `kdeglobals`; hidden folders already
skipped, leaving `~/Games`.

Setup: plain container, run as root (`$HOME` = `/root`), no systemd, no Plasma session.
Settings read through `balooctl6 config list` (the `BalooSettings` KConfig code `baloo_file`
also uses). Daemon cases run `baloo_file` for 60 s under `dbus-run-session`, then read the
index while it still runs. Test tree: `~/Documents/note.txt` (20 lines of text), one file each
in `~/Games/Heroic/...`, `~/Games/lutris/...`, `~/.local/share/Steam/steamapps/common/...`,
`~/.steam/steam`, `~/.local/share/bottles/...`, `~/.var/app/com.valvesoftware.Steam`.
Vendor file:

```ini
[General]
exclude folders[$e]=$HOME/Games/
only basic indexing=true
```

## Where the vendor file is read

| Vendor file | `XDG_CONFIG_DIRS` | exclude folders | content indexing |
|---|---|---|---|
| none (baseline) | unset | (empty) | yes |
| `/usr/etc/xdg/baloofilerc` | unset | (empty): file not read | yes |
| `/usr/etc/xdg/baloofilerc` | `/etc/xdg:/usr/local/etc/xdg:/usr/etc/xdg` | `/root/Games/` | no |
| `/etc/xdg/baloofilerc` | unset | `/root/Games/` | no |
| `/etc/xdg`, `exclude folders=$HOME/Games/` (no `[$e]`) | unset | `/root/Games/` | yes |

- `/etc/xdg` works with or without `XDG_CONFIG_DIRS`; `/usr/etc/xdg` only with it, as for
  `kwalletrc` (docs/research/kwallet.md).
- Tumbleweed's login profile sets `XDG_CONFIG_DIRS=/etc/xdg:/usr/local/etc/xdg:/usr/etc/xdg`
  (`/etc/profile.d`, checked in a login shell). In a Plasma session the user's systemd manager
  has it too (docs/research/desktop-look.md, `kreadconfig6` row). Baloo starts as the user
  unit `kde-baloo.service` (and `/etc/xdg/autostart/baloo_file.desktop`). **Unverified**: that
  `baloo_file` started that way in a real session reads `/usr/etc/xdg`. Check in a VM.
- `$HOME` in `exclude folders` expands with or without the `[$e]` flag (a `PathList` entry).

## What gets indexed (daemon runs)

| Case | files indexed | `note.txt` content terms | search `zebrafish` (content) | search `note` (name) | game files found |
|---|---|---|---|---|---|
| no vendor file | 11 | `line quokka zebrafish` and numbers | `note.txt` | `note.txt` | `~/Games/Heroic/.../data.txt`, `~/Games/lutris/.../data.txt` |
| vendor file in `/usr/etc/xdg`, session `XDG_CONFIG_DIRS` | 4 | none | nothing | `note.txt` | none |

- Stock Baloo indexes only `$HOME` (`folders` default) and skips hidden folders (`index hidden
  folders` default false, kcfg). So Steam's default library (`~/.local/share/Steam`, `~/.steam`),
  Bottles (`~/.local/share/bottles`) and Flatpak apps (`~/.var`) are not indexed with no
  setting. `~/Games`, the default of Lutris and Heroic, is.
- **Inferred, not run**: a Steam library on another drive (outside `$HOME`) is not indexed unless
  the user adds that folder.
- `only basic indexing=true` stops content indexing: file names stay searchable.
- The daemon writes only `[General] dbVersion=2` to the user's `~/.config/baloofilerc`, with or
  without the vendor file: it doesn't copy the vendor values there.

## User changes

| Change (vendor file in `/usr/etc/xdg`) | effective setting | user's `baloofilerc` |
|---|---|---|
| `balooctl6 config add excludeFolders ~/Music` | `/root/Games/`, `/root/Music/` | `exclude folders[$e]=$HOME/Games/,$HOME/Music/` |
| then `balooctl6 config set contentIndexing yes` | content indexing yes | adds `only basic indexing=false` |

- A user's change wins. Changing the exclude list writes the whole list, vendor entries
  included, to the user's file: a later vendor list change won't reach that user.
- **Unverified**: that Plasma's File Search page writes the same way (it uses the same
  `BalooSettings` class, upstream source; not run).
- Content indexing: `kf6-kfilemetadata` (the extractor plugins) comes in through Requires
  (`kf6-baloo-file` -> `libKF6FileMetaData3` -> `kf6-kfilemetadata`), so content indexing works
  with Recommends off.

## The packaged file (2026-12-18, task 1.1)

`desktop-kde/baloofilerc` (content off, 11 excluded folders; design.md D2, D3 of
`add-baloo-default`) in `/usr/etc/xdg`, session `XDG_CONFIG_DIRS`.

| Case | files indexed | game files found | `note.txt` content terms | `new.txt` content terms |
|---|---|---|---|---|
| index built with no vendor file (11 files), then the file added, `baloo_file` started again | 5 | none | none | none |
| fresh index, user turns on hidden folders | 15 | none | none | none |
| same, no vendor file | 37 | all 6, hidden ones included | indexed | indexed |

- `balooctl6 config list` shows all 11 folders with `$HOME` expanded and content indexing
  off. Folders in the list that don't exist cause no error.
- On an existing index, `baloo_file` drops the files under excluded folders and the content
  terms it already had, at its next start: an updated install doesn't keep game files or
  content in the index.
- The listed hidden folders stay out when the user turns on hidden folders; without the file
  they are all indexed.

Where the launchers keep games (2026-12-18):
- Lutris 0.5.23: games `~/Games` (`gui/config/storage_box.py`), data and runners
  `~/.local/share/lutris` (`settings.py`), cache `~/.cache/lutris`.
- Heroic 2.22.4: games `~/Games/Heroic` (`defaultInstallPath` in `app.asar`), unpacked from
  the RPM: the package can't be installed today (needs `libicui18n.so.78`, which Tumbleweed
  lacks).
- Steam: `~/.local/share/Steam`, `~/.steam` links into it (stock Steam layout, as tested above).
- **Not checked**: Bottles' folder (`~/.local/share/bottles`, from upstream source) and the
  Flatpak app IDs (from Flathub, not run). `~/.cache/lutris` (shader cache) is not in the list:
  it is hidden, and only the user's own hidden-folder choice brings it in.

## Sources

- `/usr/share/config.kcfg/baloosettings.kcfg` in kf6-baloo-file 6.33.0 (keys and defaults).
- `tools/tw-pkg files kf6-baloo-file`, `tools/tw-pkg rdeps kf6-kfilemetadata` (2026-12-18).
