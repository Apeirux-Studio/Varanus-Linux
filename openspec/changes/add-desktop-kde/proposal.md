# Proposal: add-desktop-kde

## Why

The Varanus ISO installs `varanus-base` and nothing more. There is no desktop, no
display manager and no gaming software: the first boot ends at a text login. Phase 5
needs a Varanus OS that installs as a KDE Plasma gaming desktop. Without patterns or
Recommends (decisions.md "Patterns and recommends"), that desktop has to be one explicit
package: `varanus-desktop-kde` (decisions.md "Desktop").

## What Changes

- New meta-package `varanus-desktop-kde` (new directory `desktop-kde/`, OBS
  `home:johnny_swingdice:Varanus:Core`). Its Requires:
  - The Plasma desktop, SDDM, and the KDE apps and add-ons that the 2026-12-12 audit marked
    `varanus-desktop-kde (planned)` in `docs/recommends-baseline.txt`.
  - The GTK and desktop packages stock Tumbleweed KDE gets, plus gstreamer-plugins-bad
    and geoclue2 (decisions.md "Desktop Recommends").
  - `flatpak`, `flatpak-remote-flathub`, `discover6-backend-flatpak` and
    `google-noto-coloremoji-fonts` (system-config.md "varanus-desktop-kde").
- **geoclue2 is installed but off by default.** `varanus-settings` (desktop-agnostic,
  `settings/`, OBS `:Core`) ships a geoclue drop-in that disables every location source
  (IP and Wi-Fi lookup, modem, GPS, NMEA).
  An app that asks for a location gets none until the user turns it on with a drop-in of
  their own. Chosen by the user, 2026-12-13. This is a new decision, recorded with /decide
  during the change.
- Installer (`varanus-installer`, `installer/`, OBS `:Core`): the product file's
  `mandatory_packages` adds `varanus-desktop-kde` and `varanus-gaming`. The installed
  system then boots into the SDDM graphical login, with Plasma and the gaming set in
  place. The ISO (`images/`, OBS `:Images`) needs a rebuild, but its kiwi file doesn't change.
- `tools/recommends-drift` drops its `pattern:kde` stand-in, since the product file now
  names the real packages. The `(planned)` entries in `docs/recommends-baseline.txt` that the
  package now requires come out of the baseline.
- Not in this change, each in a later change: Brave and its repo (decisions.md "Browser";
  the repo's home is still open), the Baloo vendor default (where KF6 Baloo reads one is
  unverified), fontconfig tweaks, Varanus branding and the GRUB theme, and the first-boot helper.

## Capabilities

### New Capabilities
- `desktop-kde`: what the KDE edition's installed desktop provides. A graphical login into
  Plasma, the default KDE apps, GTK app integration (gvfs, the GTK portal, fonts), media
  playback through GStreamer, and Flatpak with Flathub.
- `location-service`: location lookups are off until the user turns them on. This holds
  for every desktop edition.
- `installer-software`: what the installer puts on the target system for an edition: the
  base set, the gaming set and that edition's desktop.

### Modified Capabilities
None. `package-dependencies` (Recommends off) applies unchanged to the new package.

## Impact

- New package: `varanus-desktop-kde` (spec, changes, rpmlintrc), with a test in
  `tests/varanus-desktop-kde/`.
- Changed packages: `varanus-settings` (geoclue drop-in, version bump) and
  `varanus-installer` (product file `installer/varanus.yaml`, version bump).
- Tooling and docs: `tools/recommends-drift`, `docs/recommends-baseline.txt`,
  `tests/installer/agama-vm-test.sh` (desktop checks), `README.md` layout table.
- Install size grows by the whole Plasma and gaming set. The ISO test install takes longer.
  The ISO itself doesn't grow: Agama installs from the repos.
- OBS writes (user OK): push `varanus-settings`, `varanus-desktop-kde` and the installer bump to `:Core`, then
  rebuild the ISO in `:Images`.
- Decisions relied on: "Desktop", "Desktop Recommends", "Patterns and recommends",
  "Installer", "ISO type", "Gaming meta-package", "Codecs and NVIDIA" (gstreamer-plugins-bad
  from Tumbleweed Oss is the redistributable build). New: "Location service off by default"
  (geoclue2). How the product file picks the desktop needs no new entry (design.md D1).
