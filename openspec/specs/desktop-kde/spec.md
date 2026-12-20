# desktop-kde Specification

## Purpose

The KDE edition installs a complete KDE Plasma desktop as one meta-package, with no
patterns and no Recommends: graphical login, the default apps, GTK app integration,
media playback and Flatpak.

## Requirements

### Requirement: Graphical login into Plasma
An installed KDE edition SHALL boot to the SDDM login screen and SHALL start a Plasma
Wayland session for a user who logs in there. This SHALL work on kernel-cachyos and on
kernel-default, so it works with Secure Boot on before the certificate is enrolled. The login
screen SHALL show the password field, with no on-screen keyboard over it.
Verified by: `tests/installer/agama-vm-test.sh` (ISO Build15.2, 2026-12-14: login, Wayland session
and theme on both kernels with Secure Boot on, and on kernel-cachyos with it off; VM with standard
VGA). The password field: seen in the screenshots. The Varanus login theme: `desktop_check` in the
same test from the published repos, 2026-12-20 (docs/research/branding.md "VM tests from the
published repos"). Own login theme across an update: by hand in the look VM 2026-12-20
(docs/research/branding.md "Admin's and user's choices across an update"). Not yet on hardware.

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
KWallet SHALL be off for every user until they turn it on: no wallet is created, no KWallet
daemon keeps running and no app prompts for a wallet (decisions.md "KWallet off by default").
A user's own setting SHALL win, and removing a default app SHALL NOT turn KWallet back on.
Verified by: `tests/kwallet/disabled-test.sh` (container, 2026-12-14: both daemons exit, a
user's `~/.config/kwalletrc` wins) and `tests/installer/agama-vm-test.sh` (ISO Build15.2,
2026-12-14: no wallet and no daemon after the login).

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
For a user who hasn't changed it, Plasma's file search SHALL index file names and SHALL NOT
read file content. Search by name SHALL keep working. A user who turns content indexing on in
the File Search settings SHALL get it, with no install, and updates SHALL NOT turn it off
again. Files Baloo already indexed by name SHALL get their content when they change or when the
user rebuilds the index (`balooctl6 purge`), as the release notes for this default say. Removing a default app SHALL NOT turn content indexing back on.
Verified by: `tests/installer/agama-vm-test.sh` `baloo_check` (New user; full install from
the published repos, Secure Boot on and off, 2026-12-18); `tests/varanus-desktop-kde/install-test.sh`
(the vendor file and a user's `only basic indexing=false` winning); VM by hand, docs/research/baloo.md
"Plasma's File Search page" (User turns content indexing on, with a package reinstall standing
in for `zypper dup`). Default app removed: the install test's `zypper rm kate` removes only
kate, kate-plugins and varanus-desktop-kde, so `varanus-desktop-kde-settings` and its
`baloofilerc` stay (2026-12-18).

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
Heroic), and Steam's, Lutris', Bottles', Heroic's and Wine's own folders, native and Flatpak,
even if the user turns on hidden-folder indexing. A user SHALL be able to remove a folder from
that list in the File Search settings, and their list SHALL win over later updates.
Verified by: `tests/installer/agama-vm-test.sh` `baloo_check` (Game installed in ~/Games, with
a test file standing in for a game; full install, Secure Boot on and off, 2026-12-18);
`tests/baloo/test.sh` (Hidden folders turned on; Existing install updated, in a container);
VM, docs/research/baloo.md "In a Plasma session" (Existing install updated: `gamer`'s 0.2.0
index) and "Plasma's File Search page" (User edits the list, with a package reinstall standing
in for `zypper dup`).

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
GTK apps (Lutris, Bottles, Steam's dialogs) SHALL get the trash, removable-media and
network locations through gvfs, the Breeze GTK theme and the fonts they expect, as on stock
Tumbleweed KDE (decisions.md "Desktop Recommends"). A file chooser opened through the desktop
portal SHALL be KDE's file dialog, Plasma's default.
Verified by: `tests/varanus-desktop-kde/install-test.sh` (container, 2026-12-14: each package
installed), and by hand in the VM installed from ISO Build15.2 (2026-12-14: both dialogs, GTK 3
and GTK 4; docs/research/desktop-kde.md "GTK file dialogs"). Network locations: not yet.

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
