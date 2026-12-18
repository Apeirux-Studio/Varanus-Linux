# Baloo vendor default (2026-12-18)

Repro: `docker run --rm -v "$PWD/tests/baloo:/t:ro" -v
"$PWD/desktop-kde/baloofilerc:/vendor/baloofilerc:ro" opensuse/tumbleweed bash /t/test.sh`
(kf6-baloo-file 6.33.0, kf6-kfilemetadata 6.33.0). Plan: docs/system-config.md "Baloo";
change `openspec/changes/archive/2026-12-18-add-baloo-default/`.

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
  unit `kde-baloo.service` (and `/etc/xdg/autostart/baloo_file.desktop`). Started that way in
  a real session, `baloo_file` reads `/usr/etc/xdg` (VM, below).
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
- Plasma's File Search page writes the same way (VM, "Plasma's File Search page" below).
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

## In a Plasma session (2026-12-18, task 3.1)

VM: the 4.1 `SECUREBOOT=0` install (`varanus-desktop-kde` 0.2.0 from `:Core`), with the local
0.3.0 RPMs from `build-out/desktop-kde/` installed by `rpm -U` and `kf6-baloo-tools` added for
the test. Two users, each with `~/Games/TestGame/gamefile-*.txt` and
`~/Documents/varanus-notes-*.txt` (one unique word inside each), then logged in at SDDM:
`gamer`, whose index was built under 0.2.0 (the updated-install case), and `fresh`, created
after the update (no index, no `~/.config/baloofilerc`). Checks as the user, 40 s after login.

| Check | `gamer` | `fresh` |
|---|---|---|
| `XDG_CONFIG_DIRS` in `/proc/<baloo_file>/environ` | `~/.config/kdedefaults:/etc/xdg:/usr/local/etc/xdg:/usr/etc/xdg` | same |
| `balooctl6 config list excludeFolders` | the 11 folders, `$HOME` expanded | same |
| `balooctl6 config list contentIndexing` | no | no |
| `baloosearch6 varanus-notes` (name) | finds the `~/Documents` file | same |
| `baloosearch6` the word inside it (content) | nothing | nothing |
| `balooshow6 -x` the `~/Documents` file | file name terms only, plain text terms empty | same |
| `baloosearch6 gamefile`, `balooshow6` the `~/Games` file | nothing, "No index information found" | same |
| user's `~/.config/baloofilerc` | `dbVersion=2` only | same |

- `kde-baloo.service` starts `baloo_file` with the session's `XDG_CONFIG_DIRS`, so the vendor
  file in `/usr/etc/xdg` applies; design.md D1's `/etc/xdg` fallback is not needed.
- The `~/Documents` files were one 23-byte line, which Baloo misreads when it does extract
  content (side finding below). Here it didn't extract at all: no plain text terms and no
  `X20-<n>` property term. `third`'s 3-line `plan.txt` (next section) gives the same result.

## Plasma's File Search page (2026-12-18, task 3.4)

Same VM, users `fresh` and `third` (new users, vendor defaults, names-only index built at first
login). System Settings > File Search (`systemsettings kcm_baloofile`) opens showing "File
names only" and the 11 folders as "Not indexed". Screenshots: `build-out/vm/fonts-4.2/shots/`.

| Change on the page, then Apply | user's `~/.config/baloofilerc` |
|---|---|
| `third`: "File names and contents" only | `only basic indexing=false`, nothing else: the vendor folder list stays live |
| `fresh`: that, and `~/Games` set to "Indexed" | `only basic indexing=false`, `exclude folders[$e]=` the other 10, `folders[$e]=$HOME/,$HOME/Games/` |

- `~/Games` files are then indexed, content included. Reinstalling the 0.3.0 packages
  (`rpm -U --force`, standing in for `zypper dup`) and restarting `baloo_file` keeps both
  choices for both users.
- The trash button next to `~/Games` doesn't remove it from the page: the row stays,
  "Not indexed", with its trash button greyed. Setting its menu to "Indexed" works.
- **Turning content on doesn't add content for files already indexed by name.** `third`'s
  `~/Documents/plan.txt` (3 lines, there before login) is not found by a word inside it after
  Apply, after `systemctl --user restart kde-baloo.service`, or after `balooctl6 check`. Files
  created or edited after the change are found by content (`plan.txt` after a line is appended).
  `balooctl6 purge` (delete the index, rebuild) extracts content for the old files (`fresh`).
  Content-indexed files carry the property term `X20-<n>`; names-only ones don't.
  **Inferred, not run**: stock Baloo does the same for a user who switches "File names only"
  back to contents; it is not caused by the vendor file.
- Side finding, upstream: a 23-byte one-line ASCII file (`echo word inside > f.txt`) is
  indexed with garbled content terms (read as UTF-16), so its words aren't found. 22-byte and
  multi-line files are fine. Not ours; test files here are multi-line except where noted.

## Full install from the published repos (2026-12-18, task 3.3)

`varanus-desktop-kde` 0.3.0-1.1 built and published in `:Core` from 85b2676. ISO Build15.3,
our OBS repos through the refreshed mirror: `ISO=build-out/vm/varanus-iso/15.3/*.iso MIRROR=1
[SECUREBOOT=0] tests/installer/agama-vm-test.sh`; `baloo_check` in `desktop_check` runs the
3.1 checks as the logged-in user, on files it writes after the login.

| Run | Result | Baloo checks |
|---|---|---|
| Secure Boot on (`build-out/vm/baloo-3.3/`) | 153 pass, 0 fail, 1 NOTE (the known logout portal dump) | 4 of 4 on kernel-default and on kernel-cachyos |
| `SECUREBOOT=0` (`build-out/vm/baloo-3.3-nosb/`) | 105 pass, 0 fail | 4 of 4 on kernel-cachyos |

- The checks: `baloo_file`'s `XDG_CONFIG_DIRS` names `/usr/etc/xdg`; a `~/Documents` file is
  found by name and not by a word inside it; no `~/Games` file is in the index.
- A first Secure Boot run (`build-out/vm/baloo-3.3/test-try1.out`) stopped waiting for
  `agama install` after 1 minute: one ssh timeout, with both VMs running at once, read as
  "agama is done". The wait now asks again on ssh's exit 255.

## Turning content indexing back on

1. System Settings > File Search: pick "File names and contents", Apply.
2. To search inside files that were already there, rebuild the index once in a terminal:
   `balooctl6 purge`. Without it, only files created or changed from now on are searchable
   by content.
3. To index a game folder, set it to "Indexed" in the Locations list on the same page (its
   trash button doesn't remove it).

These choices are kept in `~/.config/baloofilerc` and win over Varanus updates.

## Sources

- `/usr/share/config.kcfg/baloosettings.kcfg` in kf6-baloo-file 6.33.0 (keys and defaults).
- `tools/tw-pkg files kf6-baloo-file`, `tools/tw-pkg rdeps kf6-kfilemetadata` (2026-12-18).
