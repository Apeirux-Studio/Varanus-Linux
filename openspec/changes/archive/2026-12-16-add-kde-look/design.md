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
| A global theme's `defaults` can pick the desktop containment: `[Desktop][org.kde.plasma.desktop] Containment=`, read before the shell's `org.kde.plasma.folder`, for new desktops only | Read in plasma-workspace 6.8 `ShellCorona::defaultContainmentPlugin`, seen with a new user (task 5.3) |
| Konsole reads `konsolerc` from `/usr/etc/xdg` and profiles and color schemes from `/usr/share/konsole` | Seen with a new user (task 5.3) |
| With Klassy missing, KWin uses Breeze title bars ("Could not locate decoration plugin") and apps the Breeze style | Seen with only the klassy RPM removed (task 5.3) |
| Kickoff's panel icon fills the panel height; tray icons are 22 px (`scaleIconsToFit` rounds down to 16 in a thin bar); a Panel Colorizer vertical margin shrinks the widget and its pill alike | Read in plasma-desktop and plasma-workspace 6.8 QML and Panel Colorizer's `CustomBackground.qml`, seen in the VM (task 5.3) |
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
It holds the global theme, `Varanus.colors`, the layout script, the launcher icon, `kdeglobals`,
`klassyrc` and the Konsole files (D11). It requires Panel Colorizer, BeautyLine and the panel
theme, so those and the defaults come and go together: removing one removes the defaults, and
Plasma goes back to Breeze (task 1.3). Klassy is required by the meta-package instead, like a
default app (user, 2026-12-15; decisions.md "Desktop look"): removing it keeps the look, and KWin
and Qt fall back to Breeze for title bars and style by themselves (task 5.3).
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
- Top (user, 2026-12-15, task 5.3): full width, not floating, always visible, 36 px at the default
  font size; the pills are 32 px with 2 px above and below, radius 11, a 1 px teal border, teal
  text, 12 px inner side padding, 6 px apart (fixed spacers, Panel Colorizer islands, widget
  spacing 0). Launcher, spacer, `org.kde.plasma.icontasks` with no pins (open apps), spacer,
  clock (fixed 8 pt), spacer, one
  `org.kde.plasma.systemmonitor` widget with `cpu/all/usage`, `gpu/all/usage` and
  `memory/physical/usedPercent`, fixed spacer, system tray, Panel Colorizer. Two expanding
  spacers center the clock. Plasma sizes them without the pills' side margins, so each gets a
  negative margin through Panel Colorizer: the margins of the pills on its outer side and half
  the clock's (task 5.4). Panel Colorizer's settings reach spacers only when its two spacer
  blacklists are off; the fixed spacers then get an override that switches the pill off.
  No input method widget, unlike Plasma's default panel for CJK and other languages (user,
  2026-12-15, task 5.4): Varanus installs no input method, so it is always idle, and Plasma
  gives an idle one a 32 px cell, a blank space in the tray's pill. An input method the user
  installs, such as fcitx5, shows its own tray icon. With no app open the open-apps pill stays
  as an empty 18 px pill (user, 2026-12-15): Plasma's task manager keeps that width when empty,
  and Panel Colorizer 8.3.0 has no setting for it.
- Bottom: fit to content, centered, floating, `dodgewindows`, `org.kde.plasma.icontasks`.
- Panel Colorizer's preset goes into the widget's own config: one pill per widget, colors from
  the color scheme, native panel background hidden, `enableDBusService=false` (no Python process
  per session) and both floating-dialog options off (issue #603). Every pill has the same 12 px
  side margin; only the first of Panel Colorizer's two borders is on (both drew a 2 px line).
- The system monitor's labels are CPU, GPU and RAM, with a spare alternative so they aren't cut off.
- The launcher icon is our own `varanus-launcher.svg` (four squares, MIT) in hicolor, because
  BeautyLine's `start-here*` icons may be other distros' logos. It has an empty edge: Kickoff's
  icon fills the panel height and has no size setting, and the edge keeps it the size of the tray
  icons. The branding change may replace it with a logo drawn the same way.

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

### D11. A plain desktop, and Konsole in the Varanus colors (user, 2026-12-15)
The theme's `defaults` set `[Desktop][org.kde.plasma.desktop] Containment=org.kde.desktopcontainment`.
Plasma reads it before the shell's folder view, only when it creates a desktop, so existing users
keep theirs. Konsole: `/usr/share/konsole/Varanus.colorscheme` and `Varanus.profile`, and
`/usr/etc/xdg/konsolerc` with `DefaultProfile=Varanus.profile`; a user's `~/.config/konsolerc`
wins. The look owns `/usr/share/konsole` and doesn't require Konsole, a default app. Colors from
`Varanus.colors`: background `#0b131c` (View), foreground `#dae4ec`; red, green, yellow, magenta
and cyan from Negative, Positive, amber, Visited and teal; faint is 35 % toward the background.
Alternatives: a folder view on an empty `~/Desktop` (icons come back with the first file there);
Konsole's Breeze scheme (doesn't match).

## Risks / Trade-offs

- [A new Plasma version breaks Klassy or Panel Colorizer] → A style or decoration that doesn't
  load falls back to Breeze (seen for a missing Klassy, task 5.3; a Klassy that fails to load
  against a new Plasma is still inferred). OBS rebuilds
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
