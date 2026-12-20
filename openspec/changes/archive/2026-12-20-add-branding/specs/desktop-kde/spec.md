# Spec Delta

## MODIFIED Requirements

### Requirement: Graphical login into Plasma
An installed KDE edition SHALL boot to the SDDM login screen and SHALL start a Plasma
Wayland session for a user who logs in there. This SHALL work on kernel-cachyos and on
kernel-default, so it works with Secure Boot on before the certificate is enrolled. The login
screen SHALL show the password field, with no on-screen keyboard over it.
Verified by: `tests/installer/agama-vm-test.sh` (ISO Build15.2, 2026-12-14: login, Wayland session
and theme on both kernels with Secure Boot on, and on kernel-cachyos with it off; VM with standard
VGA). The password field: seen in the screenshots. The Varanus login theme: `desktop_check` in the
same test from the published repos, 2026-12-20 (docs/research/branding.md "VM tests from the
published repos"). Own login theme across an update: by hand in the look VM 2026-12-20
(docs/research/branding.md "Admin's and user's choices across an update"). Not yet on hardware.

#### Scenario: First boot
- **WHEN** the installed system boots for the first time
- **THEN** `graphical.target` is the default target and the SDDM login screen shows, in the Varanus login theme: KDE's Breeze login form on the Varanus background
- **AND** the password field of the first user is visible and has the focus

#### Scenario: Login
- **WHEN** the first user logs in at the SDDM screen with their password
- **THEN** a Plasma Wayland session starts for that user (`plasmashell` runs, the session type is `wayland`)

#### Scenario: Without a hardware GPU driver
- **WHEN** no Mesa hardware driver matches the GPU, as in a VM with standard VGA
- **THEN** Plasma still starts, rendered in software

#### Scenario: Either kernel
- **WHEN** the system boots kernel-default instead of kernel-cachyos
- **THEN** the login and the Plasma session work the same way

#### Scenario: Own login theme
- **WHEN** an administrator picks another login screen theme in System Settings and reboots
- **THEN** SDDM shows their theme, also after a later update
