## ADDED Requirements

### Requirement: Entries carry the Varanus name
On a system installed from the Varanus ISO, each GRUB kernel entry and its recovery entry SHALL
be titled with "Varanus OS" and the kernel version, and no entry SHALL say openSUSE Tumbleweed,
with Secure Boot on and off. An administrator's `GRUB_DISTRIBUTOR` in `/etc/default/grub` wins.
Verified by: not yet (task 6.1); title source docs/research/release-package.md.

#### Scenario: First boot
- **WHEN** the installed system shows its GRUB menu for the first time
- **THEN** the kernel entries read "Varanus OS, with Linux" and the kernel version
- **AND** no entry names openSUSE Tumbleweed

#### Scenario: Administrator's name
- **WHEN** the administrator sets `GRUB_DISTRIBUTOR` and the menu is rebuilt
- **THEN** the entries use that name
