# Branding concept (reference only)

`concept-2026-12.png` (1536×1024) is the logo and Plymouth splash concept sheet, shared by
the project owner in chat (saved 2026-12-17). It is a reference for the branding change. It
is not shipped, and no package or image may use it directly.

The sheet shows the full logo with the tagline "Engineered for performance.", a horizontal
lockup, the mark alone, a gray one-color variant, a light-background variant, and a boot
splash mock.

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

- A Plymouth script theme with a spinner, not the mock's progress bar and page dots.
  Plymouth's boot progress is an estimate, so a bar jumps or stalls.
- No live text. Plymouth draws text with the font in the initrd, so the tagline, if kept, is
  part of the logo image, and "Initializing system..." is dropped.
- States the mock lacks: password prompt (encrypted disk), shutdown/reboot, offline update.
- The swoosh background is drawn for 3:2. It must not crop or stretch on 16:9, ultrawide
  and 4K: make it a separate layer, or use plain navy with the logo centered.

## Before any asset ships

- Redraw the logo and wordmark as SVG. The sheet is raster, each logo about 300 px wide.
  The wordmark's custom letters (the "A" has no crossbar) need outlines, not a font.
- A simplified mark for 16–48 px (start-menu icon, favicon, tray); the detailed head does
  not read at that size. The gray variant is the closest starting point.
- Settle origin and license of the artwork. Artwork is `CC-BY-SA-4.0` (README.md "License");
  if the sheet came from an image generator, copyright in it is doubtful, and a human-made
  SVG redraw is what would carry that license. The name and logo stay under TRADEMARKS.md.
