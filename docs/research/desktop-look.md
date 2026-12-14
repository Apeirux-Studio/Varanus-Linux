# Desktop look: candidate components (researched 2026-12-14)

Not run on Tumbleweed yet: everything here is read from upstream repos, OBS and the KDE
Store, labeled "unverified" until a VM test. Feeds decisions.md "Desktop look" and the
later OpenSpec change for it (after `add-desktop-kde`).

## Availability and license

| Component | In Tumbleweed? | Upstream | License | Note |
|---|---|---|---|---|
| Kvantum 1.1.9 | yes (`kvantum-qt6`, `kvantum-manager`) | tsujan/Kvantum | GPL | not chosen |
| Klassy 6.7.3 | no | paulmcauley/klassy, official OBS `home:paulmcauley` (`home:paul4us` is only a link to it) | GPL-2.0-or-later | builds on Tumbleweed; no 6.8 claim in release notes; its spec also builds a Qt 5 style |
| Panel Colorizer 8.3.0 | no | luisbocanegra/plasma-panel-colorizer, OBS `home:luisbocanegra` | GPL-3.0 | OBS package includes the C++ plugin; spec has `Requires: spectacle, glib2` only, but README lists python3-dbus and python3-gobject at runtime |
| Sweet Ambar Blue Plasma theme | no | KDE Store 1897309 (EliverLara), tarball only | CC BY-SA 4.0 | "based on Helium": its license is unchecked. Metadata says Plasma 5 |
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

## To verify before shipping (unverified)

1. License of Helium (base of Sweet's panel theme), and whether CC BY-SA 4.0 fits our
   packaging and a recolored derivative.
2. Sweet panel theme on Plasma 6.8 (metadata says Plasma 5).
3. Klassy on Plasma 6.8 in a VM; whether the Qt 5 part can be split off.
4. Panel Colorizer with the pill preset on Plasma 6.8.
5. Applying the look to new users only (look-and-feel `defaults`, skel).
6. Contrast of the Varanus color file, at least 4.5:1 for text.
