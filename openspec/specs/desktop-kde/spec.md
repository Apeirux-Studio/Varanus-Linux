# desktop-kde Specification

## Purpose

The KDE edition installs a complete KDE Plasma desktop as one meta-package, with no
patterns and no Recommends: graphical login, the default apps, GTK app integration,
media playback and Flatpak.

## Requirements

### Requirement: Graphical login into Plasma
An installed KDE edition SHALL boot to the SDDM login screen and SHALL start a Plasma Wayland
session for a user who logs in there. This SHALL work on kernel-cachyos and on kernel-default, so it
works with Secure Boot on before the certificate is enrolled. The login screen SHALL show the
password field, with no on-screen keyboard over it.
Verified by: `tests/installer/agama-vm-test.sh` (2026-12-14 and 2026-12-20); own login theme by hand
(docs/research/branding.md). Not yet on hardware.

#### Scenario: First boot
- **WHEN** the installed system boots for the first time
- **THEN** `graphical.target` is the default target and the SDDM login screen shows, in the Varanus login theme: KDE's Breeze login form on the Varanus background
- **AND** the password field of the first user is visible and has the focus

#### Scenario: Login
- **WHEN** the first user logs in at the SDDM screen with their password
- **THEN** a Plasma Wayland session starts for that user (`plasmashell` runs, the session type is `wayland`)

#### Scenario: Without a hardware GPU driver
- **WHEN** no Mesa hardware driver matches the GPU, as in a VM with standard VGA
- **THEN** Plasma still starts, rendered in software

#### Scenario: Either kernel
- **WHEN** the system boots kernel-default instead of kernel-cachyos
- **THEN** the login and the Plasma session work the same way

#### Scenario: Own login theme
- **WHEN** an administrator picks another login screen theme in System Settings and reboots
- **THEN** SDDM shows their theme, also after a later update

### Requirement: Default KDE apps
An installed KDE edition SHALL include Dolphin, Konsole, Kate, Ark, Gwenview, Okular,
Spectacle, KCalc, Discover, System Monitor and the KWallet manager.
Verified by: `tests/varanus-desktop-kde/install-test.sh` (container, 2026-12-14: every app
installed) and `tests/installer/agama-vm-test.sh` (ISO Build15.2, 2026-12-14: every app starts).

#### Scenario: Apps present
- **WHEN** a user opens the application launcher after the first login
- **THEN** each of the listed apps is installed and starts

### Requirement: KWallet is off by default
KWallet SHALL be off for every user until they turn it on: no wallet is created, no KWallet daemon
keeps running and no app prompts for a wallet (decisions.md "KWallet off by default"). A user's own
setting SHALL win, and removing a default app SHALL NOT turn KWallet back on.
Verified by: `tests/kwallet/disabled-test.sh` and `tests/installer/agama-vm-test.sh` (2026-12-14).

#### Scenario: First login
- **WHEN** the first user logs in at the SDDM screen
- **THEN** no wallet is created, no wallet prompt shows, and neither `kwalletd6` nor `ksecretd` runs

#### Scenario: User turns it on
- **WHEN** a user's `~/.config/kwalletrc` has `Enabled=true` under `[Wallet]`
- **THEN** KWallet works for that user from the next login

#### Scenario: Default app removed
- **WHEN** the user runs `zypper rm kate`, which also removes varanus-desktop-kde
- **THEN** KWallet stays off

### Requirement: File search indexes names, not content, by default
For a user who hasn't changed it, Plasma's file search SHALL index file names, not file content. A
user who turns content indexing on SHALL get it with no install, and updates SHALL NOT turn it off;
files already indexed get their content when they change or the index is rebuilt. Removing a default
app SHALL NOT turn it back on.
Verified by: `baloo_check` in `tests/installer/agama-vm-test.sh` (2026-12-18),
`tests/varanus-desktop-kde/install-test.sh`, by hand (docs/research/baloo.md).

#### Scenario: New user
- **WHEN** a new user logs in and Baloo has finished its first pass over `$HOME`
- **THEN** a file in `~/Documents` is found by its name and not by a word inside it

#### Scenario: User turns content indexing on
- **WHEN** the user turns on file content indexing in Plasma's File Search settings
- **THEN** a word inside a file in `~/Documents` created or changed after that finds that file, after `balooctl6 purge` so does a word inside a file from before, and both still do after a `zypper dup`

#### Scenario: Default app removed
- **WHEN** the user runs `zypper rm kate`, which also removes varanus-desktop-kde
- **THEN** file search still indexes names only

### Requirement: File search skips game folders
Plasma's file search SHALL NOT index the folders games are installed in: `~/Games` (Lutris and
Heroic), and Steam's, Lutris', Bottles', Heroic's and Wine's own folders, native and Flatpak, even
if the user turns on hidden-folder indexing. A user SHALL be able to remove a folder from that list
in the File Search settings, and their list SHALL win over later updates.
Verified by: `baloo_check` in `agama-vm-test.sh` (2026-12-18), `tests/baloo/test.sh`, by hand
(docs/research/baloo.md).

#### Scenario: Game installed in ~/Games
- **WHEN** a user installs a game with Lutris into `~/Games` and Baloo runs
- **THEN** no file under `~/Games` is in the index

#### Scenario: Hidden folders turned on
- **WHEN** the user turns on hidden-folder indexing and Steam has games in `~/.local/share/Steam`
- **THEN** no file under `~/.local/share/Steam` is in the index

#### Scenario: User edits the list
- **WHEN** the user removes `~/Games` from the excluded folders in the File Search settings
- **THEN** Baloo indexes `~/Games` for that user, and still does after a `zypper dup`

#### Scenario: Existing install updated
- **WHEN** a system installed before this change, whose user never changed Baloo's settings, runs `zypper dup`
- **THEN** from the user's next login, files under game folders leave the index and files changed after that are indexed by name only

### Requirement: GTK apps fit into Plasma
GTK apps (Lutris, Bottles, Steam's dialogs) SHALL get the trash, removable-media and network
locations through gvfs, the Breeze GTK theme and the fonts they expect, as on stock Tumbleweed KDE
(decisions.md "Desktop Recommends"). A file chooser opened through the desktop portal SHALL be KDE's
file dialog, Plasma's default.
Verified by: `tests/varanus-desktop-kde/install-test.sh`, file dialogs by hand (2026-12-14;
docs/research/desktop-kde.md). Not yet: network locations.

#### Scenario: File dialog through the portal
- **WHEN** a GTK app opens a file chooser through the desktop portal
- **THEN** KDE's file dialog opens, with mounted drives and the trash

#### Scenario: GTK's own file dialog
- **WHEN** a GTK app opens GTK's own file chooser
- **THEN** it shows mounted drives, in the Breeze GTK theme
- **AND** `trash:///` opens there and lists the trashed files

### Requirement: Removable drives mount without a root password
The logged-in user SHALL be able to mount a USB drive from Dolphin or the Disks & Devices
applet without a root password.
Verified by: `tests/installer/agama-vm-test.sh` (ISO Build15.2, 2026-12-14: `udisksctl` mounts a
hot-plugged USB disk as the first user, no password). Clicking it in Dolphin: not yet.

#### Scenario: USB drive
- **WHEN** the user plugs in a USB drive and clicks it in Dolphin
- **THEN** the drive mounts and its files show, with no password prompt

### Requirement: Media playback with redistributable codecs
The KDE edition SHALL play open media formats through GStreamer, with Tumbleweed's base,
good and bad plugin sets. Codecs Tumbleweed doesn't ship stay an opt-in from the
first-boot helper (decisions.md "Codecs and NVIDIA").
Verified by: `tests/varanus-desktop-kde/install-test.sh` (container, 2026-12-14: the plugin
packages, and `gst-inspect-1.0` finds vp9dec, opusdec and matroskademux). No playback test.

#### Scenario: Open format
- **WHEN** a user plays a VP9/Opus WebM file in a GStreamer-based player
- **THEN** it plays

### Requirement: Flatpak with Flathub
The KDE edition SHALL include Flatpak with the Flathub remote configured system-wide.
Discover SHALL install apps through its Flatpak backend, and SHALL NOT use PackageKit.
Verified by: `tests/varanus-desktop-kde/install-test.sh` (container, 2026-12-14:
`flatpak remotes --system` lists flathub; no PackageKit daemon or backend). Discover's
search: not yet.

#### Scenario: Flathub available
- **WHEN** the user runs `flatpak remotes` on a fresh install
- **THEN** `flathub` is listed as a system remote

#### Scenario: Discover
- **WHEN** the user searches for an app in Discover
- **THEN** results come from Flathub, and no PackageKit service runs

### Requirement: A removed default app stays removed
A user SHALL be able to remove a default app. That removes the app and the
`varanus-desktop-kde` meta-package, and no other default app. Later updates SHALL NOT
install the app again.
Verified by: `tests/varanus-desktop-kde/install-test.sh` (container, 2026-12-14; the update
is a dry-run `zypper dup`). The same
behavior as varanus-gaming (docs/research/kmp.md: "Removing a KMP takes the meta with it").

#### Scenario: Remove Kate
- **WHEN** the user runs `zypper rm kate`
- **THEN** zypper removes kate (with its own kate-plugins package) and varanus-desktop-kde, and every other default app stays installed

#### Scenario: Update after removal
- **WHEN** the user later runs `zypper dup`
- **THEN** kate is not installed again

### Requirement: Command-line clipboard on the desktop
An installed KDE edition SHALL include `wl-copy` and `wl-paste`, so command-line programs
in the Plasma session can copy text to the clipboard and read it back. Desktop apps SHALL
paste the same text. Installs without a desktop get neither. Same with either kernel.
Verified by: `tests/varanus-desktop-kde/install-test.sh`, `tests/installer/agama-vm-test.sh`
(2026-12-29; 2026-12-30 on ISO Build7.5), docs/research/desktop-kde.md "Command-line clipboard".

#### Scenario: Copy from a terminal
- **WHEN** a user runs `echo hello | wl-copy` in Konsole in the Plasma session
- **THEN** `wl-paste` prints `hello`, and pasting in Kate inserts `hello`

#### Scenario: A CLI tool copies a code
- **WHEN** a program that copies through `wl-copy`, such as `gh auth login`, puts its code
  on the clipboard
- **THEN** it reports no clipboard error, and the code can be pasted in the browser

#### Scenario: Default app removed
- **WHEN** a user removes `wl-clipboard`
- **THEN** `varanus-desktop-kde` goes with it, and later updates don't bring it back,
  as with the other default apps
