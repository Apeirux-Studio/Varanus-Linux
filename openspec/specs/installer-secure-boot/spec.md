# installer-secure-boot Specification

## Purpose
The Varanus installer works with Secure Boot on or off. With it on, it prepares the
kernel-cachyos certificate for enrollment and tells the user about the one-time
MokManager step at the next boot.

## Requirements

### Requirement: Secure Boot is optional
An install SHALL succeed with Secure Boot off, and the installed system SHALL boot
kernel-cachyos on its first boot, with no MokManager prompt.
Verified by: `SECUREBOOT=0 MIRROR=1 ISO=... tests/installer/agama-vm-test.sh` on Build14.4
(36 pass); no notice: the same test on the stock ISO with 0.2.3 (32 pass);
docs/research/installer.md "Secure Boot off" and "MokManager notice".

#### Scenario: Secure Boot off
- **WHEN** the user installs with Secure Boot off
- **THEN** no certificate is queued for enrollment
- **AND** the installer shows no MokManager notice
- **AND** the first boot runs kernel-cachyos

### Requirement: Certificate queued with Secure Boot on
With Secure Boot on, the installer SHALL queue the kernel-cachyos certificate for MOK
enrollment, with the password of the user account created during the install.
Verified by: `MIRROR=1 ISO=... tests/installer/agama-vm-test.sh` on Build14.5 (40 pass);
docs/research/installer.md "MokManager notice".

#### Scenario: Secure Boot on
- **WHEN** the user installs with Secure Boot on
- **THEN** one MOK enrollment request is pending after the install
- **AND** entering that user's password in MokManager at the next boot enrolls the cert

### Requirement: MokManager notice
With Secure Boot on, the installer SHALL show a dialog after the install that explains the
MokManager screen at the next boot and names `sudo varanus-secureboot` for later. The install
SHALL NOT wait on the dialog; OK closes it.
Verified by: Build14.5 run above (`mok-notice.png`, `mok-notice-ok.png`). Not translated:
the text is English in every installer language.

#### Scenario: Notice shown
- **WHEN** an install with Secure Boot on finishes
- **THEN** a dialog with the MokManager steps covers the installer page
- **AND** pressing OK removes it and shows the Reboot button

#### Scenario: No notice without Secure Boot
- **WHEN** an install with Secure Boot off finishes
- **THEN** no dialog is shown

### Requirement: Boot path through enrollment
With Secure Boot on, the first boot after the install SHALL run kernel-default (the cert is
enrolled during that boot), and the next boot SHALL run kernel-cachyos.
Verified by: Build14.5 run above ("first boot: kernel-default", "second boot:
kernel-cachyos").

#### Scenario: Cert enrolled in MokManager
- **WHEN** the user enrolls the cert in MokManager at the first reboot
- **THEN** that boot runs kernel-default
- **AND** the following boot runs kernel-cachyos
