# Design

## Context

See proposal.md "Why". The choices are settled in decisions.md "Fonts" (2026-12-17): which
fonts, grayscale, and `varanus-base` plus `varanus-settings` rather than the KDE package.
Today `varanus-base` 0.6.5 holds only Requires, some of them conditional
(`(desktop-file-utils if libgio-2_0-0)`, decisions.md "GLib app index"). `varanus-settings`
0.7.0 ships vendor config files and co-owns directories of packages it doesn't require (the
geoclue drop-in). `varanus-desktop-kde` ships a vendor `kdeglobals`.

Tumbleweed behavior this relies on, verified 2026-12-17 (docs/research/fonts.md):
- `fonts-config` writes `/etc/fonts/conf.d/10-rendering-options.conf`, which sets `rgba` to
  `rgb` with `mode="assign"` on the pattern (`tests/fonts/render-defaults.sh`).
- `/etc/fonts/conf.d` loads in name order; `55-local.conf` (`/etc/fonts/local.conf`) and
  `56-user.conf` (the user's `~/.config/fontconfig/`) come after every `1x-` file. Tumbleweed's
  own snippets live in `/usr/share/fontconfig/conf.avail/` and `/usr/share/fonts-config/conf.avail/`,
  linked from `/etc/fonts/conf.d/` (container listing 2026-12-17; recorded in the research note
  by task 1.1).
- Each regional CJK package ships one pan-CJK variable font; the other scripts have no
  Supplements, so nothing installs them today.

## Goals / Non-Goals

**Goals:**
- One place for the font list and one for the rendering default, both desktop-agnostic.
- Prove the result by what fontconfig resolves and by what is on screen (color fringes or none),
  not only by which files exist.

**Non-Goals:**
- Changing which font is the default UI font (Noto Sans stays), font sizes, hinting, or the
  LCD filter.
- Serif and monospace variants of the new scripts (fontconfig falls back to the sans font).

## Decisions

### D1. Fonts: one conditional Requires per package in `varanus-base`
`Requires: (google-noto-sans-XX-fonts if fontconfig)` for jp, kr, sc, tc, arabic, hebrew,
armenian, georgian, devanagari, bengali, gurmukhi, gujarati, oriya, tamil, telugu, kannada,
malayalam, sinhala, thai, lao, khmer, myanmar, ethiopic, symbols and symbols2 (25 packages).
The condition is `fontconfig`, the package with the config and cache tools, which every
graphical stack brings (task 1.1 checks that `libfontconfig1` requires it).
- Why per package, not `google-noto-sans-cjk-fonts`: that metapackage is one more layer to
  remove when a user removes one CJK font, and the list stays readable next to the others.
- Why `if fontconfig`: `varanus-base` stays usable for a system with no graphics, as
  "GLib app index" does with `libgio-2_0-0`.
- Found in task 2.2 (2026-12-17): today the condition is always true. `varanus-base` brings
  fontconfig itself: `pipewire` -> `pipewire-spa-plugins-0_2` -> `libavfilter11` -> `libass9`
  -> `libfontconfig1` -> `fontconfig`. Kept anyway (user, 2026-12-17): it costs nothing and
  is still right if that chain changes. The spec's "Minimal install" scenario states it.
- Alternatives: a new `varanus-fonts` package (one more package to publish and keep in the
  installer's list, no gain over a block of Requires); in `varanus-desktop-kde` (rejected in
  decisions.md "Fonts").

### D2. Grayscale: one fontconfig file in `varanus-settings`
`/usr/share/fontconfig/conf.avail/11-varanus-grayscale.conf` sets `rgba` to `none` with
`mode="assign"` on the pattern, linked as `/etc/fonts/conf.d/11-varanus-grayscale.conf`. At 11
it reads after `fonts-config`'s 10 and before `55-local` and `56-user`, so an admin's
`local.conf` and the user's own file still win (spec "The user's and admin's rendering choices
win"). The package co-owns the two directories and doesn't require fontconfig; without it the
file does nothing. Nothing else changes: hinting, LCD filter and the CJK rules stay
`fonts-config`'s.
- Alternatives: change `USE_RGBA` in `/etc/sysconfig/fonts-config` (an admin file, filled once
  from a template; editing it breaks the vendor-config rule and wouldn't reach existing
  installs); a later number such as `60-` (would override the user's and admin's choice);
  `10-sub-pixel-none.conf` from fontconfig (already linked, but appends `none` after
  `fonts-config`'s `rgb`, which wins).

### D3. Plasma's own font settings: check first, add a KDE default only if needed
Plasma keeps its own subpixel setting (`XftSubPixel` in `kdeglobals`) and passes it to X11
apps through XSETTINGS and X resources. If its unset default is RGB, X11 apps under
XWayland (Steam, many games' launchers) could still get RGB text despite D2. Task 4.2 checks it
in the VM. If they do, `varanus-desktop-kde`'s vendor `kdeglobals` gets `XftSubPixel=none`,
which is still a default the user's choice replaces. Not decided up front because Plasma's
default isn't verified.
- Found in task 4.2 (2026-12-17): Plasma's built-in default is RGB, and with nothing set it gives
  XWayland `Xft.rgba: rgb`, so GTK3 apps forced to X11 render RGB. GTK3 apps run on Wayland by
  default, and those, Qt apps, Brave and Steam render grayscale. A vendor `XftSubPixel=none`
  makes X11 apps grayscale, but Plasma's Fonts page never writes RGB (its own default) to the
  user's `kdeglobals`, so the vendor value then beats a user's RGB choice for X11 apps.
- Decided (user, 2026-12-17): leave Plasma's default; no `XftSubPixel` in
  `varanus-desktop-kde`. X11-only apps on Plasma get RGB; a choice in Plasma's Fonts page
  works everywhere it applies. Results: docs/research/fonts.md "X11 apps and Plasma's Fonts
  settings".

### D4. How to prove it on screen
Grayscale text has only gray pixels at glyph edges; RGB subpixel text has colored ones. The
VM test screenshots Brave on a local test page with every script and counts colored edge
pixels in the text area: about 0 for grayscale, many for RGB. Boxes: the install test checks
`fc-list :lang=XX` for every script in the spec, and the same screenshot is checked by eye for
boxes.

## Risks / Trade-offs

- [About 270 MiB more per install and per download] → accepted by the user; at the measured
  3.5 MB/s per connection from U.S. mirrors (docs/research/mirrors.md) that is about a minute.
- [More fonts make fontconfig's fallback slower or pick a wrong font for Latin text] → the
  new fonts cover other scripts only; the install test checks that `sans-serif` still resolves
  to Noto Sans for English.
- [Users on a standard RGB LCD see slightly softer text] → their choice in the desktop's font
  settings wins (spec), and the research note says how.
- [A Tumbleweed `fonts-config` update renames or renumbers its rendering file] → the install
  test checks the resolved `rgba`, so the drift shows up at the next run.
- [Removing one font removes `varanus-base`] → the same as every other `varanus-base`
  Require (decisions.md "Patterns and recommends"); the spec states it.

## Migration Plan

`varanus-base` 0.7.0 and `varanus-settings` 0.8.0 publish in `:Core`; existing systems get
the fonts and the grayscale file at their next `zypper dup`. Rollback: revert the commits and
republish; the fonts then stay installed but are no longer required.
