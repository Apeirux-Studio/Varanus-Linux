# Branding: Plymouth, GRUB branding and the initrd (tested 2026-12-18)

Facts for `openspec/changes/archive/2026-12-20-add-branding/` (design.md D1, D3, D5, D6). Later tasks (1.3 to 1.7, the art
tools) add their sections here.

## Splash argument, branding provides, initrd contents (task 1.2)

Run it yourself: `docker run --rm -v "$PWD/tests/branding:/t:ro" opensuse/tumbleweed bash /t/test.sh`

Setup: a plain Tumbleweed container. Installed `plymouth`, `plymouth-dracut`,
`plymouth-theme-spinner`, `dracut` and `kernel-default-base` 7.3.8, all at
22.02.122+94.4bd41a3-21.1 for Plymouth. Read the Plymouth source from the source RPM. Started
`plymouthd --debug` with each test command line through `--kernel-command-line=`. There is no
DRM device in a container, so this shows plymouthd's decision only, not a drawn splash (that is
task 1.3, in a VM).

### Does `splash=silent` turn the splash on?

| Command line | plymouthd's debug line |
|---|---|
| `quiet` | no default splash because kernel command line lacks "splash" or "rhgb" |
| `quiet splash` | using default splash because kernel command line has option "splash" |
| `splash=silent quiet` | using default splash because kernel command line has option "splash=silent" |
| `splash=verbose quiet` | no default splash because kernel command line has option "splash=verbose" |
| `rhgb quiet` | using default splash because kernel command line has option "rhgb" |

- Yes. Plymouth's generic match (`ply_kernel_command_line_has_argument`) needs a space or the
  end of the line after the word, so `splash=silent` doesn't count as `splash`. `src/main.c`
  checks `splash=silent` by name instead. That check is in the upstream tarball, not one of the
  openSUSE patches.
- The command line Tumbleweed already installs (`splash=silent ... quiet`) needs no change.

### Do the `grub2-branding-*` packages conflict?

| Package | Provides | Conflicts |
|---|---|---|
| `grub2-branding-openSUSE` 84.87.20240405-5.8 | `grub2-branding`, itself | `grub2-branding` |
| `grub2-branding-upstream` 2.16-7.1 | itself only | none |
| `plymouth-branding-openSUSE` 84.87.20240405-5.8 | `plymouth-branding`, itself | `plymouth-branding` |
| `plymouth-branding-upstream` 22.02.122+94.4bd41a3-21.1 | `plymouth-branding`, itself | `plymouth-branding` |

- The openSUSE packages provide a capability and conflict with it. A package's conflict with its
  own provide is ignored, so only one provider can be installed at a time. That is the pattern
  to copy, not `otherproviders()`.
- `grub2-branding-upstream` isn't part of this scheme. With `grub2-branding-openSUSE`
  installed, zypper added `-upstream` alongside it and removed nothing. `/etc/default/grub` kept
  `GRUB_THEME=/boot/grub2/themes/openSUSE/theme.txt`, so `-upstream` doesn't set the theme.
- `grub2-branding-openSUSE` Supplements `((grub2 or grub2-common) and branding-openSUSE)` and
  `plymouth-branding-openSUSE` Supplements `(plymouth and branding-openSUSE)`. The solver uses
  Supplements only when weak dependencies are on, which they aren't on Varanus
  (`solver.onlyRequires`). Inferred from the zypp docs, not tested here.

### What does plymouth-dracut put in the initrd?

`plymouth-set-default-theme spinner`, then `dracut -f` with and without `--omit plymouth`.

| Initrd | Size |
|---|---|
| without Plymouth | 20,858,707 B |
| with Plymouth and the spinner theme | 22,144,432 B (about 1.2 MiB more, 152 more files) |

The Plymouth files in it:
- `plymouthd`, `plymouth`, `plymouthd-fd-escrow`, `/etc/plymouth/plymouthd.conf`,
  `/usr/share/plymouth/plymouthd.defaults`;
- plugins `two-step.so`, `label-freetype.so`, `details.so`, `text.so`, and both renderers
  (`drm.so`, `frame-buffer.so`);
- the whole theme folder (`spinner.plymouth`, 36 animation and 30 throbber frames, the prompt
  images `bullet`, `capslock`, `entry`, `keyboard`, `keymap-render`, `lock`), plus the `details`
  and `text` themes;
- the systemd units: `plymouth-start`, `-quit`, `-quit-wait`, `-switch-root`, `-halt`,
  `-kexec`, `-poweroff`, `-reboot`, and `systemd-ask-password-plymouth.{path,service}`;
- one font: `/usr/share/fonts/truetype/Cantarell-VF.otf`, from the theme's `Font=Cantarell 12`.

Which font is copied:

| Theme `Font=` | Font file in the initrd |
|---|---|
| `Cantarell 12` (spinner) | `Cantarell-VF.otf` |
| `Cantarell 12`, with `noto-sans-fonts` installed (`fc-match sans-serif` = Noto Sans) | `Cantarell-VF.otf` |
| `Noto Sans 12`, `TitleFont=Noto Sans Light 30` (a copy of spinner) | `NotoSans-Regular.ttf` only |

- plymouth-dracut copies the font file the theme's `Font=` names, not the system's default
  sans-serif font. `TitleFont=Noto Sans Light` added no second file (`noto-sans-fonts` has no
  Light face, so it likely matched Regular too; not checked).
- A `varanus` theme with `Font=Noto Sans 12` needs `noto-sans-fonts` (installed by
  `varanus-base`) and not Cantarell. `cantarell-fonts` is Required only by
  `plymouth-theme-spinner`.

Sources: the run above; Plymouth `src/main.c` and `src/libply/ply-utils.c` in
`plymouth-22.02.122+94.4bd41a3.tar.xz` (Tumbleweed source RPM, 2026-12-18).

## Plymouth in a VM: both kernels, boot time, Esc (task 1.3, 2026-12-18)

Run it yourself (look VM on a fresh overlay, booted with `. build-out/vm/look/env.sh && up &&
wait_ssh`): `tests/branding/vm-plymouth.sh`. `PART=esc` runs only the Esc check.

Setup: the look VM (`build-out/vm/look/`, the 2026-12-15 `SECUREBOOT=0` install, `-vga std`,
1280×800), overlay reset first. Each kernel is picked with `grub2-reboot` from the Advanced
submenu. Then `zypper in plymouth plymouth-dracut plymouth-theme-spinner`,
`plymouth-set-default-theme -R spinner` and `dracut -f --regenerate-all`. Two boots per kernel and
state. Screenshots are taken about once a second from the firmware start
(`build-out/vm/look/shots/plymouth/`).

What the install pulled in (Requires only): `plymouth`, `plymouth-dracut`, `plymouth-scripts`,
`plymouth-plugin-two-step`, `plymouth-plugin-label`, `plymouth-plugin-label-ft`,
`plymouth-theme-spinner`, and also `plymouth-branding-openSUSE` and `plymouth-theme-bgrt`. The
solver picked openSUSE's provider of `plymouth-branding` (`Theme=bgrt`). zypper exited 106 (a
repository skipped on refresh); the packages installed.

| Kernel | Initrd without | Initrd with spinner | `systemd-analyze` without | with spinner |
|---|---|---|---|---|
| 7.3.8-1-default | 44,287,491 B | 44,644,168 B | 4.215 s, 4.234 s | 4.431 s, 4.456 s |
| 7.3.8-1-cachyos | 40,963,211 B | 42,213,089 B | 4.579 s, 4.613 s | 4.621 s, 4.704 s |

- The splash shows on both kernels: the spinner, centered on black, for about 3 frames
  (2 to 3 s) between the GRUB screen and the login screen. Without Plymouth the same frames are
  black with a text cursor.
- Boot is 0.07 to 0.22 s slower, all in userspace (Plymouth's units). The kernel and initrd
  stages didn't change (initrd 1.32 to 1.38 s in every run).
- The initrd grows by 1.2 MB on cachyos and 0.36 MB on default. Why default grows less
  wasn't looked into. Both "without" initrds date from the install (2026-12-15), the "with"
  ones from this run.
- Esc works during a real boot. A test unit (`sleep 20` ordered before the display manager and
  `plymouth-quit`) held the splash. The first Esc showed the boot messages
  (`shots/plymouth/esc-1.png`, ending with "A start job is running for zz-hold-splash.service").
  The second Esc brought the spinner back (`esc-2.png`).
- Esc on a splash started by hand (`plymouthd; plymouth show-splash` with the display manager
  stopped) showed only a blank details screen, because there were no boot messages. Use a held
  boot for this check, not a hand-started splash.

## Watermark scaling in two-step (task 1.4, 2026-12-18)

Run it yourself (look VM with Plymouth from task 1.3, powered off):
`tests/branding/vm-plymouth-scale.sh`. Screenshots: `build-out/vm/look/shots/scale/`.

Setup: a copy of the spinner theme (`vtest`) with a 480×240 test watermark (1 px lines every
8 px, a circle, text), centered (`WatermarkVerticalAlignment=.5`). QEMU `-device
VGA,edid=on,xres=,yres=` sets the preferred mode. Its EDID reports about 100 DPI at every size.
`plymouth.debug` was on, and a test unit held the splash for 20 s.

| Screen | Physical size in EDID | Device scale | Watermark drawn |
|---|---|---|---|
| 1920×1080 | 480×270 mm (101.6 DPI) | 1 | 480×240 device px at 720,420 |
| 2560×1440 | 650×360 mm (100 DPI) | 1 | 480×240 at 1040,600 |
| 3840×2160 | 970×540 mm (100 DPI) | 1 | 480×240 at 1680,960 (12.5% of the width) |
| 3840×2160, `DeviceScale=2` in `plymouthd.conf` | same | 2 (forced) | 960×480 device px (logical 1920×1080 screen) |

- two-step draws the watermark and spinner at their own pixel size times the device scale. It
  never scales them to the screen's resolution. At scale 1 a 4K screen shows them at half the
  relative size of a 1080p screen.
- At scale 2 they are upscaled by interpolation (`ply_pixels_interpolate`). The 1 px lines
  become soft 2 px lines: the same detail as on 1080p, a little blurred. There are no `@2x`
  images.
- When scale 2 happens: Tumbleweed patches Plymouth
  (`plymouth-screen-twice-scale-on-160DPI-higher.patch`) to use scale 2 when the screen is at
  least 1200 px tall and both DPI values are above 160 (upstream: 192). A 27" 4K monitor
  (163 DPI) or a HiDPI laptop gets scale 2. A 32" 4K monitor (137 DPI), a 4K TV or a 1440p
  monitor stays at scale 1. Read in the source, not tested on hardware. Override:
  `DeviceScale=` in `plymouthd.conf` or `plymouth.force-scale=` on the kernel command line.
- The Plymouth log is written when plymouthd quits, after the held splash. Read it after
  `systemctl is-system-running --wait`, or you get the previous boot's log.
- Source check: Tumbleweed's `plymouth-populate-initrd-theme-font.patch` copies the font that
  `fc-match` gives for the theme's `Font=` (without the size), which explains task 1.2's result.

### Choice (user, 2026-12-18)

two-step stays (design.md D3), with the watermark sized for a 1920×1080 screen; its exact size
is set in task 2.4. Both side effects are accepted: a 4K screen at scale 1 (32" 4K, TVs) shows
the logo sharp at half the relative size, and one at scale 2 (27" 4K, HiDPI laptops) shows it
at the 1080p size, a little soft. The `script` fallback was not taken: its own password prompt,
message and update screens would all need writing and testing, and it would still be soft at
scale 2 unless `DeviceScale=1` is forced.

## Art tools (task 2.1, 2026-12-18)

Run it yourself: `branding/art/get-tools` (fetches what is missing, checks sha256, prints
versions). Nothing goes on the host system: downloads land in `build-out/art-tools/`
(gitignored), and Inkscape runs in a Tumbleweed image through `branding/art/inkscape`. None of
these is needed to build the package (design.md D2).

| Tool | Version | Source | License |
|---|---|---|---|
| Real-ESRGAN ncnn-vulkan | v0.2.5.0 (build 20220424), model `realesrgan-x4plus` | GitHub release `realesrgan-ncnn-vulkan-20220424-ubuntu.zip`, sha256 `e5aa6eb1…a40c96` | binary MIT (xinntao/Real-ESRGAN-ncnn-vulkan), models BSD-3-Clause (xinntao/Real-ESRGAN) |
| Inkscape | 1.4.4 | Tumbleweed `inkscape` in the `varanus-art` image (`--no-recommends`) | GPL-2.0-or-later |
| Exo 2 (tagline, first choice) | variable `wght` | google/fonts `ofl/exo2` at `f8656d98` | OFL-1.1 |
| Saira (tagline, alternative) | variable `wdth`, `wght` | google/fonts `ofl/saira` at `f8656d98` | OFL-1.1 |

- Real-ESRGAN runs on the host's Vulkan GPU (RX 9070 XT, RADV); a 220 px test image came out
  at 880 px with `-n realesrgan-x4plus`. The release has no license file; the licenses are the
  two repositories'. Neither restricts the output images.
- Inkscape in the container sees both fonts from the mount (`fc-list`), and
  `--export-text-to-path --export-plain-svg` turned the tagline into one path with no `<text>`
  left. GTK "Failed to wrap object" warnings on stderr are harmless.
- Font pick: rendered against the reference tagline (`splash-2026-12.webp`, wide letter
  spacing, light-to-regular weight, rounded-square O, C and G). Exo 2 is the closest; Saira is
  close and its width axis can widen it. Rajdhani, Oxanium, Chakra Petch and Michroma were
  further off. The final font and weight come from the overlay render in task 2.3. The OFL
  allows artwork made from the font's outlines; the font itself is not shipped.

## Raster layers `head.png` and `swoosh.png` (task 2.2, 2026-12-18)

Run it yourself: `branding/art/get-tools`, then `branding/art/cut-layers` (about 20 s;
`--masks` writes only `build-out/art-work/masks-over-splash.png`, the masks in red over the
reference). Host tools: ImageMagick 7.1.2-38, Python 3.14.10 with numpy 2.5.5 and Pillow 13.0.0
(CachyOS packages), Real-ESRGAN from task 2.1. Work files go to `build-out/art-work/`. Every
coordinate in the script is a pixel of the 1672×941 reference `splash-2026-12.webp`.

| File | Size | sha256 (committed file) |
|---|---|---|
| `branding/art/head.png` | 1600×737, RGBA | `da24882b…e7bc9b57` |
| `branding/art/swoosh.png` | 3840×2160, RGB | `130e6c5a…68cabb51` |

How each is made:
- Head: the crop around the head with 16 px of margin, upscaled 4× (`realesrgan-x4plus`),
  cut out by a silhouette (brighter than 12 % gray, then a flood fill from the border, so dark
  areas the head encloses stay opaque and its open gaps stay transparent), trimmed, and scaled
  to 1600 px wide. Two swoosh tips that reach into the crop are excluded by a box.
- Swoosh: the hexagon lines are wiped first: a grayscale opening (`-morphology Open Disk:3`)
  where the opened image is darker than 25 %, plus a 12 px blur inside the hexagon field, so
  the bright swooshes keep their streaks. Then the logo (the head's silhouette with its gaps
  closed, and a box per text element, all grown by 12 px and feathered) is filled from its
  edges by `branding/art/fill-holes.py`, a harmonic fill (every filled pixel is the mean of its
  neighbors, solved coarse to fine). Then 4× Real-ESRGAN, scaled to 3840 px wide and cropped to
  2160 px high.

Why these methods (tried 2026-12-18):
- A push-pull fill (block averages, coarse to fine) left box-shaped tone steps where a box lies
  near a bright swoosh. The harmonic fill meets the edge exactly.
- With the logo mask grown only 4 px, the fill took in the dark shadow the reference draws
  around the letters and left a darker ghost of the logo; 12 px clears it.
- Filling the hexagon field (it touches the image edge and the bright swoosh) spread teal over
  the top right, so the field is cleaned by the opening instead of being filled.
- A neck scale near reference (684-756, 340-392) is darker than the 12 % threshold. It has its
  own box in the swoosh mask and is left out of `head.png` (too dim to matter).
- ImageMagick 7's three-image `-composite` (source, overlay, mask) ignored the mask here and
  copied the overlay everywhere; the script uses an explicit `copy-opacity` composite.

Checked by eye 2026-12-18: `head.png` scaled to 1200 px wide (its largest planned use) over
`swoosh.png` at 3840×2160, viewed at 100 %: a clean alpha edge, the amber eye, no fragments of
the logo in the swoosh. Left, visible only with the levels raised about 4×: soft lighter
patches where the rule and dot boxes touch a swoosh, and Real-ESRGAN tile seams (under one
8-bit level, measured). A larger tile (`-t 1024`) is not an option on this GPU: it lost its
Vulkan context ("guilty of a hard recovery") and wrote a black image. The head's gaps are
transparent (open strokes), so a full-color icon on a light background needs a navy plate
(tasks 2.4, 3.4).

## Wordmark, tagline and hexagons (task 2.3, 2026-12-18)

Measured on `build-out/art-work/splash-src.png` (the 1672×941 reference): edges where the
brightest channel crosses 50 %, interpolated to a tenth of a pixel; straight edges fitted by
least squares (residuals under 0.5 px). Checked by rendering each layer into the reference's
frame with `rsvg-convert` and comparing masks (reference only, ours only, both).

| Layer | Made by | Result against the reference |
|---|---|---|
| `branding/art/wordmark.svg` | written by hand | edges within 1-2 px, except the deliberate changes below |
| `branding/art/tagline.svg` | `branding/art/make-tagline` from `tagline-src.svg` | ink x 451-1223 (reference 452-1224), y 677-698 (same); ink 3343 px (reference 3288) |
| `branding/art/hexagons.svg` | `branding/art/make-hexagons.py` | same lattice; line brightness per 45×52 cell within a few levels, a little brighter at the far right edge |

Wordmark (units: VARANUS cap height 100 = 100.8 px; x = 0 the axis at reference x 836.5):
- VARANUS top y 469.3, baseline 570.1. Stems 28, bars 22.3 (U and S bottom 24 and 23.7),
  V and A diagonals slope 0.79 and 37 wide across, N diagonal slope 1.25, R leg slope 1.04.
  Corner radii: R bowl 32 (counter 10), U 40 (inner 15), S 28 upper and 31.5 lower (inner 6).
- The R's counter is open to the left: the top bar is a separate stroke and the stem starts at
  the lower bar (seen at 4× zoom; no ink at x 645 between y 492 and 515).
- OS: cap height 70.2 (585.1-655.9), O 99.4 wide (sides 23, top and bottom 18.2, radius
  23.8), S 88.2 wide (stems 22, bars 16.2), its ends turn down/up about 4.6 and 5.4.
- Rules: wedges 12.5 high at the inner end (x ±158.5) to a point at ±538, centered on the axis
  at OS height; the outer 18 % fades out. Colors sampled: steel gradient `#c2d3df` to
  `#9eb7c7` (darker below 56 %), OS teal `#00bedb` to `#00acd0`, rules `#00c4e2`.
- Deliberate changes from the reference: one A glyph for both (the reference's are 186.7 and
  169 px wide, slopes 0.84 and 0.76: AI drift), 176 units wide; equal 13 px gaps for A-R-A-N
  (N, U, S move about 5 px right); VARANUS centered on the axis (the reference sits 6 px left
  of the axis the rules and OS share).

Tagline: Saira, width 125, weight 400, size 30.77 units (cap height 690/1000), letter spacing
7, word spacing 4. Exo 2 (the first choice in task 2.1) was too narrow per letter: fitted to
the same width it needs wide gaps (row 2 of the comparison); Saira at width 125 matches letter
for letter. Weight 450 gave 4004 ink px against 3288.

Hexagons: flat-topped, side 30 (autocorrelation peaks at (45, ±26) and (0, 52)), a center
at (1473.5, 108), lines about 2.5 px, teal `#00c4e2`. The brightness peaks near
(1525, 190) at about 69 % and halves about 125 px out; a radial mask (1.1× taller than wide)
fades it to nothing at 480 px. The reference's lines are embossed; ours are plain.

Mark (`branding/art/mark.svg`, drawn by hand 2026-12-18 and 2026-12-19): the gray one-color
head on `docs/branding/concept-2026-12.png` (sheet pixels, about x 634-834, y 266-378), redrawn
as four solid pieces with gaps of 6 to 9 px: head, neck (the light stripe behind it merged in),
upper fin, and lower fin running into the strip under the neck. The brow corner, straight
snout slope and slanted eye follow `branding/art/head.png`. The mouth is part of the head's
outline and opens at the snout.
- First try (2026-12-18): one head-and-neck blob with thin inner cuts (eye dot, mouth, a cut
  behind the jaw). The user found it blurry and low quality: soft and round at large sizes, and
  the inner cuts fall between pixels at small sizes. A mouth cut drawn past the outline with
  `fill-rule="evenodd"` also left a sliver at the snout (outside plus inside the cut = filled).
- Cutting the head from the neck all the way through, so every piece ends in sharp points like
  the fins, is what made it read as the reference's carved style.
- The reference head itself, scaled down, is mush below 48 px (too many inner lines).
- The mark is wide (200 × 112): in a square icon it fills 56 % of the height.
- Checked by eye at 16, 24, 32 and 48 px, at 1x and 2x, on dark `#161921` (fill `#c2d3df`) and
  light `#eff0f1` (fill `#2a3a48`); accepted by the user 2026-12-19. At 16 px at 1x it is a
  small head shape; the eye and gaps show from 24 px.

## All layers together and the render choices (task 2.4, 2026-12-19)

Layer placement in the 1672×941 reference frame, checked by composing all layers with
`rsvg-convert` (`build-out/art-cmp/all.svg`) and taking the difference with
`build-out/art-work/splash-src.png`. Only thin edges differ, plus the deliberate changes (no
progress bar or dots, plain hexagons, the respaced A-R-A-N):
- `swoosh.png`: x 0, y 0.25, 1672 × 940.5 (3840×2160 is the reference scaled by 2.2967 and
  cropped in height).
- `hexagons.svg`: the frame itself (0, 0, 1672 × 941).
- `head.png`: x 410, y 97.5, 786.25 × 362. `cut-layers` crops (410, 85, 800×380) at 4× and
  trims it; the trim box from `build-out/art-work/head-alpha-x4.png` is (0, 50, 3145 × 1448)
  at 4×, and 1448 × 1600 / 3145 = 736.7 matches the stored 737 px height.
- `wordmark.svg`: x 275.85, y 465.268, 1120.896 × 194.544 (its view box times 1.008 from
  axis 836.5, top 469.3). `tagline.svg`: x 433.3, y 670.9, 806.4 × 34.272.
- The full logo (head, wordmark, tagline) spans x 275.85-1396.75, y 97.5-705.2.
- `rsvg-convert` 2.63.4 draws an SVG embedded with `<image>` as vectors: sharp at 2×.

Choices (user, 2026-12-19):
- Plymouth watermark: the full logo 800 px wide (about 434 px tall) for a 1920×1080 screen.
- Wallpapers at 16:10, 21:9 and 4:3: the background covers the screen and is cropped
  (`preserveAspectRatio="xMidYMid slice"`); the logo keeps its place in the 16:9 frame,
  contained (`meet`), so it is never cut or stretched.
- Logo icons: `distributor-logo-varanus` is the full-color head on a navy rounded plate at
  64-512 px and the mark in teal at 16-48 px (and scalable); `varanus-logo` is the mark alone
  at every size. Open for 3.4 (inferred, check in 5.1): a scalable mark in
  `distributor-logo-varanus` may be picked over the head at sizes between the fixed ones.

Tumbleweed's `plymouth-theme-spinner` (22.02.122+94, read 2026-12-19 with `tools/tw-pkg
files`) ships `throbber-0001..0030.png`, `animation-0001..0036.png`, `bullet.png`,
`capslock.png`, `entry.png`, `keyboard.png`, `keymap-render.png`, `lock.png` and
`spinner.plymouth`.

### Render (task 2.4, 2026-12-19)

Run it yourself: `tools/tw bash -c 'branding/art/render /work/build-out/art-render'` (about
10 s, 123 files), and `branding/art/render --compare build-out/art-cmp2` on the host after
`branding/art/cut-layers` (needs `build-out/art-work/splash-src.png`). Checked in the tools
container (`rsvg-convert` 2.63.4, GNU Awk 5.4.2, both added to `tools/container/Containerfile`)
from a copy of the tree with no `build-out/`.

| Output (under the render folder) | Size | Made from |
|---|---|---|
| `wallpapers/Varanus/contents/images/WxH.png` | the nine D5 sizes | `background.svg` (slice) + `logo.svg` (meet) |
| `backgrounds/background-3840x2160.png` | 3840×2160 | `background.svg` |
| `logo/logo-1600.png` | 1600×867 | `logo.svg` cut to its box (for D7's Plasma splash) |
| `plymouth/varanus/watermark.png` | 800×434 | the same |
| `plymouth/varanus/throbber-0001..0030.png`, `animation-0001..0036.png` | 32×32 | an awk-drawn arc, 12° a frame; the animation fades out |
| `plymouth/varanus/{bullet,capslock,entry,keyboard,lock}.png` | as Tumbleweed's spinner | `plymouth/*.svg` |
| `grub2/varanus/background.png` | 1920×1080 | `background.svg` |
| `grub2/varanus/wordmark.png` | 560×97 | `wordmark.svg` |
| `grub2/varanus/menu_*.png` (9), `select_{w,c,e}.png`, `scrollbar_{frame,thumb}_{n,c,s}.png` | 12, 8 and 1 px slices | `grub/*.svg` cut by view boxes |
| `icons/hicolor/NxN/apps/{distributor-logo-varanus,varanus-logo}.png` | 16-512 | teal `mark.svg` (16-48), `icon.svg` (64-512) |
| `icons/hicolor/scalable/apps/*.svg` | | teal `mark.svg` |

Findings:
- With `preserveAspectRatio="xMidYMid slice"` alone, the last row of a 1920×1080 or
  2560×1440 render was partly transparent (alpha 216 and 237). The background is now drawn
  1 px larger on each side over navy: every screen is opaque.
- `rsvg-convert` writes 8-bit RGB when an image is fully opaque and RGBA otherwise; never a
  palette or grayscale PNG, which GRUB skips (task 1.5).
- A GRUB mock put together from the slices, stretched as GRUB stretches them, joins without
  seams. GRUB itself is checked in task 5.1.
- `--compare`'s `diff.png` shows the same edges as the 2026-12-19 check above (layers unmoved).
  `marks-1x.png` and `marks-2x.png` show the teal and neutral mark and the plate icon on dark and
  light, checked by eye.

Not made by the render (for task 3.2 and 4.2):
- `keymap-render.png`: in Tumbleweed's spinner it is an 8495×50 sheet of keyboard layout names
  drawn from a font, not geometry. Read 2026-12-19 in Plymouth 4bd41a3 (Tumbleweed's build),
  `src/libply-splash-graphics/ply-keymap-icon.c`, not tested: Plymouth's binary holds each
  layout name's offset in that sheet, so it can't be redrawn. Without it the keyboard icon and
  layout name aren't drawn; the caps lock icon still shows. The package copies it from
  `plymouth-theme-spinner` at build time (user, 2026-12-19; GPL-2.0-or-later).
- A `Screenshot=` preview for the SDDM theme (design.md D6), and which package ships
  `logo-1600.png` for the Plasma splash: tasks 3.4 and 4.2. Done 2026-12-19: the logo is
  `varanus-logos`' `/usr/share/varanus/logos/varanus-logo-full.png`; the preview is rendered
  after all (user): `sddm-preview.svg` (the greeter's parts as shapes, no text, as the build
  root has no fonts) over the plain background, 960×540, in `varanus-wallpapers` as
  `/usr/share/varanus/sddm/preview.png`.

## GRUB theme fonts and Secure Boot (task 1.5, 2026-12-18)

Run it yourself (look VM running on a reset overlay): `tests/branding/vm-grub-theme.sh`.
Screenshots: `build-out/vm/look/shots/grub/`. A test theme in `/boot/grub2/themes/vtest/` with
Noto Sans `.pf2` at 16, 20 and 24 px (`grub2-mkfont` from `NotoSans-Regular.ttf`; all three
shown as labels, the menu in 20), a 1920×1080 PNG background (`crop`) and a PNG highlight.
`grub2-mkconfig` adds a `loadfont` line for each `.pf2` in the theme folder. QEMU `-device
VGA,edid=on,xres=,yres=`; Secure Boot on is OVMF with Microsoft keys (`ms-4m`), checked after
boot with `mokutil --sb-state`.

| Run | Screen GRUB used | Fonts (`lsfonts`) | Background, highlight |
|---|---|---|---|
| 1920×1080, SB off | 1920×1080 | Noto Sans 16, 20, 24 and Unifont | drawn |
| 3840×2160, SB off | 1280×800 | Noto Sans 16, 20, 24 and Unifont | drawn (cropped) |
| 1920×1080, SB on | 1920×1080 | `Gnu Unifont Mono Regular 16` only | drawn |
| 3840×2160, SB on | 1280×800 | `Gnu Unifont Mono Regular 16` only | drawn (cropped) |

- With Secure Boot on, `loadfont` fails with `kern/efi/sb.c:shim_lock_verifier_init:187:
  prohibited by secure boot policy`. Theme PNGs load. The only font is the one built into the
  signed `grub.efi`: every label and the menu fall back to Unifont Mono 16.
- Choice (user, 2026-12-18): the theme uses Unifont 16 with Secure Boot on and off, and ships
  no `.pf2`; `GRUB_GFXMODE` stays `auto` (design.md D4).
- GRUB skips palette and grayscale PNGs: an 8×8 one-color highlight saved by ImageMagick did not
  draw until written as `PNG32:`. `rsvg-convert` writes RGBA.
- No 4K in the VM: with a 3840×2160 EDID, GRUB's `auto` stays at 1280×800 (OVMF's QEMU VGA
  offers no 4K mode, inferred; the signed GRUB has no `videoinfo` to list them). 4K is checked
  on hardware (task 5.5).
- The first frame of the menu can show the built-in font before the theme's fonts are drawn;
  the test waits 10 s.
- The menu says "openSUSE Tumbleweed": the entry names come from os-release (`NAME`), outside
  this change (proposal.md "Not in scope").
- Packages: an installed system has `grub2-common` and `grub2-x86_64-efi`; nothing provides
  `grub2` (`rpm -q --whatprovides grub2`). Tumbleweed's `grub2` package Requires
  `grub2-i386-pc` (BIOS GRUB). So `varanus-base` uses `if grub2-common` (design.md D1).

## Wallpaper and lock screen defaults (task 1.6, 2026-12-18)

Run it yourself (look VM running on a reset overlay): `tests/branding/vm-wallpaper-defaults.sh`
(`CASE=lnf`) and `CASE=vendor tests/branding/vm-wallpaper-defaults.sh`. Screenshots:
`build-out/vm/look/shots/wallpaper/`. Plasma 6.8.4 (`plasma6-workspace` 6.8.4-1.1). A throwaway
KDE wallpaper package `/usr/share/wallpapers/VTest/` (`metadata.json`, magenta images at
1280×800 and 1920×1080) and a green lock image. Each case adds lines to the Varanus global
theme's `contents/defaults`, then logs in a new user and locks the session with `loginctl
lock-session`.

| Case | Desktop | Lock screen |
|---|---|---|
| `[Wallpaper] Image=VTest` in the theme's defaults | VTest (magenta) | VTest (magenta) |
| plus `[kscreenlockerrc][Greeter][Wallpaper][org.kde.image][General] Image=` in the theme's defaults | VTest | VTest: ignored |
| plus the same group in `/usr/etc/xdg/kscreenlockerrc` (no `kscreenlockerrc` prefix) | VTest | green image |

- `[Wallpaper] Image=` in the global theme's defaults works for a new user, as Breeze's own
  defaults do (`Image=Next`). Nothing is written to the user's
  `plasma-org.kde.plasma.desktop-appletsrc`: it is a default, read at each start. So a user who
  never picked a wallpaper follows a later change of it, and existing users who never picked
  one get it too (inferred from the same lookup; not tested with an older user).
- The lock screen with nothing set shows the same default wallpaper.
- `[kscreenlockerrc]` in a global theme's defaults does nothing. startplasma fills
  `~/.config/kdedefaults/` through `KLookAndFeelManager` (`libklookandfeel.so.6`, in
  `plasma6-workspace-libs`), which handles a fixed list: `kdeglobals`, `kwinrc`, `plasmarc`,
  `kcminputrc`, `ksplashrc` and `[Wallpaper]` (strings in the library; a flat
  `[kscreenlockerrc][Daemon]` group was not copied either). The new user's `kdedefaults/` had
  `kcminputrc kdeglobals ksplashrc kwinrc plasmarc` only.
- A vendor `/usr/etc/xdg/kscreenlockerrc` works: the lock screen reads it through
  `XDG_CONFIG_DIRS`, as Plasma reads our `/usr/etc/xdg/kdeglobals`. A user's own
  `~/.config/kscreenlockerrc` comes first in that lookup (KConfig order; not tested here). It
  stays when the user picks another global theme.
- Choice for design.md D5: the wallpaper default in the theme's `[Wallpaper]`, the lock screen
  in `/usr/etc/xdg/kscreenlockerrc`, both shipped by `varanus-desktop-kde`.

## SDDM theme with links to Breeze (task 1.7, 2026-12-18)

Run it yourself (look VM running): `tests/branding/vm-sddm-theme.sh` (4 pass, 0 fail).
Screenshots: `build-out/vm/look/shots/sddm/` (`greeter.png`, `kcm.png`). `sddm-qt6`
0.21.0+git57-2.2, Breeze's SDDM theme from `plasma6-desktop` 6.8.4-1.1, `sddm-kcm6` 6.8.4-1.1.
The test theme `/usr/share/sddm/themes/vtest/` has its own `metadata.desktop` (`Theme-Id=vtest`,
`MainScript=Main.qml`, `ConfigFile=theme.conf`, `QtVersion=6`) and `theme.conf` (Breeze's keys,
`background=` an orange image), and relative links `../breeze/` for `Main.qml`, `Login.qml`,
`Background.qml`, `KeyboardButton.qml`, `SessionButton.qml` and `faces`. These are every file
Breeze's QML loads by relative path. `Current=vtest` in
`/usr/lib/sddm/sddm.conf.d/50-varanus-theme.conf`.

- SDDM loads it: the greeter starts with `--theme /usr/share/sddm/themes/vtest` and loads
  `file:///usr/share/sddm/themes/vtest/Main.qml`. QML resolves the links' neighbors in `vtest/`,
  so the form, clock, user list and session buttons are Breeze's, on the orange background.
  Breeze dims the background behind the form to 75 % (`#FF8000` shows as `#BF5500`).
- `theme.conf` needs `logo=` even with `showlogo=hidden`. Without it, `Main.qml:406` logs
  "Unable to assign [undefined] to QUrl". The only other warning is Breeze's own
  (`Main.qml:241`, also under `breeze/`).
- System Settings > Login Screen (SDDM) lists "VTest" by its `metadata.desktop` and marks it
  current. Its tile has no preview: the theme needs its own `Screenshot=` image.
- Test gotcha: SDDM reads every file in `sddm.conf.d/`, whatever its extension, in name order.
  A backup `50-varanus-theme.conf.orig` there won over the real file.
- Choice for design.md D6: the links. `install-test.sh` checks that every link resolves.

## GRUB theme package (task 3.3, 2026-12-19)

Read 2026-12-19 (no test of the package yet; task 3.5 adds it):
- An installed Varanus system (look VM base, 2026-12-15 install) has no `GRUB_THEME` or
  `GRUB_BACKGROUND` line in `/etc/default/grub` and no `/boot/grub2/themes/`;
  `GRUB_TERMINAL="gfxterm"`, `GRUB_GFXMODE="auto"`, `LOADER_TYPE="grub2-efi"`,
  `update-bootloader` 1.28.
- `grub2-branding-openSUSE` 84.87.20240405-5.8 (`rpm -qp --scripts`): `%post` runs its Perl
  `activate-theme`, which deletes all of `/boot/grub2/themes`, copies its theme there and always
  rewrites `GRUB_THEME` and `GRUB_BACKGROUND`; then
  `%update_bootloader_check_type_refresh_post grub2 grub2-efi`. `%postun` removes its folder;
  `%posttrans` is `%update_bootloader_posttrans`. The macros are in
  `update-bootloader-rpm-macros` (`/usr/lib/rpm/macros.d/macros.update-bootloader`).
- GRUB 2.16 `grub-core/gfxmenu` (Tumbleweed's source RPM): missing box pixmaps are ignored and
  draw nothing; only `progress_bar` shows the countdown (`id = "__timeout__"`); labels translate
  `@KEYMAP_LONG@`, `@KEYMAP_MIDDLE@` and `@KEYMAP_SHORT@`.
- `%icon_theme_cache_post` expands to nothing; `gtk3-tools` 3.24.52 has a file trigger on
  `/usr/share/icons` that runs `gtk-update-icon-cache`.
- The `opensuse/tumbleweed` container image has no awk.

`activate-theme`'s `GRUB_THEME` cases, run by hand in a container 2026-12-19 (the script alone,
not the package): missing and commented become ours; ours stays; the admin's own and an empty
value stay; Tumbleweed's becomes ours; removal deletes only our line and folder.

## Package install test (task 3.5, 2026-12-19)

Run it yourself, after `tools/local-build branding`:
`docker run --rm -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/varanus-branding:/t:ro" opensuse/tumbleweed bash /t/install-test.sh`
(81 checks, all pass; about 3 minutes). No `--privileged`: dracut runs without it, and with no
`LOADER_TYPE` in `/etc/sysconfig/bootloader` the update-bootloader macros do nothing, so
`grub.cfg` isn't tested here (task 5.1, VM).

Found:
- `regenerate-initrd-posttrans` (suse-module-tools) takes a system without `/etc/fstab`, or with
  `/.buildenv`, for a build chroot and skips dracut. The container has no `/etc/fstab`; with an
  empty one, `%regenerate_initrd_posttrans` rebuilds the initrd as on an installed system.
- Provide and conflict alone (as Tumbleweed's branding packages do): installing ours on a system
  with `plymouth-branding-openSUSE` or `grub2-branding-openSUSE` gives a zypper problem
  ("conflicts with 'grub2-branding' ... Solution 1: deinstallation of ..."), and `zypper -n`
  cancels. With `Obsoletes:` of Tumbleweed's names added (user, 2026-12-19), `zypper -n in`
  replaces them with no problem. A plain `zypper -n dup` with our packages in a repo keeps
  Tumbleweed's branding: the Obsoletes act only when something asks for ours.
- Installing Tumbleweed's branding after ours still gives the problem (`--force-resolution`
  removes ours), as with Tumbleweed's own packages.
- `grub2-branding-openSUSE`'s `%postun` removes `/boot/grub2/themes/openSUSE` (on removal only).
  Its `GRUB_BACKGROUND=` line stays, empty, as its `activate-theme` wrote it.

| Case | Result |
|---|---|
| Replace Tumbleweed's branding | removed, `GRUB_THEME` ours, rest of `/etc/default/grub` unchanged, `grub2-branding-upstream` stays |
| `plymouth-set-default-theme` | `varanus`; the initrd was rebuilt by `%posttrans` |
| `lsinitrd` | the `varanus` theme folder, `NotoSans-Regular.ttf`, no other theme, `plymouthd.defaults` with `Theme=varanus` |
| `GRUB_THEME` missing, commented, ours, Tumbleweed's | ours, after install and after a reinstall (update scriptlets) |
| `GRUB_THEME` the admin's own | unchanged, after install and after a reinstall |
| Removal, `GRUB_THEME` ours | our folder and line gone, the admin's theme folder and the rest of the file stay |
| Removal, `GRUB_THEME` the admin's | the line stays, our folder gone |
| `plymouth-set-default-theme -R spinner`, then reinstall ours | still `spinner`, initrd rebuilt with the spinner theme and no `varanus` |
| Icons | `gtk3-tools`' file trigger updated the hicolor cache, which lists both icon names |
| `rpm -V` | clean for all four packages |

`varanus-base` 0.8.0 (task 4.1, 2026-12-19; `tests/varanus-base/install-test.sh`, with the
branding RPMs as a plaindir repo): `plymouth`, `plymouth-dracut` and `plymouth-branding-varanus`
come with it, `plymouth-branding-openSUSE` doesn't. `grub2-branding-varanus` stays out with
`grub2-x86_64-efi-bls` (which requires nothing, so no `grub2-common`) and comes in with
`grub2-x86_64-efi`, setting `GRUB_THEME`. Tumbleweed has one more GRUB provider,
`grub2-branding-kalpa` 1.0 (the same provide and conflict; no Plymouth one); not obsoleted, as a
Varanus system doesn't get it. The drift audit's one new item, `plymouth-lang`, provides
`locale(plymouth:...)` and goes in the baseline's translations.

`varanus-desktop-kde` 0.4.0 (tasks 4.2 and 4.3, 2026-12-19): built with
`tools/local-build desktop-kde -- --repository /work/build-out/branding` (rpmlint clean), tested
with the command in `tests/varanus-desktop-kde/install-test.sh`'s header (150 checks, all pass).
- Tumbleweed's `brp-25-symlink` fails `%install` when a link's target is in neither the build
  root nor the build system ("link target doesn't exist ... Add the package providing the target
  to BuildRequires"). The SDDM theme's links need `plasma6-desktop` and `varanus-wallpapers` as
  BuildRequires.
- rpm adds `qt6qmlimport()` Requires for `Splash.qml`: `QtQuick`, `QtQuick.Shapes` (from
  `qtdeclarative-imports-provides-qt6`) and `org.kde.kirigami` (`kf6-kirigami-imports`).
- Qt 6.12's `qml6` has no `--quit` (`--quit-after <n>` instead). The test loads `Splash.qml`
  through a small wrapper (`Loader`, then stage 5, then `Qt.exit`), offscreen with
  `QT_QUICK_BACKEND=software`: no warning, and a broken import exits 2 with "module ... is not
  installed". This shows the QML loads, not how it looks (task 5.1).
- The effective login theme is the last `Current=` of `/usr/lib/sddm/sddm.conf.d/*.conf` in name
  order: `varanus` with the look, `breeze` after `zypper rm beautyline-icon-theme` removes the
  look. `zypper rm varanus-wallpapers` would remove only it, the look and the meta-package.
- `kinfocenter6` (System Settings' About page) comes with the desktop.

## VM test dry run (task 4.4, 2026-12-19)

The new boot and look checks (`tests/installer/boot-check.sh`, `look_branding` in
`tests/installer/look-check.sh`, `desktop_check` in `agama-vm-test.sh`) run against the look VM
(`build-out/` RPMs: branding 0.1.0, `varanus-base` 0.8.0, `varanus-desktop-kde` 0.4.0) at
1920×1080 through the `SCREEN` device (`-vga none -device VGA,edid=on,xres=1920,yres=1080`). A
new user `wbrand`. The password path was a stand-in: a unit before the display manager ran
`systemd-ask-password` twice under the splash. The harness was a throwaway script, not kept.
Screenshots: `build-out/vm/look/boot-dry-boot1/`, `dry-boot1-*.png`.

| Check | Result |
|---|---|
| GRUB menu themed (colors in the screenshot) | pass, 31611 colors |
| Splash frames (navy `#060b12` ≥ 50 %) | pass; the SDDM greeter scores 0.00, so it isn't counted |
| Password field found (fill `#1a2836`, 9653 px), wrong one, then right one | pass: the answers were `wrongpassword`, then the password |
| Plymouth theme in the initrd, `GRUB_THEME` | pass |
| Login theme `varanus`, Plasma splash frames after the login | pass, 10 frames |
| Splash, lock screen and About settings, launcher icon and SVG | pass |
| Lock, screenshot, unlock by typing | pass |
| Splash at `systemctl reboot` | pass, 3 frames |
| About page logo | **fail by eye**: Ubuntu's logo |

- The About page drew BeautyLine's `distributor-logo.svg` (a link to
  `distributor-logo-ubuntu.svg`) for `LogoPath=distributor-logo-varanus`. KDE's icon loader
  tries the shorter name in the theme before it looks in hicolor (inferred from the result).
  Fix in `varanus-desktop-kde` 0.4.0: `LogoPath=` the 256 px image's path. Checked by hand in
  the VM: the SVG path shows the teal mark, the 256 px PNG the head on its navy plate (kept).
- After the wrong password the field never went away before the second question, so
  `boot_check` moves on after 10 s.
- GRUB's highlighted entry was the "Advanced options" submenu (saved entry): Enter would open
  the submenu. `boot_check` presses no key and lets the timeout boot.

## Look VM at four screen sizes (task 5.1, 2026-12-19)

Run it yourself (look VM powered off, with the `build-out/` RPMs of branding 0.1.0,
`varanus-base` 0.8.0 and `varanus-desktop-kde` 0.4.0, and a user that SDDM preselects):
`tests/branding/vm-look-sizes.sh` (`SIZES=`, `LOOK_USER=`; default user `wsize`; about 8 min a
size). It reuses `boot_check` and `reboot_installed` (`tests/installer/boot-check.sh`) and
`look_login` and `look_branding` (`tests/installer/look-check.sh`). Shots go to
`build-out/vm/look/sizes/<size>/`. Last run 2026-12-19: 72 pass, 0 fail, every shot checked by
eye.

| Size (GRUB's mode) | GRUB | Boot splash | Login | Plasma splash | Desktop, lock, About |
|---|---|---|---|---|---|
| 1024×768 (1024×768) | themed, 8 entries, scrollbar | logo and spinner, not cropped | Varanus theme | logo, spinner turns | wallpaper, lock background, About logo |
| 1920×1080 (1920×1080) | same | same | same | same | same |
| 2560×1080 (800×600) | same, all fits | same | same | same | same |
| 3840×2160 (1280×800) | same | logo 800 px wide (scale 1, task 1.4) | same, small | same | same, small |

- Boot: `systemd-analyze` 4.6 to 4.8 s at every size (about 0.68 kernel, 1.35 initrd, 2.7
  userspace); cachyos initrd 42,221,389 B (spinner theme in task 1.3: 42,213,089 B). The splash
  also shows at the reboot.
- The watermark is 800×434 px, so it fits on any screen 800 px wide or more. Plymouth positions
  kept: at 1024×768 the spinner is about 40 px under the tagline, at 1080 lines about 160 px;
  the Plasma splash puts its spinner at about the same height (middle of the space under the
  logo), so the two splashes line up.
- GRUB's mode is the firmware's: OVMF has no 2560×1080 or 4K mode, so GRUB got 800×600 and
  1280×800 (task 1.5). Real firmware can fall back the same way, so the theme must fit 800×600.
  With the first menu (840×380 px) the menu was wider than 800 px and its countdown overlapped
  the key hint. Now 760×332 px: GRUB shows `(height + item_spacing - 2 * item_padding - frame
  top - frame bottom) / (item_height + item_spacing)` entries (`gui_list.c`
  `get_num_shown_items`), the frame pads being the heights of `menu_n.png` and `menu_s.png`
  (12 px each): (332 + 4 - 24 - 24) / 36 = 8, with 24 px above the first entry and below the
  last. 380 px gave 9.33, so 9 entries and 26 px more space under the last one (the 1024×768
  shot before the change matched the formula).
- Logins and desktops at 3840×2160 are at scale 1 (small text): QEMU's EDID gives about 100 DPI,
  so that is the expected scale for that monitor. Real 4K is task 5.5.
- SDDM's `#` comments: the login screen shows the clock (`showClock=true`) and the background,
  and `metadata.desktop`'s `ConfigFile=` and `Name=` take effect (the theme loads its config
  and is listed in the KCM, task 1.7). A `#` line could at worst be a key named `#...`, which
  nothing reads.
- The About page and GRUB say "openSUSE Tumbleweed": that is os-release, out of this change's
  scope (proposal.md "Not in scope").
- The Plasma splash drew no spinner, at 1024×768 and in the task 4.4 dry run (all splash frames
  had the same pixels). `ksplashqml <theme> --test` in the session with three variants of
  `Splash.qml`: with `layer.enabled: true` and `layer.samples: 4` no spinner; without the
  layer, a jagged spinner; without the layer and with `preferredRendererType:
  Shape.CurveRenderer`, a smooth one (`build-out/vm/look/shots/spin/`). The journal shows that
  EGL failed for ksplashqml (`ZINK: failed to choose pdev`). Offscreen software rendering in a
  container drew all three, so the install test can't catch it. Fixed in
  `varanus-desktop-kde` 0.4.0 (CurveRenderer, no layer).
- The splash after a login can't show whether the spinner turns: with a user who logged in
  before, the spinner shows for under a second before stage 5 fades it, and frames come about
  1.3 s apart. In the first run it passed at 1024×768 only because one frame caught the fade and
  failed at the other three sizes. `look_spinner` (end of `look_branding`) runs
  `ksplashqml io.github.nwyfre.varanus.desktop --test` instead (a stage every 2 s) and takes four
  screenshots 0.3 s apart: they differ at every size.
- Found doing that: right after the login splash quits, something in the session calls
  `org.kde.KSplash`. D-Bus activation then runs `plasma_waitforname org.kde.KSplash`
  (`/usr/share/dbus-1/services/org.kde.KSplash.service`), which waits 60 s ("Service was not
  registered within timeout"). A ksplashqml started in that time gets the call, fades the
  spinner and quits early (seen once, 22 s after the login; later runs and runs after the 60 s
  passed fine). `look_spinner` waits for `plasma_waitforname` to end. The same may hit the
  Splash Screen page's preview in System Settings in the first minute after a login, with any
  theme (upstream, not tested with Breeze).
- At 3840×2160 the reboot splash once came out blue and magenta: the background was exactly
  `(11,6,255)`, which is navy `#060b12` as XRGB8888 bytes read as BGRX, with the padding byte
  as blue. The splash was drawn; QEMU's VGA showed it with the wrong byte order (the next run
  had the right colors). VM only, not a Varanus problem; `reboot_installed` then finds no navy
  frame.

## VM tests from the published repos (task 5.3, 2026-12-20)

ISO Build4.1 (`:Images` r3, the kiwi file with Factory r48's Agama 26 packages,
docs/research/installer.md "ISO rebuild fails while Factory's Agama is ahead of the snapshot";
varanus-installer 0.2.6-5.1, agama 26+0.27cf40837), downloaded to
`build-out/vm/varanus-iso/4.1/` (sha256 OK). Packages from the published `:Core` repos only,
through the mirror (refreshed 2026-12-19: `varanus-branding` 0.1.0, `varanus-base` 0.8.0,
`varanus-desktop-kde` 0.4.0-3.1); no `LOCAL_RPMS`.
`MIRROR=1 ISO=build-out/vm/varanus-iso/4.1/*.iso tests/installer/agama-vm-test.sh`, then with
`SECUREBOOT=0`, then with `ENCRYPT=1`. Logs `build-out/vm/varanus-iso/4.1/run*.log`, shots in
`build-out/vm/agama-run`, `-nosb` and `-enc`; every CHECK shot looked at.

| Run | Boots | Result |
|---|---|---|
| Secure Boot on | kernel-default, then kernel-cachyos after the MOK reboot | 178 pass, 0 fail |
| `SECUREBOOT=0` | kernel-cachyos, then a reboot to the login screen | 122 pass, 0 fail |
| `ENCRYPT=1` (LUKS2 on `/`, Secure Boot on) | kernel-default with a wrong password first, then kernel-cachyos | 187 pass, 0 fail |

- Every boot: the themed GRUB menu (8 entries), the Varanus splash with its spinner, the
  `varanus` SDDM theme, the Plasma splash, wallpaper, lock screen and About logo. GRUB's
  entries and the About page say "openSUSE Tumbleweed" (os-release, out of scope).
- Encrypted root, as Agama lays it out (`/boot` inside the encrypted btrfs root): GRUB asks
  for the passphrase (`Enter passphrase for hd0,gpt2 (<uuid>):`) as plain text over the
  firmware logo, before it can read its theme. A wrong one gives `Invalid passphrase.` and the
  prompt again. After it the menu and splash are themed, and the splash never shows a password
  field (prompt pixels 0 on every frame). systemd-cryptsetup then unlocks root with no prompt
  (`Set cipher aes, mode xts-plain64, key size 512 bits`, `Finished Cryptography Setup for
  root`). `/etc/crypttab`: `root UUID=<uuid> none x-initrd.attach`, so no key file. How the
  initrd gets the key is not established (nothing in the serial log or the unit's journal).
- The first `ENCRYPT=1` run followed the old spec (the splash asks): it waited for a field that
  never came, and the passwords it typed at the end went to SDDM and logged the user in, so
  the greeter checks failed too (7 fails, `run3-enc-splash-expected.log`). The user chose to
  keep Agama's layout, with GRUB asking (2026-12-20); the spec is now "Disk password at boot"
  and `boot_check` types the password at GRUB. A second run also checked for a key file in
  crypttab and the initrd (2 fails, `run3-enc-keyfile-check.log`); that check now only logs
  crypttab. Roadmap follow-up: "Encrypted boot look".
- `ENCRYPT=1` NOTE on both boots: one `xdg-desktop-portal-kde` core dump with no display after
  a logout, the known case (docs/research/brave.md "Dock, links and logout").

## Admin's and user's choices across an update (task 5.4, 2026-12-20)

By hand in the look VM (`build-out/vm/look/`, 1280×800, `SB=0`; the 5.1 overlay with
`varanus-branding` 0.1.0-0, `varanus-desktop-kde` 0.4.0-0, `varanus-base` 0.8.0-0). Helpers:
`env.sh`, `login.sh`, and `ownboot.sh` there (`ownboot NAME`: reboot with shots of GRUB, the
boot and the login screen; `loginshots NAME USER`: an SDDM login with a shot every 0.4 s).
Shots in `build-out/vm/look/own/` (`*-sheet.png` are contact sheets); every sheet looked at.

The update: both packages rebuilt at release 5 with obs-build's `--release`
(`tools/local-build branding -- --release 5`, then `tools/local-build desktop-kde -- --release 5
--repository /work/build-out/branding`; RPMs in `build-out/rel5/`, the `-0` builds kept in
`build-out/rel0/` and copied back to `build-out/branding/` and `build-out/desktop-kde/`). Served
as a repo (`createrepo_c`, `python3 -m http.server` on port 8089, the VM's `varanus-local`), then
`zypper -n --no-gpg-checks dup --from varanus-local`: 7 packages from `-0` to `-5`, rc 0,
`rpm -V` clean. The same files as before (only the release changed), so this tests that an
update doesn't reset a choice, not a changed Varanus wallpaper.

Choices made before the update:

| Who | Choice | How |
|---|---|---|
| admin | GRUB theme | `zypper in grub2-theme-breeze`; `GRUB_THEME="/boot/grub2/themes/breeze/breeze/theme.txt"` in `/etc/default/grub` (the package nests its theme one folder down); `grub2-mkconfig -o /boot/grub2/grub.cfg` |
| admin | splash theme | `zypper in plymouth-theme-spinner`; `plymouth-set-default-theme -R spinner` |
| admin | login theme | `/etc/sddm.conf.d/kde_settings.conf` with `[Theme] Current=breeze`, written by hand: the file the Login Screen page's helper writes (`kcmsddm_authhelper` names only `/etc/sddm.conf.d/` and `kde_settings.conf`); the page then shows Breeze as current (`shots/kcm-sddm-after.png`) |
| user `wown1` | wallpaper | `plasma-apply-wallpaperimage /usr/share/wallpapers/Next` (Plasma's "Hanabi"), and the lock screen's `Image=` in `~/.config/kscreenlockerrc` |
| user `wown1` | splash Breeze | Splash Screen page (`kcmshell6 kcm_splashscreen`), Breeze, OK: writes `[KSplash] Theme=org.kde.breeze.desktop` |
| user `wown2` | splash None | same page, None, OK: writes `Engine=none`, `Theme=None` |

| Check | Before the update | After the update and a reboot |
|---|---|---|
| `GRUB_THEME`, grub.cfg | Breeze, grub.cfg loads it | same; no `themes/varanus` in grub.cfg |
| GRUB menu | Breeze theme (`admin1/grub.png`) | Breeze theme (`admin2/grub.png`) |
| Plymouth | `spinner`; the spinner at boot | `spinner`; the spinner at boot |
| initrds | cachyos: spinner; kernel-default: still varanus | both spinner (rebuilt 2026-12-20 16:58 by the update's `regenerate-initrd-posttrans`) |
| SDDM | greeter runs `--theme /usr/share/sddm/themes/breeze` | same |
| `wown1` login | Breeze splash, then Hanabi | same (`wown1-after-sheet.png`) |
| `wown2` login | no splash, black then the desktop | same (`wown2-after-sheet.png`) |

- `plymouth-set-default-theme -R` rebuilds only the running kernel's initrd, so kernel-default
  kept the Varanus splash until the next initrd rebuild (stock Tumbleweed behavior, not ours).
  Our update's posttrans rebuilds all initrds, which then follow the admin's
  `/etc/plymouth/plymouthd.conf` over our `/usr/share/plymouth/plymouthd.defaults`.
- The splash id is the look-and-feel package id (`org.kde.breeze.desktop`, the kcfg's default in
  `/usr/share/config.kcfg/splashscreensettings.kcfg`). A wrong id written by hand
  (`org.kde.Breeze`) gave the Varanus splash: Plasma fell back to `~/.config/kdedefaults/ksplashrc`
  (`Theme=io.github.nwyfre.varanus.desktop`). The page writes `Theme=org.kde.breeze.desktop` even
  though it equals the kcfg default, so the pick wins over the Varanus default.
- The Splash Screen page shows the Varanus tile without a preview (`shots/kcm-splash-1.png`),
  the known follow-up (no `contents/previews/splash.png`).
- On `wown1`'s first login one shot (`wown1-first/022.png`) shows the Varanus splash drawn
  smaller and lower; not looked into.
- The VM's old local mirror repos (`mirror-varanus-core`, `-gaming`, `-kernel`, port 8089)
  failed to refresh and `zypper dup` stops then, so they were disabled with `zypper mr -d`. The
  overlay now has users `wown1` and `wown2`, both Tumbleweed themes and the admin's picks: reset
  it before reuse.

## More boot and look checks in the look VM (task 6.1, 2026-12-20)

The same overlay as task 5.4, by hand, for spec scenarios no test had covered yet. Shots in
`build-out/vm/look/own/` and `shots/`.

| Scenario | What was done | Result |
|---|---|---|
| Wallpaper picker | `wown2` (Varanus wallpaper): right-click on the desktop, Desktop and Wallpaper | the Images list shows "Varanus", by "Varanus OS", next to Plasma's "Hanabi" (`shots/wallpaper-picker.png`) |
| About page link | the 5.1 shot `sizes/1920x1080/1920x1080-about.png` | Varanus logo and `https://github.com/Apeirux-Studio/Varanus-Linux` under the OS name |
| Many boot entries | `GRUB_THEME` back to Varanus, 12 `menuentry "Test entry NN" { true }` in `/etc/grub.d/40_custom`, `grub2-mkconfig` (23 entries in the top menu); at the menu, Down 15 times, then Up 3 times | the list scrolls, the highlighted entry stays visible, the scrollbar's thumb moves, the countdown stops at the first key (`own/many-sheet.png`); `40_custom` restored after |
| No display | the VM started with `-vga none` (no display device, no `/dev/dri`), serial console only | ssh 21 s after the start (GRUB's 8 s timeout included); `graphical.target` after 2.65 s in userspace, 4.61 s in all; with a display the same kernel took 5.41 s. `plymouth-start` and `plymouth-quit-wait` finished; the display manager is up with no greeter, as there is no screen |
| Removed branding | `zypper -n rm grub2-branding-varanus` (`GRUB_THEME` was ours), reboot | removes `grub2-branding-varanus`, `varanus-base`, `varanus-desktop-kde` and `varanus-gaming` (the meta-packages require it); the `GRUB_THEME` line and both theme folders are gone, `grub.cfg` loads no theme; GRUB shows its plain menu ("GNU GRUB version 2.16", `own/removed/grub.png`) and the system boots to the login screen |

- Removing the GRUB branding takes the meta-packages with it, as with any package they
  require. The other packages stay installed; the meta-packages come back with
  `zypper in varanus-base` (not run).
- The menu with no theme also lists "Start bootloader from a read-only snapshot" (snapper),
  as the themed one does after the UEFI entries.
- Not covered here: the splash during an offline update, and the splash and menu with
  `grub2-bls` or systemd-boot (only the package level: `grub2-branding-varanus` stays out with
  `grub2-x86_64-efi-bls`, "Package install test" above).

## Themed disk password prompt (2026-12-27)

Question (roadmap "Encrypted boot look", option chosen by the user: one password, typed at a
themed screen): can the EFI partition's `grub.cfg` draw the Varanus background before GRUB's
`cryptomount` asks, and what rewrites that file?

Run: `ENCRYPT=1 TW_MIRROR=https://ftp.fau.de/opensuse tests/installer/agama-vm-test.sh` (252
pass, 0 fail; output `build-out/vm/agama-enc-2026-12-27.out`), then
`tests/branding/vm-enc-prompt.sh` on an overlay of that disk (output `build-out/vm/enc-prompt.out`,
screenshots `build-out/vm/enc-prompt/`). shim 16.1-4.3, grub2-x86_64-efi 2.16-7.1,
grub2-branding-varanus 0.1.0-3.1.

| Case | Result |
|---|---|
| EFI partition layout | one `grub.cfg`, in `\EFI\varanus\`; none under `\EFI\boot\`. Boot entry `varanus-secureboot` |
| EFI `grub.cfg` content | `cryptomount -u <uuid>`, `search` for the root, `set prefix=(${root})/boot/grub2`, `source` |
| `gfxterm` lines in front of `cryptomount`, Secure Boot on | prompt in Unifont on black, firmware text gone; `background_image`: "can't find command" |
| The same, Secure Boot off (fresh firmware vars) | the same |
| Password typed at that prompt | accepted, both cases; the themed menu and boot follow |
| `insmod` of `all_video gfxterm gfxterm_background png jpeg tga video_bochs efi_gop` | each prints "ok", `tga` too (its name is nowhere in `grub.efi`) |
| `update-bootloader --refresh` | file untouched (same time and checksum) |
| `update-bootloader --reinit` | file rewritten, our lines gone |
| `zypper in -f shim`, `zypper in -f grub2-x86_64-efi` | file rewritten each time, our lines gone |
| A directory of ours next to it (`\EFI\varanus\varanus\`) | survives all four |

- Tumbleweed's `grub.efi` is one image with a fixed module list (`grub2.spec`, `grub-mkimage ...
  ${GRUB_MODULES}`, read 2026-12-27 with `osc cat openSUSE:Factory grub2 grub2.spec`). It has
  `gfxterm`, `gfxmenu`, `png`, `jpeg`, `font` and a memdisk of fonts, not `gfxterm_background`,
  which provides `background_image` and `background_color`. From the EFI partition there is no
  module directory, and with Secure Boot on GRUB runs with `lockdown=y`; `insmod` reports "ok"
  for modules it doesn't load (inferred from `tga`).
- The themed menu works because `gfxmenu` draws the theme's `desktop-image` itself. That covers
  the menu only: `cryptomount` asks in the terminal, which has no background without
  `gfxterm_background`. So on Tumbleweed's signed GRUB the prompt can be cleaned up (firmware
  text gone, Unifont, our own line above GRUB's), not given the Varanus background. Not tested:
  copying `gfxterm_background.mod` to the EFI partition with Secure Boot off.
- GRUB's own line (`Enter passphrase for hd0,gpt2 (<uuid>):`) comes from `cryptomount` and can't
  be reworded without patching the signed GRUB.
- The shim and grub2-x86_64-efi scriptlets flag `/run/update-bootloader/reinit` in `%post` and
  run `update-bootloader --reinit` in `%posttrans`, which runs `shim-install` and regenerates the
  file from `make_grubcfg` (no hook, no include). Lines of ours would need re-adding after every
  shim or grub2 update.
- `shim-install` also carries a GRUB-side TPM path: with `GRUB_TPM2_SEALED_KEY` set, the file
  tries `cryptomount -u <uuid> --protector tpm2` first (read in `/usr/sbin/shim-install`).

Sources: `/usr/sbin/shim-install` (shim 16.1-4.3), `grub2.spec` in openSUSE:Factory,
`rpm -q --scripts shim grub2-x86_64-efi`.

## Hardware checks (task 5.5, not yet)

Not run: the user accepted these as "not yet" on 2026-12-20, and the change was archived
without them. Each is marked "not yet (task 5.5)" in the spec it belongs to.

| Check | Spec requirement |
|---|---|
| Plymouth splash on an NVIDIA system with `varanus-nvidia` (the splash shows, or it falls back to text with no delay) | boot-branding: boot splash, no splash where it can't draw |
| Splash and GRUB menu on a real 4K screen (size and scale) | boot-branding: fits the screen |
| Wallpaper on a real 4K screen | desktop-kde-look: wallpaper |
