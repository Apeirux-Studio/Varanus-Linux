# system-identity Specification

## Purpose
What an installed Varanus system reports as its name and product, what Tumbleweed tools still
see of their base, and how the bootloader is installed under the Varanus name.

## ADDED Requirements

### Requirement: The system names itself Varanus OS
An installed system's os-release SHALL give `NAME="Varanus OS"`, `PRETTY_NAME="Varanus OS"` and
`ID="varanus"`, so `hostnamectl`, the desktop's About page and the console login say Varanus OS.
No login text or os-release field SHALL say openSUSE Tumbleweed, except `ID_LIKE` and CPE names.
Verified by: tests/release/install-test.sh, 2026-12-23 (container, os-release and
login texts); tests/release/vm-release-check.sh, 2026-12-24 (VM, Secure Boot on and off).

#### Scenario: After install
- **WHEN** the install from the ISO finishes and the system boots
- **THEN** `hostnamectl` shows `Operating System: Varanus OS`
- **AND** the console login screen greets with Varanus OS

#### Scenario: After an update
- **WHEN** the user runs `zypper dup` on an installed system
- **THEN** os-release still says Varanus OS

### Requirement: Tumbleweed tools still see a Tumbleweed base
os-release `ID_LIKE` SHALL start with `opensuse-tumbleweed` and also name `opensuse` and `suse`.
The system SHALL provide what Tumbleweed packages need from a release package
(`distribution-release`, `suse-release`), so tools that check for a SUSE-like system keep
working and no Tumbleweed package loses a dependency.
Verified by: tests/release/install-test.sh, 2026-12-23 (container);
docs/research/release-package.md "Install and swap".

#### Scenario: A tool checks the distribution family
- **WHEN** a tool such as `dkms` reads the first word of `ID_LIKE`
- **THEN** it sees `opensuse-tumbleweed` and takes its openSUSE path

#### Scenario: Tumbleweed packages install
- **WHEN** a Tumbleweed package that requires `distribution-release` or `suse-release` is installed
- **THEN** zypper resolves it without installing `openSUSE-release`

### Requirement: Varanus is the base product
The installed system SHALL have exactly one base product, `Varanus`, and SHALL NOT have
`openSUSE-release` or another Tumbleweed release package installed. zypper SHALL keep the
product up to date with `dup`.
Verified by: tests/release/install-test.sh, 2026-12-23 (container); `:Core` lists
`product:Varanus`, 2026-12-23; tests/release/vm-release-check.sh, 2026-12-24 (VM); docs/research/release-package.md
"Install and swap", "Published in `:Core`".

#### Scenario: Product query
- **WHEN** the user runs `zypper products -i`
- **THEN** the list shows `Varanus` as the base product and no openSUSE product

#### Scenario: Switch from openSUSE-release
- **WHEN** a system with `openSUSE-release` runs `zypper -n in --force-resolution varanus-release` once
- **THEN** zypper replaces `openSUSE-release` with `varanus-release` without asking
- **AND** later `zypper dup -n` runs keep `varanus-release` and ask nothing about the product

### Requirement: Packages Tumbleweed dropped are removed on dup
`zypper dup` on an installed system SHALL remove packages that Tumbleweed has dropped, as it
does on Tumbleweed: Varanus's release package SHALL carry Tumbleweed's list of dropped packages,
at most two days behind Factory's.
Verified by: tests/release/install-test.sh, 2026-12-23 (container); release-sync.yml by hand,
2026-12-23, its commit rebuilt on OBS (docs/research/release-package.md "Daily sync on GitHub").

#### Scenario: A dropped package is installed
- **WHEN** a package on Tumbleweed's dropped list is installed and no repo carries it any more
- **THEN** `zypper dup` removes it

#### Scenario: Factory updates its list
- **WHEN** Factory's list changes
- **THEN** a new release package with the new list is published within two days

### Requirement: Tumbleweed's vendor rules are kept
zypper SHALL treat the vendors Tumbleweed treats as one (openSUSE, Factory, SUSE) as one on
Varanus too, so updates of Tumbleweed packages don't stop at a vendor change. Our OBS vendor
SHALL NOT join that group.
Verified by: tests/release/install-test.sh, 2026-12-23 (container); tests/varanus-firstboot/vm-update-test.sh,
2026-12-24 (VM; docs/research/release-package.md "Updates on the installed system").

#### Scenario: Update across Tumbleweed vendors
- **WHEN** `zypper up` updates a package whose new build has another vendor of Tumbleweed's group
- **THEN** zypper updates it without a vendor-change question

#### Scenario: Our package and Tumbleweed's
- **WHEN** Tumbleweed and a Varanus repo both offer a package of the same name
- **THEN** `zypper up` doesn't switch between them

### Requirement: The bootloader is installed under the Varanus name
With UEFI, a new install SHALL put shim and GRUB in `/EFI/varanus` on the EFI system partition
and add a firmware boot entry named `varanus-secureboot`, with Secure Boot on and off.
Verified by: tests/release/vm-release-check.sh, 2026-12-24 (VM, Secure Boot on and off);
docs/research/release-package.md "Installed system checks, Secure Boot on and off".

#### Scenario: Firmware boot menu
- **WHEN** the user opens the firmware's boot menu after the install
- **THEN** it lists `varanus-secureboot`, and no `opensuse-secureboot` entry

#### Scenario: Secure Boot off
- **WHEN** the install runs with Secure Boot off
- **THEN** the system boots from `/EFI/varanus` as well

### Requirement: The firmware fallback stays current
When the fallback `EFI/boot/bootx64.efi` holds the shim Varanus ships, an update of shim SHALL
also update the fallback and its MokManager, as Tumbleweed does for its own name. A fallback
from another system (Windows, another distribution) SHALL be left alone.
Verified by: tests/release/efi-fallback-test.sh (container, 2026-12-23), tests/release/vm-fallback-test.sh (VM, Secure Boot on and off, 2026-12-24); docs/research/release-package.md "EFI fallback refresh", "EFI fallback in a VM".

#### Scenario: Shim update
- **WHEN** a new shim is installed and the fallback holds the previous Varanus shim
- **THEN** after the transaction the fallback is the new shim

#### Scenario: Another system owns the fallback
- **WHEN** the fallback is not a shim signed by the CA Varanus's shim uses
- **THEN** the shim update leaves it unchanged

#### Scenario: Firmware lost its boot entries
- **WHEN** the firmware has no `varanus-secureboot` entry and boots the fallback
- **THEN** the system boots with Secure Boot on and off
