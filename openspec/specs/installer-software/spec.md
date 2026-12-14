# installer-software Specification

## Purpose

What the Varanus installer puts on the target system: the base set, the gaming set and
the desktop of the edition the ISO is for, as explicit packages and without patterns.

## Requirements

### Requirement: The KDE ISO installs base, gaming and the KDE desktop
An install from the KDE edition's ISO SHALL put `varanus-base`, `varanus-gaming` and
`varanus-desktop-kde` on the target system, with Secure Boot on or off. On a CPU below
x86-64-v3 the installer refuses as before (spec `cpu-requirement`), so nothing is installed.
Verified by: `MIRROR=1 ISO=... tests/installer/agama-vm-test.sh` (ISO Build15.2, 2026-12-14),
with Secure Boot on and with `SECUREBOOT=0`: the three packages are installed.

#### Scenario: Default install
- **WHEN** the user installs from the KDE ISO with the defaults
- **THEN** `varanus-base`, `varanus-gaming` and `varanus-desktop-kde` are installed on the target

#### Scenario: Secure Boot off
- **WHEN** the user installs with Secure Boot off
- **THEN** the same three packages are installed

### Requirement: No patterns on the installed system
The installed system SHALL have no pattern packages, except
`patterns-glibc-hwcaps-x86_64_v3`, which zypp adds on any x86-64-v3 CPU
(decisions.md "Patterns and recommends").
Verified by: `tests/installer/agama-vm-test.sh` ("no patterns installed"), passing on ISO
Build15.2 with the desktop installed, Secure Boot on and off (2026-12-14).

#### Scenario: After install
- **WHEN** the install from the KDE ISO finishes
- **THEN** `rpm -qa 'patterns-*'` lists only `patterns-glibc-hwcaps-x86_64_v3`
