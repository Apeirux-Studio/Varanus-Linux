# Proposal

## Why

The installer ISO is the first Varanus screen a user sees, and it still looks like a stock
GRUB and Plymouth: the boot menu is plain text, and the live system boots with Plymouth's
upstream splash. Factory's `fix_bootconfig.x86_64` writes a `grub.cfg` that names an
`openSUSE` theme, but our ISO only carries `starfield`, so GRUB loads no theme
(docs/research/installer.md "Our ISO from OBS"). The installed system got the Varanus boot
look in `add-branding` (spec `boot-branding`). This change gives the ISO the same look, so
the menu and splash match from the first boot of the USB stick to the installed desktop.

## What Changes

- The ISO's GRUB menu uses the Varanus theme: background, wordmark and the menu list from
  `grub2-branding-varanus`, with Secure Boot on and off. The menu entries stay as Factory's
  ("Install Varanus KDE (x86_64)", Failsafe, Check Medium, Rescue, UEFI Firmware Settings).
- The live system's boot splash is the Varanus splash (`plymouth-branding-varanus`): logo,
  spinner, no boot text, from the initrd until the installer's kiosk shows.
- `images/agama-installer.kiwi`: `grub2-branding-varanus` and `plymouth-branding-varanus`
  replace `grub2-branding-upstream` and `plymouth-branding-upstream`; `bootloader-theme`
  becomes `varanus`.
- `images/`: our own `config-cdroot` (Factory's `fix_bootconfig.x86_64` with the theme
  set to `varanus`), which replaces Factory's `config-cdroot.tar.xz` through the `_link`.
  `tools/push-images` packs it.
- No change to the installed system and no package version bump: both branding packages are
  already published in `:Core` (`varanus-branding` 0.1.0).

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `boot-branding`: adds two requirements for the installer ISO: "Installer boot menu" (the
  ISO's GRUB menu uses the Varanus theme, Secure Boot on and off) and "Installer boot
  splash" (the live system shows the Varanus splash until the installer appears). Existing
  requirements don't change.

## Impact

- Packages: none rebuilt. The ISO now pulls `grub2-branding-varanus` and
  `plymouth-branding-varanus` (and through it `google-noto-sans-fonts`,
  `plymouth-plugin-two-step`) from `home:johnny_swingdice:Varanus:Core`.
- OBS: `home:johnny_swingdice:Varanus:Images/agama-installer` (flavor `Varanus_KDE`) gets
  new sources and an ISO rebuild (user OK for the push).
- Files: `images/agama-installer.kiwi`, `images/_link` (comment), new
  `images/config-cdroot/`, `tools/push-images`, `tests/installer/agama-vm-test.sh`
  (screenshots of the ISO's menu and splash), docs.
- Decisions: relies on decisions.md "ISO sources" (a `_link` to Factory with our files
  overriding theirs), which today keeps `fix_bootconfig` and the `config-cdroot` scripts
  from Factory. Overriding `config-cdroot` widens that entry: record it with /decide.
  Also relies on "Branding packages" and "Branding art" (the art and packages as shipped).
- Upstream drift: our `fix_bootconfig.x86_64` is a copy. When Factory changes theirs, we
  carry the change over by hand (design.md D2 has the check).
