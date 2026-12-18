# Branding: Plymouth, GRUB branding and the initrd (tested 2026-12-18)

Facts for `openspec/changes/add-branding/` (design.md D1, D3). Later tasks (1.3 to 1.7, the art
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
