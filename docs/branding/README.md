# Varanus branding art

The shipped art is rebuilt in layers in `branding/art/` and rendered when `varanus-branding`
builds ("Layers" below). The two concept images here are references only: they are not
shipped, and no package or image may use them directly.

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
- The swoosh background is drawn for 3:2. It must not crop or stre## Layers (design.md D2)

All in `branding/art/`, committed:

| Layer | What | Made by (developer only) |
|---|---|---|
| `head.png` | the lizard head, 1600×737, edges filled, hexagon lines removed | `cut-layers` (Real-ESRGAN 4× from `splash-2026-12.webp`, `fill-holes.py`) |
| `swoosh.png` | the swoosh background, 3840×2160, logo area navy | `cut-layers` |
| `wordmark.svg` | "VARANUS", "OS" and the side rules as geometry (the "A" has no crossbar) | drawn by hand |
| `tagline.svg` | "ENGINEERED FOR PERFORMANCE." as outlines (Saira, OFL) | `make-tagline` from `tagline-src.svg` |
| `hexagons.svg` | the fading hexagon pattern | `make-hexagons.py` |
| `mark.svg` | the simplified mark for 16 to 48 px (launcher) | drawn by hand |

Compositions: `logo.svg` (head, wordmark, tagline) and `background.svg` (navy, swoosh, hexagons)
in the 1672×941 reference frame, `icon.svg` (the head on a navy plate), `sddm-preview.svg`, and
the small UI images in `plymouth/` and `grub/`. License: `CC-BY-SA-4.0` (`branding/LICENSE`).

## Re-render

- `branding/art/render OUT` writes every PNG (wallpapers at each size, the lock and login
  background, the splash watermark and spinner, the GRUB theme, icons) with only bash, awk and
  `rsvg-convert`; it is what the package's `%build` runs. In the tools container:
  `tools/tw bash -c 'branding/art/render /work/build-out/art-render'`. About 10 s, 123 files.
- `branding/art/render --compare OUT` (on the host, after `cut-layers`) also writes a comparison with the
  reference and icon sheets to `OUT/compare/`.
- Changing a raster layer: `branding/art/get-tools` once (Real-ESRGAN, fonts, the `varanus-art`
  Inkscape image), then `branding/art/cut-layers`; Inkscape only through `branding/art/inkscape`.
  `rsvg-convert` loads an `<image>` only from the SVG's own folder or below.
- Check small icons at their real size, or rendered larger from the vector, never blown up
  pixel by pixel. Then `tools/local-build branding` (its `%check` checks every image's size and
  that it is truecolor).

Sizes, render choices and test results: docs/research/branding.md.

## Splash choice (design.md D3)

A Plymouth `two-step` theme, as Tumbleweed's spinner: the full logo as the watermark on plain
navy with a teal spinner, no progress bar. two-step already draws the password, message,
shutdown, reboot and offline-update screens. It draws the watermark at its own pixel size, sized
for 1920×1080: a 4K screen at device scale 1 shows it sharp at half the relative size, one at
scale 2 (above 160 DPI) at the 1080p size, a little soft (accepted 2026-12-18). The swooshes stay
off the boot splash, since two-step tiles a background image rather than scaling it. Rejected: a
`script` theme (every screen to write and test), `bgrt` (shows the firmware's logo).
