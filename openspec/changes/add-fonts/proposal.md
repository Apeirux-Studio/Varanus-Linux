# Proposal

## Why

A Varanus install in English shows boxes for Chinese, Japanese, Korean, Arabic, Hebrew, Indic
and Thai text, in Brave (example.org, seen in `add-brave` task 4.2), store pages, game names
and chat. Stock Tumbleweed does the same: it adds fonts only for the install language
(docs/research/fonts.md). Tumbleweed also antialiases text with RGB subpixels, which gives
colored fringes on OLED, BGR and rotated screens, common among gaming monitors.

## What Changes

- Every Varanus install gets Noto Sans for the major living scripts, whatever its language:
  the four regional CJK fonts (Japanese, Korean, Simplified and Traditional Chinese), Arabic,
  Hebrew, Armenian, Georgian, Devanagari, Bengali, Gurmukhi, Gujarati, Oriya, Tamil, Telugu,
  Kannada, Malayalam, Sinhala, Thai, Lao, Khmer, Myanmar, Ethiopic, and the two Noto symbol
  fonts. About 270 MiB, all from Tumbleweed Oss.
- Text is antialiased in grayscale by default instead of RGB subpixel. A user's own choice
  in the desktop's font settings, and an admin's `/etc/fonts/local.conf`, still win.
- Fonts and rendering are desktop-agnostic: a later COSMIC edition gets the same.
- Not in scope: the fonts stock gets from patterns that Varanus lacks (`dejavu-fonts`,
  `google-carlito-fonts`, `ghostscript-fonts-std`); what an Agama install in Japanese or
  Chinese adds through the locale (`ibus`, `mozc` and more with `zypper addlocale ja`); hinting
  and other rendering settings, which stay Tumbleweed's.

## Capabilities

### New Capabilities
- `system-fonts`: which scripts every Varanus install can display, and its default text
  rendering, with the user's and admin's overrides.

### Modified Capabilities
(none)

## Impact

- Packages: `varanus-base` (new conditional Requires on the fonts) and `varanus-settings` (a
  fontconfig file), both in `home:johnny_swingdice:Varanus:Core`. The ISO
  (`home:johnny_swingdice:Varanus:Images`) picks them up at its next rebuild.
- Disk: about 270 MiB more per install. Download: the same, once.
- Decisions relied on: decisions.md "Fonts" (2026-12-17), "GLib app index" (the
  `(X if Y)` Requires pattern in `varanus-base`), "Desktop" (desktop-agnostic base and
  settings), "Patterns and recommends" (Requires, not Recommends).
- `tools/recommends-drift`: the new fonts appear on the Varanus side only; nothing to triage
  expected.
- Existing installs get the fonts and the grayscale default at their next `zypper dup`.
