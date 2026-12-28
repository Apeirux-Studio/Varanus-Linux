# installer-storage Specification

## Purpose
What the Varanus installer does with the machine's disks: which disk it proposes, what it tells
the user before it erases one, and how the user changes it.

## Requirements

### Requirement: Disk notice when the machine has several disks
With more than one disk the installer could use, the installer SHALL show a notice at startup,
before the user can start the install. It SHALL name the picked disk (model, size, content),
say it will be erased, and say where on the Storage page to change that. With one such disk,
no notice SHALL be shown. Secure Boot on or off makes no difference.
Verified by: `agama-vm-test.sh` `DISKS=several` and default, 2026-12-28 (installer.md
"Several disks"). Secure Boot off: not yet.

#### Scenario: Several disks
- **WHEN** the ISO boots on a machine with a data disk, a Windows disk and a Linux disk
- **THEN** a notice over the installer's page names the picked disk by model and size, lists
  what's on it, says it will be erased, and points to Storage → Change target disk

#### Scenario: One disk
- **WHEN** the ISO boots on a machine with one disk besides the install medium
- **THEN** no disk notice is shown

#### Scenario: Unattended install
- **WHEN** an unattended profile (`inst.auto=` or an OEMDRV disk) drives the install
- **THEN** the notice doesn't stop or delay the install

### Requirement: The user can change the disk and how it is used
On the Storage page, the user SHALL be able to pick any disk as the target, choose to erase it
or keep its data (shrinking partitions), and edit partitions by hand. After a change, the
install SHALL touch only the disks the user chose, and `/` SHALL keep `compress=zstd:1`.
Verified by: `tests/installer/disk-choice-exp.sh` (UI choices, zstd kept) and
`agama-vm-test.sh DISKS=several` (install on vdc), 2026-12-28; installer.md "Several disks".
Shrink in a full install: not tested.

#### Scenario: Install to a disk that isn't first
- **WHEN** the user changes the target from the first disk to another one and installs
- **THEN** the other disks are unchanged and the installed system boots from the chosen disk

#### Scenario: Shrink instead of erase
- **WHEN** the target disk has partitions and the user picks "Keep current data"
- **THEN** the proposal shrinks partitions instead of deleting them
