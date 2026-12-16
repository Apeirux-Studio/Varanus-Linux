# Proposal: add-kde-look

## Why

The KDE edition installs and logs in, but it looks like stock Plasma: Breeze, one bottom panel,
no Varanus colors. The look was chosen on 2026-12-14 (decisions.md "Desktop look"). This change
ships it, so the first login shows a Varanus desktop.

## What Changes

- **Global theme.** A `Varanus` global theme becomes the default for every user who hasn't picked
  one. It sets the Klassy app style and title bars, the Varanus colors (navy, teal, amber), the
  recolored Sweet Ambar Blue panel theme and the BeautyLine icons, a plain desktop with no icons,
  and Konsole in the Varanus colors (user, 2026-12-15). It can also be picked in System Settings.
  Dark only.
- **Top bar** (chosen by the user, 2026-12-14; sizes set 2026-12-15): pills with the app launcher
  and the open apps on the left,
  the clock in the center, and on the right a pill with CPU, GPU and memory use next to the
  system tray. No virtual desktop switcher.
- **Bottom dock** (chosen by the user, 2026-12-14): a plain Plasma panel that slides away when a
  window needs the space. Pinned, left to right: Brave, Steam, Lutris, Discord, Konsole, Dolphin.
  Only apps that are installed at a user's first login get a pin.
- **New packages**, all in `home:johnny_swingdice:Varanus:Core`:

  | Package | Directory | Content |
  |---|---|---|
  | `klassy` | `klassy/` | app style and window decoration, GPL-2.0-or-later |
  | `plasma-panel-colorizer` | `plasma-panel-colorizer/` | the pills, with its C++ plugin, GPL-3.0 |
  | `beautyline-icon-theme` | `beautyline-icon-theme/` | icons, artwork unmodified, GPL-3.0 |
  | `varanus-plasma-theme` | `plasma-theme/` | Sweet Ambar Blue recolored and credited, CC BY-SA 4.0 |
  | `varanus-desktop-kde-look` | `desktop-kde/` (subpackage) | global theme, color scheme, layout, launcher icon, Konsole profile, vendor defaults |

- `varanus-desktop-kde` requires `varanus-desktop-kde-look` and Klassy; the look requires the other
  three new packages, so removing Klassy keeps the rest of the look (decisions.md "Desktop look",
  changed 2026-12-15). The installer's package list doesn't change.
- Not in this change:
  - Installing Brave (decisions.md "Browser", its own change) and Discord (from Flathub, not
    scheduled yet). Those changes must put the app in place before the first login, or add its pin
    themselves.
  - The login screen, splash, wallpaper, launcher logo and GRUB theme (the branding change).
    The login screen and the splash stay Breeze, the wallpaper stays Plasma's default.
  - A light variant, Kvantum, Better Blur DX and Material You colors (decisions.md "Desktop look").

## Capabilities

### New Capabilities
- `desktop-kde-look`: how the KDE edition looks and is laid out by default (theme, colors, icons,
  top bar, dock), and how that gives way to the user's own choices.

### Modified Capabilities
None. `desktop-kde` stays as it is: its Breeze login screen, Breeze GTK theme and default apps
don't change.

## Impact

- Four new package directories with an `obs/packages/*.meta.xml` each, and their steps in
  `.obs/workflows.yml`. Changed: `desktop-kde/` (new subpackage, version bump).
- Klassy and Panel Colorizer are the first compiled desktop add-ons we maintain. Both follow
  Plasma's releases: each new Plasma version can break them until upstream or we adapt.
- Tests: `tests/varanus-desktop-kde/install-test.sh`, `tests/installer/agama-vm-test.sh`, and a
  new contrast test for the color scheme.
- The ISO needs no rebuild: Agama installs from the repos. New installs get the look once `:Core` publishes.
- An installed system gets it with `zypper dup`. Its users keep their panels, but a user who never
  picked a global theme gets the new colors, style and icons at the next login.
- OBS and GitHub writes (user OK): the four package metas, pushes to `main`, the workflow steps.
- Decisions relied on: "Desktop look", "Desktop", "Source delivery", "CPU check", "Patterns and
  recommends", "Desktop Recommends". To update with /decide: "Desktop look" (what is in the bars)
  and "Planned OBS project layout" (desktop add-ons live in `:Core`).
