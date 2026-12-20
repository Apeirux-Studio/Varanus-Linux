# Design

## Context

See proposal.md "Why". The ISO is `home:johnny_swingdice:Varanus:Images/agama-installer`, a
`_link` to Factory's package with our own `agama-installer.kiwi` and `_multibuild`
(decisions.md "ISO sources"). Everything else comes from Factory, including
`config-cdroot.tar.xz`, which KIWI unpacks into the ISO's root.

How the ISO's boot menu is made today (Factory sources read 2026-12-20, `osc cat
openSUSE:Factory agama-installer`; ISO Build4.1 read with `bsdtar`):
- `config-cdroot.tar.xz` holds `fix_bootconfig.<arch>` for seven architectures and a
  2048-byte `.signature` (a UUID padded with zeros; what reads it is not known). KIWI puts
  them in the ISO tree. Build4.1 has `/.signature` at its root.
- The `editbootconfig` hook (Factory's `fix_bootconfig`) installs a `xorriso` wrapper. Just
  before the ISO is written, the wrapper runs `fix_bootconfig.x86_64` on the tree, which
  rewrites `boot/grub2/grub.cfg`, and then deletes the `fix_bootconfig.*` scripts.
- `fix_bootconfig.x86_64` sets the theme to `SLE` if that folder exists, otherwise
  `openSUSE`. Then it writes the whole menu. `set theme=` is guarded by `-f`, so a missing
  theme gives the plain menu. The `loadfont` lines for the theme's `.pf2` files are guarded
  the same way.
- `EFI/BOOT/grub.cfg` searches for the ISO, sets `prefix=($root)/boot/grub2` and runs
  `configfile ($root)/boot/grub2/grub.cfg`, so UEFI boots, with or without Secure Boot, use
  that one file.
- KIWI copies the theme that `<bootloader-theme>` names from the image root
  (`/usr/share/grub2/themes/<name>`) to the ISO's `boot/grub2/themes/<name>`. Build4.1 has
  only `starfield` there, the theme our kiwi file names.

The live splash today: Build4.1's live initrd holds Plymouth with `plymouthd.defaults`
`Theme=spinner` (from `plymouth-branding-upstream`), but only the `details` and `text`
themes. No `plymouth-theme-spinner` is on the ISO, so the live boot has no graphical
splash. The initrd is built in the image by dracut, with `plymouth-dracut` installed.

The Varanus theme and splash are as shipped in `add-branding` (spec `boot-branding`,
design D3 and D4 of the archived change). With Secure Boot on, the signed GRUB loads no
`.pf2` font, and the theme uses only the built-in Unifont (docs/research/branding.md "GRUB
theme fonts and Secure Boot"). The ISO boots the same shim and signed GRUB as an installed
system.

## Goals / Non-Goals

**Goals:**
- The same theme files as the installed system, from the same published packages. No
  ISO-only art.
- The smallest possible diff to Factory's script, so it's easy to bring over their changes.
- The ISO stays desktop-agnostic: a later COSMIC profile gets the same boot look.

**Non-Goals:**
- New or renamed menu entries, or a different timeout. Factory's menu stays as it is.
- The installer's kiosk, Firefox or Agama's web UI look.
- BIOS boot of the ISO. Its GRUB reads the same `grub.cfg`, so it should get the theme too,
  but this change doesn't test it (Varanus needs UEFI, proposal.md).
- The Tumbleweed branding stubs still on the ISO (`branding-openSUSE`, the gio,
  NetworkManager and systemd ones). That's the Release package's job.

## Decisions

### D1. Our own `config-cdroot`, kept as source and packed on push
`images/config-cdroot/` holds `fix_bootconfig.x86_64` and Factory's `.signature`, copied byte
for byte. `tools/push-images` packs that folder into `config-cdroot.tar.xz` in the osc
working copy, where it replaces Factory's through the `_link`. The archive is reproducible:
sorted names, owner and group 0, a fixed mtime, `xz`. Only x86_64's script is kept, because
the kiwi file is x86_64 only. The `fix_bootconfig` wrapper runs `fix_bootconfig.$arch` only if
it exists.
- Alternatives: commit the `.tar.xz` itself (a binary in git, so a review can't read the
  diff); keep Factory's archive and patch the generated `grub.cfg` from a wrapper hook (we
  would own a copy of `fix_bootconfig` instead, and where KIWI runs the hook from is not
  known); ship our theme under the folder name `openSUSE` (our package would carry their
  name, and `GRUB_THEME` on installed systems would be confusing).
- This widens decisions.md "ISO sources", which keeps `fix_bootconfig` and the
  `config-cdroot` scripts from Factory. Recorded with /decide (task 1.1).

### D2. A two-line change to Factory's script, with a drift check
`fix_bootconfig.x86_64` is Factory's file as of the copy, with an SPDX line
(`GPL-2.0-only`, Agama's `live/` license) and a header comment added. The code changes are
the theme choice, where `theme="varanus"` replaces the `SLE`/`openSUSE` test, and `quiet`
before `splash=silent` on the "Install" entry (added in task 3.2: without it 1-2 s of kernel
and systemd text showed before the splash; decisions.md "ISO sources", changed 2026-12-20).
Failsafe, Check Medium and Rescue keep their text. The `.pf2`
`loadfont` lines stay. They name files our theme doesn't ship, and their `-f` guards skip
them. A smaller diff is worth more than tidier lines.
- Drift: `images/config-cdroot/UPSTREAM` records the Factory source revision and the sha256
  of Factory's `fix_bootconfig.x86_64` and `.signature` we copied from. Before it commits,
  `tools/push-images` fetches Factory's current `config-cdroot.tar.xz`. If either hash or the
  archive's list of x86_64-relevant files differs, it stops and shows the diff, and we carry
  the change over by hand. `-n` shows the same check.
- Shellcheck findings in Factory's lines get a file-level `disable` with a reason. We don't
  rewrite their code.

### D3. Kiwi: swap the two branding packages and the theme name
In `images/agama-installer.kiwi` (profile `Varanus_KDE`), `grub2-branding-varanus` and
`plymouth-branding-varanus` replace `grub2-branding-upstream` and
`plymouth-branding-upstream`, and `<bootloader-theme>` becomes `varanus`. Both come from
`:Core`, which the `:Images` repository already has first in its path.
- `plymouth-branding-varanus` Requires `plymouth-plugin-two-step`, `plymouth-scripts` and
  `google-noto-sans-fonts`, and sets `Theme=varanus` in `plymouthd.defaults`. With
  `plymouth-dracut` in the image, the live initrd should get the theme folder, the plugin
  and the font, as it does on an installed system (docs/research/branding.md, task 1.2).
  Inferred for KIWI's live initrd until the ISO boots (task 3.2).
- `grub2-branding-varanus`'s `%post` runs `activate-theme install`, which copies the theme
  to the live root's `/boot/grub2/themes/varanus` and returns early when there is no
  `/etc/default/grub` (read in `branding/activate-theme`). The ISO menu doesn't use either:
  KIWI copies from `/usr/share/grub2/themes/varanus`. Nothing on the ISO provides
  `grub2-branding` or `plymouth-branding` besides ours once the upstream ones are gone.
- Alternative: keep `starfield` as KIWI's theme and copy ours in from the script. That is
  more custom code, and KIWI already copies a named theme.

### D4. Tests: a boot-only ISO look test, plus the full install from the new ISO
`tests/branding/vm-iso-look.sh` (new, `tests/lib/vm.sh`, no install, a few minutes a run)
boots the ISO with Secure Boot on and with it off:
- Waits for "press 't'" on the serial console. Factory's `grub.cfg` prints it on EFI, and
  its terminal output includes serial. Then it takes a menu screenshot. The menu counts as
  themed at 500 colors or more, the same rule as `boot_check`.
- Default entry: screenshots about once a second until the kiosk (`gdm.service` active over
  ssh, as `agama-vm-test.sh` gets in through the OEMDRV pre script). Frames are classified
  with `look_vm.py frame`, and at least one must be a splash frame.
- Text mode: sends `t` at the menu and screenshots the plain menu (a handful of colors).
- Failsafe: Down, then Enter. No splash frame, and text on screen.

`agama-vm-test.sh` (`ISO=`) swaps its log-only theme lines for checks: `grub.cfg` sets the
theme to `themes/varanus/theme.txt`, and the ISO holds `boot/grub2/themes/varanus/theme.txt`.
One full install from the rebuilt ISO (Secure Boot on) checks that nothing else changed.

## Risks / Trade-offs

- [Factory changes its `fix_bootconfig.x86_64` or `config-cdroot`, for example for a new
  Agama] → our copy goes stale without anyone noticing. The D2 check stops the push, and we
  run it before every ISO push. Between pushes OBS rebuilds with our old archive, which keeps
  working because the menu doesn't depend on Agama's code.
- [KIWI's live initrd leaves out the Plymouth theme] → task 3.2 finds no splash frames.
  The fallback is to add the theme's dracut needs by hand, or KIWI's `<bootsplash-theme>`.
  Decide only if it fails.
- [`google-noto-sans-fonts` and the two-step plugin make the ISO bigger] → a few MB on a
  roughly 900 MB ISO. The size goes in the research note.
- [`.signature`'s reader is unknown] → it's kept byte for byte, so nothing changes for
  whatever reads it.

## Migration Plan

Push `images/` (user OK) and rebuild the ISO on OBS. To roll back, revert the commit and
push again: Factory's `config-cdroot.tar.xz` comes back through the `_link` once ours is gone.
