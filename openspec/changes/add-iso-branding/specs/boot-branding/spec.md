## ADDED Requirements

### Requirement: Installer boot menu
When the installer ISO boots with UEFI, its GRUB menu SHALL use the Varanus theme: the Varanus
background and wordmark, and every menu entry readable in the menu list. This SHALL work with
Secure Boot on and off. Text mode (the `t` key) SHALL still give a plain text menu.
Verified by: not yet (task 3.2: `ISO=... tests/installer/agama-vm-test.sh` with
`SECUREBOOT=1` and `SECUREBOOT=0`, menu screenshot checked by eye). BIOS boot of the ISO is not
tested: Varanus installs need UEFI.

#### Scenario: Menu shows
- **WHEN** a UEFI machine boots the installer ISO and GRUB shows its menu
- **THEN** the menu has the Varanus background and wordmark, and "Install Varanus KDE (x86_64)" is the highlighted entry

#### Scenario: Secure Boot on
- **WHEN** the ISO boots with Secure Boot on
- **THEN** the themed menu shows, the same as with Secure Boot off

#### Scenario: Text mode
- **WHEN** the user presses `t` at the menu
- **THEN** GRUB shows the same entries as a plain text menu on that console

### Requirement: Installer boot splash
When the installer ISO boots its default entry, the live system SHALL show the Varanus boot
splash from the initrd: the Varanus logo centered on navy with a spinner. From the splash until
the installer's screen appears there SHALL be no boot text; a black screen in between is
accepted (the installer's display session takes the screen before it has drawn anything,
which Plymouth can't cover; user choice 2026-12-20). The Failsafe entry SHALL boot without a splash, in text mode,
as before.
Verified by: not yet (task 3.2: splash frames in the same ISO test runs).

#### Scenario: Default entry
- **WHEN** the user boots "Install Varanus KDE (x86_64)"
- **THEN** the Varanus logo and spinner show, then at most a black screen until the installer appears, with no kernel or systemd messages

#### Scenario: Failsafe
- **WHEN** the user boots the Failsafe entry
- **THEN** the boot shows text messages and reaches the installer or a text console, with no splash
