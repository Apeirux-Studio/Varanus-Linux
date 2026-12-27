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

### Requirement: Heroic is an unchecked choice in the software step
The installer's software step SHALL offer Heroic under a Gaming heading, unchecked by default.
Checked, the install SHALL put Tumbleweed's `heroic-games-launcher` on the target as installed
by the user, not as a dependency, and leave no pattern behind; unchecked, Heroic SHALL not be
installed. Secure Boot on or off makes no difference.
Verified by: `tests/installer/agama-vm-test.sh`, `HEROIC=off` and `HEROIC=on SECUREBOOT=0` (2026-12-26; docs/research/installer-app-selection.md "Heroic").

#### Scenario: Default install
- **WHEN** the user installs from the KDE ISO with the defaults
- **THEN** the software step lists Heroic under Gaming, unchecked
- **AND** `heroic-games-launcher` is not installed on the target

#### Scenario: Heroic checked
- **WHEN** the user checks Heroic in the software step and installs
- **THEN** `heroic-games-launcher` is installed on the target
- **AND** `zypper packages --unneeded` doesn't list `heroic-games-launcher`
- **AND** `rpm -qa 'patterns-*'` lists only `patterns-glibc-hwcaps-x86_64_v3`

#### Scenario: Heroic added later
- **WHEN** a user of an installed system without Heroic runs `sudo zypper install heroic-games-launcher`
- **THEN** Heroic is installed from Tumbleweed's repo
