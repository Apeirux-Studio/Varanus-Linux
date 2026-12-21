# Design

## Context

See proposal.md "Why". The settings come from docs/decisions.md "GRUB menu" (changed
2026-12-21) and "Default boot kernel".

What this relies on, and where it was verified:
- grub2's `10_linux` honors `GRUB_DISABLE_SUBMENU=y`: every kernel becomes a top-level entry
  followed by its recovery entry, and GRUB highlights a saved entry id directly
  (docs/research/boot-default.md "Flat menu", grub2 2.16, VM, 2026-12-07).
- Recovery entries take `GRUB_CMDLINE_LINUX_RECOVERY` (default `single`) plus
  `GRUB_CMDLINE_LINUX`, never `GRUB_CMDLINE_LINUX_DEFAULT` (same note). So `nomodeset` in
  the recovery variable reaches recovery entries only, and SELinux's `security=selinux`,
  which Agama writes into `GRUB_CMDLINE_LINUX_DEFAULT`, stays off them as it does today.
- `grub2-mkconfig` reads only `/etc/default/grub`; there is no drop-in directory (same note).
  So the settings have to be lines in that file.
- Agama writes `/etc/default/grub` (with `GRUB_DEFAULT=saved`) and `grub.cfg` in its
  finishing step, before the post script runs. The post script's log already reads
  `GRUB_DEFAULT=saved` there, and the default its step 5 sets survives to the first boot
  (docs/research/installer.md; ISO Build6.1 install test, 2026-12-20). So nothing rewrites
  the file after the post script.
- `update-bootloader --refresh` rebuilds `grub.cfg` from `/etc/default/grub`
  (`tests/boot-default/vm-unit-test.sh` uses exactly this, 2026-12-07).
- `varanus-secureboot` (0.2.1 and later) saves the entry id in the flat layout and the id
  path in the submenu layout (decisions.md "GRUB menu"), and it reads the layout from
  `grub.cfg` when it runs.

## Goals / Non-Goals

**Goals:**
- Installed systems get the flat menu and `nomodeset` recovery entries from their first boot.

**Non-Goals:**
- Entry titles. They still say "openSUSE Tumbleweed" (from os-release); the release package
  changes them (roadmap "Release package").
- Systems that add our packages to an existing Tumbleweed install. No package edits
  `/etc/default/grub` (a file the admin owns), so they keep Tumbleweed's submenu.
- grub2-bls and systemd-boot. The ISO installs classic GRUB (`boot.default_efi_bootloader:
  grub2` in the product file).

## Decisions

**D1. The post script writes the settings, as a new step 4b before step 5.** It sets
`GRUB_DISABLE_SUBMENU=y`, `GRUB_CMDLINE_LINUX_RECOVERY="single nomodeset"`, and
`GRUB_DEFAULT=saved` if Agama didn't, in `/mnt/etc/default/grub`: each key's line is replaced
if present, appended if not. Then it runs `update-bootloader --refresh` in the target, with
`/proc`, `/sys` and `/dev` bound as for step 5, and logs `RESULT grub menu: ...` with the
three values and whether `grub.cfg` has a `submenu` line.
The file edit lives in a small helper, `/usr/libexec/varanus-installer/grub-menu <root>`
(`installer/grub-menu`), so a test can run it on a scratch root (task 2.2); the post script
calls it on `/mnt` and does the rebuild itself.
Why before step 5: step 5 (`varanus-secureboot default`) reads `grub.cfg` to pick the entry
id, and it must see the flat layout, or it saves a submenu path that the flat menu doesn't
have. Alternatives considered: a package scriptlet (`varanus-base` or `varanus-secureboot`)
that edits `/etc/default/grub` (a package editing an admin's file, and it would also change
Tumbleweed installs that add our packages); `GRUB_SAVEDEFAULT`/a KIWI image (no image exists
for installed systems).

**D2. A failure doesn't stop the install.** If the file is missing or the rebuild fails, the
step logs `RESULT grub menu FAIL: <reason>` and the script goes on. The system still boots
with Tumbleweed's submenu, which `varanus-secureboot` also handles. The post script treats
all its steps this way (installer decision "Installer post script").

**D3. The test checks the result four ways.** On the installed system: the three lines in
`/etc/default/grub`; `grub.cfg` has no `submenu` and every recovery `linux` line has
`single nomodeset`; the GRUB screenshot of each boot highlights a kernel entry (checked by
eye, as the existing GRUB screenshots); and one boot of a recovery entry (task 3.2) reads
`/proc/cmdline`. The same run checks `systemctl is-active scx.service ananicy-cpp.service`.

## Risks / Trade-offs

- [A Tumbleweed grub2 update ships a new `/etc/default/grub`] → The file is
  `%config(noreplace)` in `grub2-common` (rpm writes `.rpmnew`), so our lines stay
  (docs/research/boot-default.md "Flat menu", checked 2026-12-21).
- [Recovery boots on a system with no root password] → Agama lets the first user be the
  admin and leaves root without a password. Single-user mode then runs `sulogin`, which
  refuses the locked root account: no shell, and Enter continues to the login screen (task 3.2,
  Open Questions). That covers a broken GPU driver. A shell for systems that can't reach a
  login would be a follow-up change, not a reason to hold back `nomodeset`.
- [`nomodeset` on a system whose firmware gives no framebuffer] → Text output needs the
  UEFI GOP framebuffer (`simpledrm`); every UEFI system the ISO boots on has one, since the
  ISO's own GRUB menu uses it. Legacy BIOS is out of scope (the ISO is UEFI-only for Secure
  Boot; not re-checked here).

## Migration Plan

New installs only. Already installed Varanus systems (test VMs) keep their menu; a user can add
the same lines by hand and run `sudo update-bootloader --refresh`. Rollback: varanus-installer
0.2.7 and the previous ISO.

## Open Questions

None. Answered by task 3.2 (2026-12-21): with root locked, single-user mode gives no shell;
`sulogin` offers only "Press Enter to continue", and Enter continues to the normal login screen
with `nomodeset` still on (docs/research/boot-default.md "Flat menu on installed systems").
