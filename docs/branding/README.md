# Branding concept (reference only)

Both images are references for the branding change. They are not shipped, and no package
or image may use them directly.

- `concept-2026-12.png` (1536×1024, saved 2026-12-17): the logo and Plymouth splash concept
  sheet. It shows the full logo with the tagline "Engineered for performance.", a horizontal
  lockup, the mark alone, a gray one-color variant, a light-background variant, and a boot
  splash mock.
- `splash-2026-12.webp` (1672×941, 16:9, saved 2026-12-18): the splash alone, close to the
  sheet's mock: logo, tagline, progress bar and page dots on the swoosh background, with a
  hexagon pattern on the right. Its only text is "VARANUS OS" and the tagline (checked
  2026-12-18: no "openSUSE" or SUSE text, no Geeko).

## Origin

The project owner made both images with an AI image generator (stated 2026-12-18). They
converted the PNGs to WebP and SVG and tweaked them a little along the way. The files carry no
metadata (no EXIF, XMP or C2PA). Two auto-traced SVGs (about 60 gradient-filled paths each,
garbled small text, the amber eye lost in the sheet's logos) and a WebP copy of the sheet,
identical pixel for pixel, were not kept.

## Palette

Sampled from the sheet:

| Role | Hex |
|------|-----|
| Navy (background) | `#060b12` |
| Surface | `#1a2836` |
| Teal (accent) | `#12a4bc` |
| Deep teal | `#0b7285` |
| Steel | `#6a8599` |
| Amber (eye) | `#ec9a1e` |
| Light (text) | `#dae4ec` |

Contrast: use navy text on teal buttons; white on teal fails (2.97:1). Light themes need deep
teal for the accent.

## Splash: where the shipped theme differs from the mock

- A Plymouth two-step theme with a spinner (design.md D3), not the mock's progress bar and page dots.
  Plymouth's boot progress is an estimate, so a bar jumps or stalls.
- No live text. Plymouth draws text with the font in the initrd, so the tagline, if kept, is
  part of the logo image, and "Initializing system..." is dropped.
- States the mock lacks: password prompt (encrypted disk), shutdown/reboot, offline update.
- The swoosh background is drawn for 3:2. It must not crop or stretch on 16:9, ultrawide
  and 4K: make it a separate layer, or use plain navy with the logo centered.

## Before any asset ships

- Rebuild in layers (decisions.md "Branding art"): wordmark, tagline and hexagons as SVG
  geometry (the wordmark's "A" has no crossbar, so outlines, not a font); the lizard head
  upscaled and cleaned (about 800 px wide in the splash, about 300 px on the sheet); the
  swoosh as its own background layer.
- A simplified mark for 16–48 px (start-menu icon, favicon, tray); the detailed head does
  not read at that size. The gray variant is the closest starting point.
- License: artwork is `CC-BY-SA-4.0` (README.md "License"), covering whatever copyright
  exists in it. Copyright in AI-generated images is doubtful (see "Origin"); the name and
  logo are protected by TRADEMARKS.md. Decided 2026-12-18 (docs/decisions.md "Branding art"):
  ship this art, rebuilt in layers for 4K, rather than wait for a human redraw.
