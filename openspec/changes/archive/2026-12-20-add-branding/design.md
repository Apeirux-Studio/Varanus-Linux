# Design

## Context

See proposal.md "Why". The art choice is decisions.md "Branding art" (2026-12-18). The
reference images are `docs/branding/concept-2026-12.png` and `splash-2026-12.webp`, and the
palette and splash notes are in `docs/branding/README.md`.

What an installed system has today (VM install 2026-12-18, `build-out/vm/baloo-3.3/`):
`GRUB_CMDLINE_LINUX_DEFAULT="splash=silent mitigations=auto quiet security=selinux"`, but no
Plymouth package and no GRUB branding. Tumbleweed's `branding-openSUSE` and the gio,
NetworkManager and systemd branding stubs are present. They stay: the release package handles
them. SDDM uses Breeze through `/usr/lib/sddm/sddm.conf.d/50-varanus-theme.conf`. The Varanus
global theme sets `[ksplashrc] Theme=org.kde.breeze.desktop` and leaves the wallpaper as Plasma's.
The launcher button uses our `varanus-launcher.svg` icon (four squares). Everything here is in
`varanus-desktop-kde`.

Tumbleweed behavior this relies on, read 2026-12-18 with `tools/tw-pkg` and the RPMs:
- `plymouth` Requires `plymouth-branding`. `plymouth-branding-openSUSE` and
  `-upstream` provide it, and each ships only `/usr/share/plymouth/plymouthd.defaults`
  (openSUSE's: `Theme=bgrt`, `ShowDelay=0`, `DeviceTimeout=8`). `plymouth-theme-spinner` is a
  `two-step` theme (`plymouth-plugin-two-step`, animation frames, Requires `cantarell-fonts`).
- `grub2-branding-openSUSE` ships its theme in `/usr/share/grub2/themes/openSUSE/`. Its
  `%post` runs `activate-theme`, which copies the theme to `/boot/grub2/themes/`, sets
  `GRUB_THEME` and `GRUB_BACKGROUND` in `/etc/default/grub` (it always overwrites them), and
  asks `update-bootloader --refresh` in `%posttrans`. It Requires `(grub2 or grub2-common)`.
- Verified 2026-12-18 in a container (docs/research/branding.md, task 1.2): `splash=silent`
  turns the splash on (plymouthd checks for it by name; `splash=verbose` turns it off).
  `grub2-branding-openSUSE` and both `plymouth-branding-*` packages provide and conflict with
  their capability (`grub2-branding`, `plymouth-branding`). `grub2-branding-upstream` provides
  and conflicts with nothing and installs alongside openSUSE's without touching `GRUB_THEME`.
  plymouth-dracut copies the theme folder, `two-step.so`, `label-freetype.so`, both renderers,
  and the font file the theme's `Font=` names; the spinner theme adds about 1.2 MiB.
- Verified 2026-12-18 in the look VM (task 1.6): Plasma uses `[Wallpaper]` from a global
  theme's defaults for the desktop and the lock screen, but ignores `[kscreenlockerrc]` there.
- Verified 2026-12-18 in the look VM (task 1.7): SDDM and the Login Screen KCM accept a theme
  folder whose QML files are relative links to Breeze's.

## Goals / Non-Goals

**Goals:**
- Every image is rendered at build time from sources in the repo, so a change to a layer is
  one edit and a rebuild.
- The boot pieces are desktop-agnostic and follow Tumbleweed's `*-branding-*` model, so
  COSMIC later reuses them unchanged.
- An admin's or user's own choice always wins, now and after updates.

**Non-Goals:**
- A true vector lizard head. It stays a cleaned-up raster (decisions.md "Branding art").
- The ISO's boot menu and splash, os-release and the product (proposal.md "Not in scope").
- Translating the splash's password prompt beyond what Plymouth does itself.

## Decisions

### D1. One source package, `varanus-branding`, with four subpackages
`branding/varanus-branding.spec` (noarch, `:Core`) builds:
- `plymouth-branding-varanus`: `Provides: plymouth-branding` and `Conflicts: plymouth-branding`,
  as Tumbleweed's own branding packages declare it (a package's conflict with its own provide is
  ignored, so only one provider can be installed). It also obsoletes `plymouth-branding-openSUSE`
  and `-upstream` (user, 2026-12-19): with the conflict alone, zypper asks which to keep and
  `zypper -n` cancels, so an unattended update would stop (task 3.5). It ships `plymouthd.defaults`
  (`Theme=varanus`) and the theme in `/usr/share/plymouth/themes/varanus/`.
- `grub2-branding-varanus`: the theme in `/usr/share/grub2/themes/varanus/` and the activation
  script (D4). `Provides: grub2-branding`, `Conflicts: grub2-branding` and
  `Obsoletes: grub2-branding-openSUSE`, so it replaces that package without asking. `grub2-branding-upstream` may stay installed: it isn't part of that
  scheme and doesn't set `GRUB_THEME`.
- `varanus-wallpapers`: `/usr/share/wallpapers/Varanus/` (D5) and the plain backgrounds in
  `/usr/share/varanus/backgrounds/`.
- `varanus-logos`: the full logo and the simplified mark as hicolor icons
  (`distributor-logo-varanus`, `varanus-logo`, sizes 16 to 512 and scalable where the layer is
  vector). The release package can name them in os-release `LOGO=` later.

`varanus-base` Requires `plymouth`, `plymouth-dracut`, `plymouth-branding-varanus` and
`(grub2-branding-varanus if grub2-common)`: an installed system has `grub2-common` and
`grub2-x86_64-efi`, and no package provides `grub2` (on x86_64 that package is BIOS GRUB;
task 1.5). Whether `grub2-x86_64-efi-bls` also brings `grub2-common` is checked in task 4.1.
`varanus-desktop-kde-look` Requires `varanus-wallpapers`
and `varanus-logos`. Recorded with /decide as "Branding packages" (task 1.1).
Alternatives considered: the files inside `varanus-base` and `varanus-desktop-kde` (no
`plymouth-branding` provider, so the solver would pick openSUSE's); one subpackage per desktop
for the wallpaper (the KDE folder layout works as plain image files for other desktops too).

### D2. Art built in layers, rendered by `rsvg-convert` at build time
`branding/art/` holds the layers:
- `wordmark.svg`: "VARANUS", "OS" and the side rules, drawn as clean geometry matching the
  reference (the "A" with no crossbar).
- `tagline.svg`: "ENGINEERED FOR PERFORMANCE." set in an OFL font with wide spacing, then
  converted to outlines, so no font is needed at build time. The font name and license go in
  the research note.
- `hexagons.svg`: generated by `branding/art/make-hexagons.py` (regular hexagons, fading out).
- `head.png`: the lizard head cut from `splash-2026-12.webp`, upscaled 4× with Real-ESRGAN
  (`realesrgan-x4plus`), cleaned by hand (alpha edge, the amber eye), stored at 2× the
  largest size used (about 1600 px wide).
- `swoosh.png`: the swoosh background with the logo area filled with navy, upscaled the same
  way to 3840 px wide.
- `mark.svg`: the simplified mark for 16 to 48 px, from the gray one-color variant.

Three committed compositions embed these layers: `logo.svg` (head, wordmark and tagline) and
`background.svg` (navy, swoosh, hexagons), both in the 1672×941 reference frame, and `icon.svg`
(the head on a navy plate). The small UI images are their own SVGs (`plymouth/`, `grub/`).
`branding/art/render` (bash, awk, `rsvg-convert`) writes a small wrapper SVG per output size and
makes every PNG in `%build` (`BuildRequires: rsvg-convert`): a screen is the background
covering it (`xMidYMid slice`) with the logo contained in the same frame (`meet`), and the
logo and GRUB wordmark are cut from their frames by a view box. The upscaler runs only on the developer's machine;
its version and command go in docs/research/branding.md, and its output is committed.
Alternatives considered: committing the rendered PNGs (every size edited by hand); rendering
with Inkscape on OBS (large build dependency); upscaling on OBS (GPU tool, model weights).

### D3. Plymouth: a two-step theme, logo as the watermark
The theme uses the `two-step` plugin, as Tumbleweed's `spinner` does:
- the full logo as the watermark, centered;
- a plain navy background (`BackgroundStartColor` = `BackgroundEndColor` = `0x060b12`);
- a teal spinner as the throbber frames;
- no progress bar.

two-step already draws the password prompt, messages, shutdown, reboot and offline-update modes.
The prompt font is Noto Sans (`Font=Noto Sans 12`). `plymouth-branding-varanus` Requires
`google-noto-sans-fonts`: no Varanus package requires it by name (decisions.md "Fonts" covers the
other scripts; Noto Sans itself came in indirectly). plymouth-dracut copies the font file that `Font=` names into the initrd, and only that
one (`NotoSans-Regular.ttf`; task 1.2). Unlike `plymouth-theme-spinner`, the theme doesn't need
Cantarell. The package regenerates the initrd once in `%posttrans`
with `%regenerate_initrd_posttrans`, as Tumbleweed's kernel module packages do.
The swooshes stay off the boot splash: two-step tiles a background image rather than scaling it.
two-step draws the watermark at its own pixel size times the device scale, never scaled to the
resolution (task 1.4). The watermark is sized for 1920×1080 (exact size in task 2.4). Accepted
(user, 2026-12-18): a 4K screen at scale 1 shows it sharp at half the relative size, and one at
scale 2 (above 160 DPI, Tumbleweed's patch) shows it at the 1080p size, a little soft.
Alternatives considered: a `script` theme (scales to the screen, but prompt, messages and update
screens all to write and test, and still soft at scale 2 unless `DeviceScale=1`); `bgrt` with
our logo (shows the firmware's logo instead).

### D4. GRUB theme: activated like Tumbleweed's, but the admin's `GRUB_THEME` wins
The theme has:
- `theme.txt` with navy and the swoosh background (`desktop-image-scale-method: crop`);
- the wordmark at the top, as its own image component (560 px wide) placed by percentage, so the
  `crop` of the background to a smaller mode never cuts it;
- a menu list with a scrollbar that shows 8 entries, 760 px wide, so that the menu, the
  countdown and the key hint fit in 800×600: the VM's firmware gave GRUB that mode for a
  2560×1080 screen (task 5.1);
- teal highlight pixmaps;
- text in GRUB's built-in font, `Gnu Unifont Mono Regular 16`, with no `.pf2` files. With
  Secure Boot on, Tumbleweed's signed GRUB refuses every font file ("prohibited by secure boot
  policy"; PNGs still load), so one look for Secure Boot on and off (user, 2026-12-18, task 1.5).
  `GRUB_GFXMODE` stays the installer's `auto`: the 16 px text is half the relative size on a
  4K screen (accepted, user 2026-12-18).

`%post` runs our own `activate-theme` (MIT, a short shell script, not a copy of openSUSE's Perl):
- it copies the theme to `/boot/grub2/themes/varanus/`;
- it sets `GRUB_THEME` only when the line is missing, commented out, already ours, or names
  `grub2-branding-openSUSE`'s theme (`/boot/grub2/themes/openSUSE/theme.txt`): that package
  wrote it, and its folder goes when ours replaces it (user, 2026-12-19). An admin's own theme
  stays;
- `update-bootloader --refresh` runs in `%posttrans` (Tumbleweed's
  `%update_bootloader_check_type_refresh_post` and `%update_bootloader_posttrans` macros).

`%preun` on removal deletes the copy and `GRUB_THEME` if it is still ours (in `%postun` the
script is already gone), and `%postun` refreshes `grub.cfg`, since a removed package's
`%posttrans` doesn't run. On systemd-boot and grub2-bls nothing reads `GRUB_THEME`.
Alternatives considered: setting `GRUB_THEME` in the installer's post script only (existing
installs never get it; decisions.md "GRUB menu" kept `GRUB_DEFAULT` there because a package
trigger runs too early, which doesn't apply to a theme); always overwriting it, as openSUSE does.

### D5. Wallpaper as a KDE wallpaper package, default set by the layout script
`/usr/share/wallpapers/Varanus/` has `metadata.json` (name "Varanus", `CC-BY-SA-4.0`, author
"Varanus OS") and `contents/images/` at these sizes:

| Aspect | Sizes |
|--------|-------|
| 16:9 | 1920×1080, 2560×1440, 3840×2160 |
| 16:10 | 1920×1200, 2560×1600, 3840×2400 |
| 21:9 | 2560×1080, 3440×1440 |
| 4:3 | 1600×1200 |

Each is composed for its aspect: logo centered, background extended, never stretched. Plasma
picks the nearest size.
The default is `[Wallpaper] Image=Varanus` in the Varanus global theme's `contents/defaults`, as
Breeze's defaults name `Next` (task 1.6). Plasma reads it as a default and writes nothing to
the user's config: a user's own pick wins, and a user who never picked one follows a change of
the default, existing users included.
Lock screen: `/usr/etc/xdg/kscreenlockerrc` with `[Greeter][Wallpaper][org.kde.image][General]
Image=` the plain background in `/usr/share/varanus/backgrounds/`, where the wallpaper picker
doesn't list it. A `[kscreenlockerrc]` group in the theme's defaults is ignored: startplasma
copies only a fixed list of files to `kdedefaults` (task 1.6, docs/research/branding.md).
Alternatives considered: setting the wallpaper in `look-and-feel-layout.js` (works only for new
desktops, and writes the choice into the user's config).

### D6. SDDM: a `varanus` theme that reuses Breeze's QML
`/usr/share/sddm/themes/varanus/` has its own `metadata.desktop` (with a `Screenshot=` preview
for the Login Screen KCM: a mock of the login screen drawn by `branding/art/render`, shipped in
`varanus-wallpapers` under `/usr/share/varanus/` and linked from the theme; user, 2026-12-19) and `theme.conf` (`background=` the plain background, `type=image`,
and `logo=`, which Breeze's `Main.qml` reads even when the logo is hidden). Breeze's `Main.qml`,
`Login.qml`, `Background.qml`, `KeyboardButton.qml`, `SessionButton.qml` and `faces` are
relative links to `../breeze/` (task 1.7). The theme is in `varanus-desktop-kde-look`, with its
own `/usr/lib/sddm/sddm.conf.d/60-varanus-look.conf` naming `Current=varanus`. It comes after
`-settings`' `50-varanus-theme.conf` (`Current=breeze`), so removing the look brings back Breeze,
not SDDM's built-in theme with its on-screen keyboard over the password field (user,
2026-12-19). The package BuildRequires `plasma6-desktop` and `varanus-wallpapers`: Tumbleweed's
`brp-25-symlink` fails a build whose link targets are missing, and OBS rebuilds the package
when Breeze changes, so a renamed Breeze file fails the build. The
login form, clock, keyboard layout and session picker stay KDE's, and Breeze fixes reach us
with Plasma updates. If Breeze's QML later loads a new file by relative path, the theme gains a
link for it; `install-test.sh` fails if a linked file disappears.
Alternatives considered: a copy of Breeze's theme carried as a patch (rebased by hand); writing
Breeze's `theme.conf.user` (the KCM owns and overwrites it);
a fork as openSUSE does (`plasma6-sddm-theme-openSUSE`, to rebase at every Plasma release).

### D7. Plasma splash, launcher and About page in `varanus-desktop-kde`
- Splash: our own `contents/splash/Splash.qml` in the Varanus global theme (MIT, about 60
  lines): navy, the logo at a size relative to the screen, a spinner, fading out at the last
  stage. `[ksplashrc] Theme=` names the Varanus global theme.
- Launcher: `varanus-launcher.svg` becomes the simplified mark under the same icon name. Users
  whose panel came from the layout script get the new mark with no config change.
- About page: `/usr/etc/xdg/kcm-about-distrorc` with `LogoPath=` the 256 px
  `distributor-logo-varanus` image by its path (by icon name, BeautyLine's `distributor-logo`
  wins; task 4.4 dry run) and `Website=https://github.com/Apeirux-Studio/Varanus-Linux` until a
  project domain exists (roadmap "Later"). KInfoCenter reads it through `XDG_CONFIG_DIRS`, as Plasma reads
  `kdeglobals` (decisions.md "Desktop look").

### D8. Tests
- `tests/varanus-branding/install-test.sh` (container): the provides and conflicts; that the
  theme files and `plymouthd.defaults` are in place; that `lsinitrd` lists the theme; that the
  `GRUB_THEME` cases (missing, commented, ours, Tumbleweed's, admin's own) are handled; and that removal
  cleans up.
- `tests/installer/agama-vm-test.sh`:
  - QMP screenshots during boot: GRUB menu, splash, login screen. Secure Boot on (kernel-default
    and kernel-cachyos) and off.
  - A new `ENCRYPT=1` mode (an encrypted root in the Agama profile) types the password at
    GRUB's prompt, a wrong one first, and checks that the splash doesn't ask again (user,
    2026-12-20; the first real run found that GRUB asks and the initrd unlocks root without
    a prompt, docs/research/branding.md "VM tests from the published repos").
  - `SCREEN=WxH` boots the installed VM at 1024×768, 1920×1080, 2560×1080 and 3840×2160.
- `look-check.sh`: the wallpaper, lock screen, splash and launcher settings of the new user; the
  About page file; screenshots of the desktop and the lock screen.
- Hardware (user): splash on an NVIDIA system and on a real 4K screen.

## Risks / Trade-offs

- [Plymouth adds to every initrd and boot] → measured with the spinner theme (tasks 1.2, 1.3):
  0.4 to 1.2 MB more initrd and 0.07 to 0.22 s more boot (userspace only), on a 4.2 to 4.7 s VM
  boot. Accepted. `ShowDelay=0` stays: the cost comes from Plymouth's units, which a delay
  doesn't remove, and the splash showed for only 2 to 3 s, so a delay would hide it on a fast
  boot (inferred). Measure ours again in task 5.1.
- [NVIDIA proprietary has no DRM device until `nvidia-drm` loads] → `DeviceTimeout=8` then
  text. The spec only asks that boot doesn't stop; checked on hardware (user).
- [The GRUB text size is fixed in pixels, so it's small at 4K] → accepted: Unifont 16 is the
  only font under Secure Boot (task 1.5). `GRUB_GFXMODE` stays the admin's.
- [Breeze's SDDM QML changes between Plasma versions] → the links follow it. `install-test.sh`
  fails if a linked file disappears.
- [The upscaled head shows artifacts at its largest size] → its largest use is the wallpaper at
  3840 px, where it is about 1200 px wide. It is stored at 1600 px and checked by eye.
- [The AI art may resemble existing work] → accepted with the decision (decisions.md "Branding
  art").

## Migration Plan

Existing installs get the new packages through `varanus-base` and `varanus-desktop-kde` at
their next `zypper dup`. The initrd is rebuilt once and `GRUB_THEME` is set if free. Existing
users keep their wallpaper and panels. They get the new login screen, Plasma splash (unless they
picked one), launcher mark and About page. Rollback: snapper snapshot, or `zypper rm
grub2-branding-varanus` (plain menu) and `plymouth-set-default-theme -R text`.

## Open Questions

- Whether the tagline font matches the reference closely enough. If not, the tagline is drawn
  as outlines by hand like the wordmark.
