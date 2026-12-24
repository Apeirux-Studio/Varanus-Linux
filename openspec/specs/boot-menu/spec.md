# boot-menu Specification

## Purpose
How the GRUB menu of a system installed from the Varanus ISO looks and behaves: which entries
it lists, which one is highlighted, and how its recovery entries boot.

## Requirements

### Requirement: Every kernel is a top-level entry
On a system installed from the Varanus ISO, the GRUB menu SHALL list every installed kernel, both
flavors and every version, as a top-level entry, with no "Advanced options" submenu, with Secure
Boot on and off. This covers classic GRUB, which the ISO installs; grub2-bls and systemd-boot are
out of scope.
Verified by: `tests/installer/agama-vm-test.sh` (2026-12-21) and `LAYOUT=flat
tests/boot-default/vm-update-test.sh` (2026-12-08); docs/research/boot-default.md. Hardware: not
yet.

#### Scenario: Both flavors installed
- **WHEN** the installed system has kernel-cachyos and kernel-default
- **THEN** both appear in the GRUB menu's top-level list
- **AND** the menu has no "Advanced options" entry

#### Scenario: After a kernel update
- **WHEN** a newer kernel is installed and the old one is kept
- **THEN** both versions appear as top-level entries after the next boot menu rebuild

### Requirement: The default kernel is highlighted
When the GRUB menu opens, the highlighted entry SHALL be the kernel that boots when the user
presses nothing, as chosen by the boot-default-kernel rules.
Verified by: GRUB screenshots of the first and second boot, `tests/installer/agama-vm-test.sh`
with Secure Boot on and off (VM, 2026-12-21; same note). Hardware: not yet.

#### Scenario: Secure Boot on, cert not yet enrolled
- **WHEN** the installed system boots for the first time with Secure Boot on
- **THEN** the highlighted entry is kernel-default

#### Scenario: kernel-cachyos is the default
- **WHEN** the default boot kernel is kernel-cachyos
- **THEN** the highlighted entry is the newest kernel-cachyos, not a submenu

### Requirement: Recovery entries boot without the GPU driver
Each kernel entry SHALL be followed by its recovery entry, and a recovery entry SHALL boot
that kernel in single-user mode with kernel mode setting off (`nomodeset`), so a broken GPU
driver can't leave the repair path with a black screen. Normal entries keep kernel mode
setting.
Verified by: `tests/installer/recovery-boot-test.sh` with Secure Boot on and off,
kernel-cachyos's recovery entry (VM, 2026-12-21; same note). Hardware: not yet.

#### Scenario: Recovery entry booted
- **WHEN** the user picks a kernel's recovery entry
- **THEN** that kernel boots with `single` and `nomodeset` on its command line
- **AND** the screen shows the system's text output on the firmware's framebuffer

#### Scenario: Normal entry booted
- **WHEN** the user boots a normal kernel entry
- **THEN** its command line has no `nomodeset`

### Requirement: Entries carry the Varanus name
On a system installed from the Varanus ISO, each GRUB kernel entry and its recovery entry SHALL
be titled with "Varanus OS" and the kernel version, and no entry SHALL say openSUSE Tumbleweed,
with Secure Boot on and off. An administrator's `GRUB_DISTRIBUTOR` in `/etc/default/grub` wins.
Verified by: tests/release/vm-release-check.sh, 2026-12-24 (VM, Secure Boot on and off); title source docs/research/release-package.md.

#### Scenario: First boot
- **WHEN** the installed system shows its GRUB menu for the first time
- **THEN** the kernel entries read "Varanus OS, with Linux" and the kernel version
- **AND** no entry names openSUSE Tumbleweed

#### Scenario: Administrator's name
- **WHEN** the administrator sets `GRUB_DISTRIBUTOR` and the menu is rebuilt
- **THEN** the entries use that name
