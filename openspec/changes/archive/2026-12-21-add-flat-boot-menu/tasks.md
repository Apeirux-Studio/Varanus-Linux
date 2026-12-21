# Tasks

## 1. Facts the design relies on

- [x] 1.1 Check how Tumbleweed's grub2 ships `/etc/default/grub` (`tools/tw-pkg files grub2`, then `rpm -qp --qf '[%{FILEFLAGS:fflags} %{FILENAMES}\n]'` in the tools container): `%config(noreplace)`, `%ghost`, or written by a scriptlet. Record it in docs/research/boot-default.md "Flat menu" and fix design.md's first risk to match. Verify `tools/check docs/` passes

## 2. Post script and package

- [x] 2.1 `installer/varanus-post.sh`: step 4b (design.md D1, D2): set `GRUB_DISABLE_SUBMENU=y`, `GRUB_CMDLINE_LINUX_RECOVERY="single nomodeset"` and `GRUB_DEFAULT=saved` in `/mnt/etc/default/grub` (replace or append), run `update-bootloader --refresh` in the bound target, log `RESULT grub menu: ...` or `RESULT grub menu FAIL: <reason>`; update the header's step list. Verify `tools/check installer/` passes (shellcheck)
- [x] 2.2 `tests/installer/post-grub-test.sh` (new): run step 4b's code on a scratch `/etc/default/grub` in a throwaway Tumbleweed container (`docker run --rm opensuse/tumbleweed`), three cases: Agama's file (`GRUB_DEFAULT=saved`, no submenu line), a file that already has the three lines (no duplicates), a file with `GRUB_DEFAULT=0` (becomes `saved`). Verify it passes
- [x] 2.3 `installer/varanus-installer.spec` and `.changes`: version 0.2.8 with the change. Verify `tools/local-build installer` builds, rpmlint is clean, and `tests/installer/install-test.sh` passes

## 3. Install test and VM runs

- [x] 3.1 `tests/installer/agama-vm-test.sh` (D3): on the installed system check the three lines in `/etc/default/grub`, `grub.cfg` has no `submenu` line, every recovery entry's `linux` line has `single nomodeset` and no normal entry has `nomodeset`, the post log's `RESULT grub menu`, and `systemctl is-active scx.service ananicy-cpp.service`. Run a full install with the local 0.2.8 package: no `ISO=`, so the test boots the stock Agama ISO and loads `build-out/installer/varanus-installer-0.2.8*.rpm` into it; Secure Boot on, then `SECUREBOOT=0`. Verify every check passes, and check the GRUB screenshots of each boot by eye: a kernel entry is highlighted, no "Advanced options". Update the first two "Verified by:" lines in `specs/boot-menu/spec.md`
- [x] 3.2 Boot one recovery entry of the installed test disk (pick it in GRUB with the arrow keys, from the 3.1 run's disk): read `/proc/cmdline` over the serial console or a screenshot, and record what single-user mode does with the installer's default root setup (design.md "Open Questions"). Verify the command line has `single nomodeset` and the screen shows text output; update the third "Verified by:" line
- [x] 3.3 Research note: docs/research/boot-default.md "Flat menu on installed systems" (date, run commands, results table for 2.2, 3.1, 3.2, screenshot paths, the locked-root finding). Verify `tools/check docs/` passes

## 4. Publish and ISO

- [x] 4.1 (user OK) Commit and push; confirm varanus-installer 0.2.8 builds and publishes in `:Core`; request the `:Images` rebuild (`tools/tw osc rebuild home:johnny_swingdice:Varanus:Images agama-installer:Varanus_KDE x86_64_v3 x86_64`) and download the new ISO into `build-out/vm/varanus-iso/<build>/`. Verify the ISO's live root has varanus-installer 0.2.8 (`agama-vm-test.sh ISO=...` logs it)
- [x] 4.2 Full install from the new ISO with Secure Boot on (`ISO=... tests/installer/agama-vm-test.sh`). Verify every check passes, including those from 3.1

## 5. Docs

- [x] 5.1 docs/roadmap.md: tick "Flat GRUB menu on installed systems", name this change and the ISO build; update Next up. docs/decisions.md "GRUB menu": point "Verified" at the new research section. Verify `tools/check docs/` passes
- [x] 5.2 (hardware) The GRUB menu and a recovery boot on a real machine: "not yet" until the hardware round (user, 2026-12-21: hardware checks come after all other work). Leave the spec's lines naming it as not yet — not yet: part of the hardware round (user, 2026-12-21)
