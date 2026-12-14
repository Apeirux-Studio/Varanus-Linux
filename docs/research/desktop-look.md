# Desktop look: candidate components (researched 2026-12-14)

Not run on Tumbleweed yet: everything here is read from upstream repos, OBS and the KDE
Store, labeled "unverified" until a VM test. Feeds decisions.md "Desktop look" and the
later OpenSpec change for it (after `add-desktop-kde`).

## Availability and license

| Component | In Tumbleweed? | Upstream | License | Note |
|---|---|---|---|---|
| Kvantum 1.1.9 | yes (`kvantum-qt6`, `kvantum-manager`) | tsujan/Kvantum | GPL | not chosen |
| Klassy 6.7.3 | no | paulmcauley/klassy, official OBS `home:paulmcauley` (`home:paul4us` is only a link to it) | GPL-2.0-or-later | builds on Tumbleweed; no 6.8 claim in release notes; the Qt 5 style is a CMake option (`BUILD_QT5`) |
| Panel Colorizer 8.3.0 | no | luisbocanegra/plasma-panel-colorizer, OBS `home:luisbocanegra` | GPL-3.0 | OBS package includes the C++ plugin; spec has `Requires: spectacle, glib2` only, but README lists python3-dbus and python3-gobject at runtime |
| Sweet Ambar Blue Plasma theme | no | KDE Store 1897309 (EliverLara), tarball only | CC BY-SA 4.0 | "based on Helium": also CC BY-SA 4.0 (see below). Metadata says Plasma 5 |
| Sweet repo (`Ambar-Blue` branch) | no | EliverLara/Sweet | GPL-3 | has a Plasma 6 global theme, Kvantum, Aurorae, SDDM (Qt 5 imports); sets Candy icons |
| BeautyLine | no | Garuda fork, gitlab.com/garuda-linux/themes-and-settings/artwork/beautyline | GPL-3.0 | author asks not to rebrand or modify (courtesy, not a license term) |
| Better Blur DX 2.6.0 | no (two OBS copies broken or disabled) | xarblu/kwin-effects-better-blur-dx | GPL-3.0 | needs the exact KWin build; "Plasma 6.8 support" since 2.6.0 |
| KDE Material You Colors 2.3.0 | no | luisbocanegra, OBS `home:luisbocanegra` | GPL-3.0 | needs python-materialyoucolor and pywal16 (also in that OBS project) |
| Union (KDE) | no | Plasma 6.8 opt-in | | not the default in 6.8 |

KWin plugins check the exact version: `KWIN_PLUGIN_VERSION_STRING` is "6.8.4" in
Tumbleweed's `kwin6-devel` (`usr/include/kwin/config-kwin.h`).

## Findings that drove the choices

- Better Blur DX: open issue #91 (games run slower or stutter, Plasma 6.6, AMD and NVIDIA),
  #97 (RDNA2 GPU resets on Plasma 6.7, fixed 2026-06-20), #134 (Fedora package pinned
  `kwin = 6.7.5`, upgrade left a black screen). Left out of the defaults.
- Panel Colorizer: open issue #603 (Plasma 6.8 crash loop). It needs
  `nativePanel.floatingDialogs` and `floatingDialogsAllowOverride` both on; the author
  couldn't reproduce. The Varanus preset keeps both off. #209 (crash on install) was a stale
  manually built plugin. Three releases since 2026-11-11.
- Sweet Ambar Blue colors against the Varanus palette (computed): white on `#0072ff` 4.29:1,
  inactive text `#666a73` on `#1c1c21` 3.13:1 (both under 4.5). Varanus navy `#060b12` on
  teal `#12a4bc` 6.64:1; white on deep teal `#0b7285` 5.59:1; light `#dae4ec` on surface
  `#1a2836` 11.63:1.
- Sweet's Aurorae decoration is the colored-dot style the user doesn't want. Aurorae still
  ships in Tumbleweed (`aurorae6` 6.8.4).

## Second pass: sources read for the proposal (2026-12-14)

Read from upstream sources, RPM contents and OBS's public API; nothing run in a session yet.

**Licenses.** Helium (github.com/mcder3/Helium-Plasma-Theme) is CC BY-SA 4.0 in its README,
license files and metadata. Sweet-Ambar-Blue's tarball carries the same license and credits
Helium. A recolored, credited derivative can ship under CC BY-SA 4.0.

**How Plasma 6.8.4 applies a vendor global theme** (plasma-workspace `startplasma.cpp`,
`klookandfeelmanager.cpp`, `shellcorona.cpp`):
- `LookAndFeelPackage` under `[KDE]` in a vendor `kdeglobals` names the theme. Tumbleweed's
  `plasma6-branding-openSUSE` does this in `/etc/xdg/kdeglobals`.
- At login, if `~/.config/kdedefaults/package` names another theme, Plasma writes the theme's
  `defaults` to `~/.config/kdedefaults/`. That is a defaults layer, so the user's own files win.
- The panel layout comes from the theme's `contents/layouts/org.kde.plasma.desktop-layout.js`,
  run only as the default layout. Inferred: a user who already has panels keeps them, but one
  who never picked a global theme gets the new colors and icons at the next login.
- Later edits to the theme's `defaults` don't reach a user whose `package` file already names it.
  A changed color file does (`ColorSchemeHash`).

**Components:**
- Klassy 6.7.3 (the latest release) builds in `home:paulmcauley` for Tumbleweed. Its Plasma 6.8
  work is in an unreleased branch, `6.8temp` (last commit 2026-11-14). Settings are in
  `klassy/klassyrc`, style and title bars both. Names: `widgetStyle=Klassy`,
  `library=org.kde.klassy`, `theme=Klassy`. VLC in Tumbleweed uses Qt 6, so `BUILD_QT5=OFF` looks safe.
- Panel Colorizer 8.3.0 builds in `home:luisbocanegra` for Tumbleweed. Its D-Bus service
  (`enableDBusService`, on by default) starts a Python process that needs dbus-python and
  gobject (`python313-dbus-python`, `python313-gobject`); switching it off in our layout should
  avoid that process. Its spec has `ExclusiveArch: x86_64`, which needs `x86_64_v3` for us. Issue #603 is still open.
- Sweet theme: the KDE Store tarball (2.3, 1.2 MB, sha256
  `ae18a0029f22f0a1925708bf467c2b3949360c483328b4cf44dcd0d6bf922a7c`) has expiring download
  links, so `#!RemoteAsset` can't use it. Source to use instead (checked 2026-12-14):
  `EliverLara/Sweet-kde` on GitHub, branch `Ambar-Blue`, commit `e8865ce` (2025-04-25), same
  license; not compared file by file with the tarball. Most SVGs hardcode colors (`#0072ff`, `#161925`, `#101013`), so editing
  the `colors` file isn't enough: the SVGs need a color map too. KF6 still reads
  `metadata.desktop`, with a warning; ship a `metadata.json`.
- BeautyLine 3.0.5 (tag, 2026-07-18): 3174 files, 23 dangling symlinks, no `myrlyn` icon.
  `Inherits=hicolor,Adwaita,breeze`, so missing icons may come from Adwaita before Breeze. It
  carries other distros' logos; look at its `start-here*` icons before using one for the launcher.

## To verify before shipping (unverified)

1. Done 2026-12-14: Helium's license (above).
2. Sweet panel theme on Plasma 6.8 (metadata says Plasma 5).
3. Klassy 6.7.3 on Plasma 6.8 in a VM; if it fails, a pinned `6.8temp` commit.
4. Panel Colorizer with the pill preset on Plasma 6.8.
5. The vendor `kdeglobals` in a first login, and what an existing user gets.
6. Contrast of the Varanus color file, at least 4.5:1 for text.
