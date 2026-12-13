# boot-default-kernel Specification

## Purpose
Varanus boots kernel-cachyos by default, respects the kernel flavor the user last picked in
the boot menu, and never defaults to a kernel that Secure Boot would refuse.

## Requirements

### Requirement: kernel-cachyos is the initial default
The default boot entry SHALL be the newest kernel-cachyos until the user picks another
flavor, whatever the version order between kernel-cachyos and kernel-default.
Verified by: `tests/boot-default/vm-unit-test.sh` (VM, Secure Boot on, 25 checks);
docs/research/boot-default.md "The default-boot-kernel unit". Not yet: a run where
kernel-default's version sorts above kernel-cachyos's (inferred: the unit picks by flavor).

#### Scenario: kernel-default has a higher version
- **WHEN** kernel-default's version sorts above kernel-cachyos's
- **THEN** the default entry is still the newest kernel-cachyos

### Requirement: The user's pick sticks
When the user boots another kernel flavor from the boot menu, that flavor SHALL become the
default, until the user picks another.
Verified by: `tests/boot-default/vm-unit-test.sh`.

#### Scenario: kernel-default picked
- **WHEN** the user boots kernel-default from the boot menu
- **THEN** the next boot without a key press runs kernel-default

#### Scenario: Flavor removed and reinstalled
- **WHEN** kernel-cachyos is removed and installed again while the preference is kernel-default
- **THEN** the default stays kernel-default

### Requirement: Newest kernel of the preferred flavor
After a kernel update within the preferred flavor, the default SHALL be the newest kernel
of that flavor.
Verified by: `tests/boot-default/vm-update-test.sh`; docs/research/boot-default.md
"Same-flavor kernel update".

#### Scenario: Same-flavor update
- **WHEN** a newer kernel-cachyos is installed
- **THEN** the default entry is the newer kernel-cachyos

### Requirement: Safety net for an unenrolled certificate
While Secure Boot is on and the kernel-cachyos cert isn't enrolled, the default SHALL be the
newest kernel-default, without changing the user's preference; kernel-cachyos SHALL return
as the default once the cert is enrolled.
Verified by: `tests/boot-default/vm-unit-test.sh`; `tests/boot-default/vm-bls-sb-test.sh`
(systemd-boot and grub2-bls).

#### Scenario: Cert not enrolled
- **WHEN** kernel-cachyos is installed under Secure Boot and its cert isn't enrolled
- **THEN** the default entry is kernel-default
- **AND** booting it doesn't count as the user's pick

#### Scenario: Cert enrolled
- **WHEN** the cert is enrolled in MokManager
- **THEN** the boot after the next one runs kernel-cachyos

### Requirement: Snapshot boots leave the default alone
When a read-only snapshot is booted from the snapshot menu, the default SHALL NOT change;
after `snapper rollback`, the first kernel booted SHALL NOT count as a pick.
Verified by: `tests/boot-default/vm-snapshot-test.sh`; docs/research/boot-default.md
"Snapshot boots and snapper rollback".

#### Scenario: Snapshot boot
- **WHEN** the user boots a read-only snapshot
- **THEN** the saved default is unchanged

#### Scenario: Rollback
- **WHEN** the user boots after `snapper rollback`
- **THEN** the default is set again from the stored preference

### Requirement: Same rules on every supported bootloader
The rules above SHALL apply on classic GRUB, grub2-bls and systemd-boot.
Verified by: `tests/boot-default/vm-bls-test.sh` and `vm-bls-sb-test.sh`; docs/research/boot-default.md
"systemd-boot and grub2-bls". Hardware: not yet (roadmap).

#### Scenario: systemd-boot
- **WHEN** Varanus is installed with systemd-boot
- **THEN** kernel-cachyos is the default and a manual pick sticks
