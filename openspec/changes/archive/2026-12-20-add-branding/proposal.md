# Proposal

## Why

An installed Varanus system doesn't look like Varanus yet. The kernel command line already
asks for a splash (`splash=silent quiet`), but there is no Plymouth, so boot shows text. The
GRUB menu has no theme (plain text). The login screen is KDE's Breeze, the Plasma splash is
Breeze, and the wallpaper is KDE's "Next" (docs/research/desktop-kde.md,
`build-out/vm/baloo-3.3/post.log`). The art now exists: the user chose to ship the
AI-generated Varanus art, rebuilt in layers so it stays sharp up to 4K (docs/decisions.md
"Branding art", 2026-12-18).

## What Changes

- **Boot splash:** Plymouth shows the full Varanus logo (lizard, wordmark, tagline) centered
  on navy, with a small teal spinner below it (user, 2026-12-18). It also shows shutdown and
  offline updates. On an encrypted install GRUB asks for the disk password before its menu,
  and the splash doesn't ask again (user, 2026-12-20). It has no progress bar and no live text.
- **Boot menu:** GRUB on an installed system uses a Varanus theme: navy background, the
  wordmark, a menu list that fits every kernel in the flat layout. A plain-text menu is the
  fallback where the theme can't load.
- **Desktop wallpaper:** the default wallpaper is the Varanus splash image (logo, wordmark,
  tagline, swooshes, hexagons), without the progress bar or page dots (user, 2026-12-18). It
  is sized for 16:9, 16:10, 21:9 and 4:3 up to 4K.
- **Login and lock screens:** SDDM and the Plasma lock screen use the Varanus background
  (swooshes and hexagons, no logo in the middle, where the login form sits).
- **Plasma splash:** after login, the Varanus logo and spinner, in place of Breeze's.
- **Logo:** the app launcher button shows a simplified Varanus mark in place of the four
  squares, and System Settings > About this System shows the Varanus logo and the project
  website.
- **Art pipeline:** the art is rebuilt as layers in the repo (wordmark, tagline and hexagons as
  SVG; the lizard head upscaled and cleaned; swooshes as a background layer), and the packages
  render every size from those sources.
- Not in scope: the ISO's boot menu and splash (the KIWI ISO change); os-release, `NAME`,
  `/usr/etc/SUSE-brand` and the product (the release package); the Agama installer's look;
  other desktops (COSMIC later); systemd-boot and grub2-bls, which have no theme support
  (Plymouth still shows there).

## Capabilities

### New Capabilities
- `boot-branding`: what the user sees from the boot menu to the login screen, on any desktop:
  the themed GRUB menu, the disk password at boot, the Plymouth splash and its shutdown screens.

### Modified Capabilities
- `desktop-kde`: "Graphical login into Plasma" names the Breeze login screen; it becomes the
  Varanus login screen.
- `desktop-kde-look`: new requirements for the default wallpaper, the lock screen, the
  Plasma splash, the launcher logo and the About page logo. "The user's choices win" also covers
  a user's own wallpaper and splash.

## Impact

- New source package `varanus-branding` (`branding/`, noarch) in
  `home:johnny_swingdice:Varanus:Core`, with subpackages `plymouth-branding-varanus`,
  `grub2-branding-varanus`, `varanus-wallpapers` and `varanus-logos`, all desktop-agnostic.
  The art sources live in `branding/art/`.
- `varanus-base` (`:Core`): Requires Plymouth, its dracut module and the Varanus Plymouth
  branding, plus the GRUB branding where GRUB is installed. `plymouth-dracut`, on hold in the
  Recommends drift list "for branding", leaves that list.
- `varanus-desktop-kde` (`:Core`): the login screen theme, the Plasma splash in the Varanus
  global theme, the wallpaper and lock screen defaults, the launcher icon and the About page
  file; new version 0.4.0.
- The ISO (`home:johnny_swingdice:Varanus:Images`) installs the new packages at its next
  rebuild. Its own boot menu stays unthemed.
- Existing installs get everything at their next `zypper dup`. The initrd is rebuilt once for
  Plymouth. `/etc/default/grub` gets `GRUB_THEME`, the same way Tumbleweed's own GRUB
  branding sets it. A user who picked another wallpaper, splash or login theme keeps it.
- Size: Plymouth and its theme add to every initrd (to be measured). The wallpapers add about
  10 to 20 MB (to be measured).
- Decisions relied on: "Branding art" (2026-12-18), "License: MIT" (artwork
  `CC-BY-SA-4.0`), "Name", "Desktop" (KDE-only files in the KDE package), "Desktop look"
  (vendor defaults through the global theme), "GRUB menu" (flat list), "Default boot kernel",
  "Patterns and recommends" (what a package needs is a Requires), "Planned OBS project layout"
  (branding in `:Core`). New, to record with /decide: "Branding packages" (Tumbleweed's
  `*-branding-*` model, Plymouth on by default).
