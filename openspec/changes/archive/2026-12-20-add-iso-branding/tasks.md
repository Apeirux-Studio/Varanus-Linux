# Tasks

## 1. Decision

- [x] 1.1 /decide: widen decisions.md "ISO sources". The `_link` now also replaces Factory's `config-cdroot.tar.xz` with ours, packed from `images/config-cdroot/` by `tools/push-images` and guarded by the drift check (design.md D1, D2). Verify `tools/check docs/decisions.md` passes

## 2. ISO sources

- [x] 2.1 `images/config-cdroot/fix_bootconfig.x86_64`: Factory's file plus an SPDX line and a header, with `theme="varanus"` in place of the `SLE`/`openSUSE` test (D2; task 3.2 added `quiet` to the "Install" entry). Add `.signature` (Factory's, byte for byte) and `UPSTREAM` (the Factory revision and both sha256 sums). Verify with `diff` against `osc/factory-agama/cdroot/`: only the header and the theme lines differ, `.signature` is identical, and `tools/check images/` passes (file-level shellcheck disables, each with a reason)
- [x] 2.2 `tests/images/fix-bootconfig-test.sh` (new): run `fix_bootconfig.x86_64` on a scratch tree with a `.profile` (`kiwi_profiles=Varanus_KDE`) and check the `grub.cfg` it writes: `set theme=($root)/boot/grub2/themes/varanus/theme.txt`, the entry "Install Varanus KDE (x86_64)", Failsafe with `nomodeset`, the hidden `t` entry. Verify it passes
- [x] 2.3 `tools/push-images`: copy only regular files from `images/`; pack `images/config-cdroot/` reproducibly into `config-cdroot.tar.xz` (D1); fetch Factory's current archive and stop on drift (D2), with the same check under `-n`. Verify `tools/push-images -n` shows the new archive, passes the drift check, and gives the same archive bytes twice in a row, and that a faked `UPSTREAM` hash makes it stop; `tools/check tools/push-images` passes
- [x] 2.4 `images/agama-installer.kiwi` (D3): `grub2-branding-varanus` and `plymouth-branding-varanus` replace the upstream ones, `<bootloader-theme>varanus</bootloader-theme>`, and the comments and the header's change list updated. Fix the `images/_link` comment (config-cdroot is ours now). Verify `tools/check images/` passes (xmllint)

## 3. ISO build and tests

- [x] 3.1 (user OK) Commit, `tools/push-images`, then `osc rebuild` `:Images` `agama-installer:Varanus_KDE` if OBS doesn't start it itself (docs/research/installer.md "Our ISO from OBS"). Download the ISO into `build-out/vm/varanus-iso/<build>/`. Verify the build log copies `themes/varanus`, and that `bsdtar -tf` shows `boot/grub2/themes/varanus/theme.txt`, no `starfield`, and `/.signature`. Note the ISO size against Build4.1 (908 MB)
- [x] 3.2 `tests/branding/vm-iso-look.sh` (new, D4): boot-only runs of the ISO with Secure Boot on and off: themed menu shot (500 colors or more), splash frames on the default entry until `gdm.service` is active, plain menu after `t`, Failsafe with no splash frame, and no text frame on the default entry from the menu to the kiosk. Fix found in the first runs: `quiet` on the "Install" entry (D2, decisions.md "ISO sources", `tests/images/fix-bootconfig-test.sh` checks it) and keeping the splash until the kiosk paints. Check every shot by eye. Verify both runs pass, and update the two "Verified by:" lines in the change's `specs/boot-branding/spec.md`
- [x] 3.3 `tests/installer/agama-vm-test.sh` (`ISO=`): replace the logged theme lines with checks (`grub.cfg` names `themes/varanus/theme.txt`, the ISO has the theme folder, D4). Then run one full install from the new ISO with Secure Boot on (`MIRROR=1 ISO=...`). Verify every check passes
- [x] 3.4 Research note: docs/research/installer.md "ISO boot look" (date, run commands, results table for 3.1 to 3.3, ISO size, screenshot paths; move the Build4.1 live-initrd finding there: `Theme=spinner` with no spinner theme). Verify `tools/check docs/` passes

## 4. Docs

- [x] 4.1 docs/roadmap.md: tick "Themed boot menu" under the KIWI ISO item, name this change and the new ISO build; update Next up. Verify `tools/check docs/` passes
- [x] 4.2 (hardware) Boot the ISO from a USB stick on a real machine, Secure Boot on: themed menu and splash. Record it in the research note, or "not yet" with the user's OK, and set the spec's "Verified by:" lines to match — not yet, with the user's OK (2026-12-20); spec lines say so
