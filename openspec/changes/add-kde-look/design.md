# Design: add-kde-look

## Context

Motivation: proposal.md "Why". Requirements: `specs/desktop-kde-look`. Components, licenses and
how Plasma applies a vendor theme: docs/research/desktop-look.md.

Tumbleweed behavior this design relies on (Plasma 6.8.4, read 2026-12-14 unless noted):

| Behavior | Status |
|---|---|
| `LookAndFeelPackage` in a vendor `kdeglobals` picks the theme; its `defaults` become a layer under the user's files; its layout script runs only for a user without panels | Read in source (desktop-look.md "Second pass") and seen in a session (task 1.3) |
| Login shells set `XDG_CONFIG_DIRS=/etc/xdg:/usr/local/etc/xdg:/usr/etc/xdg` | Read in aaa_base's `xdg-environment.sh`. The Plasma session has it, with `~/.config/kdedefaults` first (task 1.3) |
| `plasma6-branding-openSUSE` owns `/etc/xdg/kdeglobals` | Read from the RPM |
| Scripting offers `panel.hiding = "dodgewindows"`, `panel.lengthMode`, `panel.floating`, `applicationExists()` | Read in plasma-workspace `shell/scripting` |
| The task manager doesn't filter out pins of missing apps; they get a blank page icon | Seen in the VM (task 1.4) |
| plasma6-systemmonitor requires ksystemstats6, which has the CPU, GPU and memory sensors | Read from the RPMs |
| Desktop files: `steam`, `net.lutris.Lutris`, `org.kde.konsole`, `org.kde.dolphin`; Discord on Flathub: `com.discordapp.Discord` | Read from the RPMs and Flathub. Brave's is `brave-browser`, read from its RPM |
| Klassy 6.7.3 and Panel Colorizer 8.3.0 build on Tumbleweed | Their authors' OBS projects succeed, and both run on 6.8.4 (tasks 1.1 and 1.2) |

## Goals / Non-Goals

**Goals:**
- Everything is a vendor default under `/usr`; nothing writes to a user's home.
- If a part breaks or goes missing, the session falls back to Breeze instead of failing.

**Non-Goals:**
- Changing panels of users who already have some.
- Klassy inside Flatpak apps. They use their runtime's style.

## Decisions

### D1. Four upstream packages in `:Core`, built from pinned sources
`varanus-desktop-kde` is in `:Core` and will need them, and `:Core` must stay installable alone
(decisions.md "Gaming meta-package"). Each uses `obs_scm` with a pinned revision (decisions.md
"Source delivery"). Klassy and Panel Colorizer are compiled for x86-64-v3, so they carry the CPU
check and are required as `(<pkg> if varanus-needs-x86-64-v3-cpu)` (decisions.md "CPU check").
Alternatives: a new `:Desktop` subproject (one more repo on every system, for four packages);
`:Gaming` (wrong layer).

### D2. The look is a subpackage of `desktop-kde/`: `varanus-desktop-kde-look`
It holds the global theme, `Varanus.colors`, the layout script, `kdeglobals` and `klassyrc`, and
requires the four packages. So the defaults and the parts they name come and go together:
removing Klassy removes the defaults, and Plasma goes back to Breeze (task 1.3).
Removing a default app removes only the meta-package, so the look stays.
The global theme's Id is `io.github.nwyfre.varanus.desktop`: reverse DNS of the GitHub account,
since there is no Varanus domain (user, 2026-12-15). Users' configs name it, so it stays.
Alternatives: put it in `varanus-desktop-kde-settings` (KWallet's setting would go away with
Klassy); in the meta-package (removing Kate would reset the look).

### D3. Vendor defaults in `/usr/etc/xdg`
`/usr/etc/xdg/kdeglobals` has only `[KDE] LookAndFeelPackage`. Everything else is in the theme's
`defaults`, so picking another theme replaces all of it. `/usr/etc/xdg/klassy/klassyrc` has
Klassy's settings. An admin's file in `/etc/xdg` wins, and there is no file conflict with
`plasma6-branding-openSUSE`; on a system that has it, its theme stays the default.
Task 1.3 confirmed that the session reads it.
KWallet's file stays in `/etc/xdg` (decisions.md "KWallet off by default").

### D4. The layout script sets up both bars
- Top: full width, floating, always visible. Launcher, spacer, clock, spacer, one
  `org.kde.plasma.systemmonitor` widget with `cpu/all/usage`, `gpu/all/usage` and
  `memory/physical/usedPercent`, system tray, Panel Colorizer. Two spacers center the clock.
  The input method widget is added for the same languages as in Plasma's default panel.
- Bottom: fit to content, centered, floating, `dodgewindows`, `org.kde.plasma.icontasks`.
- Panel Colorizer's preset goes into the widget's own config: one pill per widget, colors from
  the color scheme, native panel background hidden, `enableDBusService=false` (no Python process
  per session) and both floating-dialog options off (issue #603). Only the launcher and the system
  monitor get a side margin, through `configurationOverrides`: margins shift the clock, and this way
  it stays within 7 px of the center at 1280 wide (2.5 px at 1920).
- The system monitor's labels are CPU, GPU and RAM, with a spare alternative so they aren't cut off.
- The launcher icon is a neutral one named explicitly, because BeautyLine's `start-here*` icons may be
  other distros' logos. The branding change replaces it.

### D5. Pins are filtered with `applicationExists()`
The script runs at a user's first login and writes only the pins whose app exists. A fixed list
would show `unknown` icons for Brave and Discord today. The cost: an app installed later isn't
pinned by itself, so the Brave and Discord changes have to install before the first login or add
the pin. Alternative: a login script that keeps pins in step (it would fight the user's edits).

### D6. The panel theme is recolored at build time
Source: `EliverLara/Sweet-kde`, branch `Ambar-Blue`, commit `e8865ce` (2025-04-25), CC BY-SA 4.0.
It replaces the KDE Store tarball, whose links expire. A script in `plasma-theme/` unpacks the
`.svgz` files, maps Sweet's colors to the Varanus palette and fails on a color it doesn't know, so
a source bump can't bring blue back. The theme is named `Varanus`, with a new `metadata.json` that
credits Sweet and Helium and says it was changed (a CC BY-SA 4.0 condition).
Alternative: commit recolored SVGs (binary `.svgz` diffs, no trace of what changed).

### D7. Klassy 6.7.3 without its Qt 5 style
`BUILD_QT5=OFF`: no default app found that uses Qt 5. 6.7.3 works on Plasma 6.8.4 (task 1.1), so
upstream's `6.8temp` branch isn't needed.

### D8. Panel Colorizer requires its Python modules
Its README lists dbus-python and gobject as runtime dependencies. Our layout switches that service
off, but a user who adds the widget again gets it on. So the package requires both.
Spectacle, which only takes a saved preset's preview picture, is a Recommends: it is a default
app, and a Requires would make removing it remove the look (D2; found in review, 2026-12-15).

### D9. BeautyLine as released
Tag 3.0.5 from Garuda's GitLab, own name, artwork unchanged (decisions.md "Desktop look"). Only its
24 symlinks with absolute targets are dropped: 23 point into the authors' home directories and
one to a Breeze Dark icon that Inherits still supplies (review, 2026-12-15).

### D10. `klassyrc` changes only shape and behavior (user, 2026-12-15)
Colors come from `Varanus.colors`. `klassyrc` sets five things and leaves the rest to Klassy's
defaults (title-bar height, button order, shadows, title alignment), so an upstream update has
little to break: window corners rounded like the top-bar pills (14 px); plain icon buttons, not
colored dots, with a teal hover and a red hover on close; solid title bars, so KWin doesn't blur
behind every window; a thin window outline. Key names: from Klassy's source, at task 4.1.
Alternative: no `klassyrc` (Klassy as released; looks close to Breeze).

## Risks / Trade-offs

- [A new Plasma version breaks Klassy or Panel Colorizer] → A style or decoration that doesn't
  load should fall back to Breeze (inferred; task 1.3 tried only Klassy and the defaults both gone). OBS rebuilds
  both against each snapshot, so a build break shows there first. Then pin an upstream commit or patch.
- [Panel Colorizer crash loop (#603)] → Both options that trigger it stay off; the VM test
  looks for `plasmashell` core dumps.
- [Reading GPU use may keep a hybrid laptop's second GPU awake and cost battery] → Inferred, not
  measured. Task 6.2 checks it on hardware. If so, ask the user whether to drop the GPU sensor.
- [Later changes to the theme's `defaults` don't reach users who already have it] → Accepted; a
  changed color file does reach them (desktop-look.md).
- [BeautyLine lacks an icon and falls back to Adwaita before Breeze] → Check the default apps'
  icons in the VM screenshots; the fallback order is upstream's.
- [CC BY-SA 4.0 theme beside GPL code] → Separate packages with their own license tags and texts.

## Migration Plan

1. Try the parts in the VM (tasks 1), then package, build locally and test with local RPMs.
2. With the user's OK: push, apply the four metas, let them build, then push `desktop-kde` with
   the new Requires. The order matters: a published meta-package whose parts are missing blocks
   `zypper dup` and new installs.
3. Run the VM test against the published packages.

Rollback: release `varanus-desktop-kde` without the look Requires and mark the subpackage obsolete.
Plasma then goes back to Breeze at the next login; users keep their panels.
