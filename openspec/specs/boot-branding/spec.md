# boot-branding Specification

## Purpose
What the user sees from the boot menu to the login screen, on any desktop: a themed GRUB menu
and a Plymouth boot splash with the Varanus logo, including its password and shutdown screens.

## Requirements

### Requirement: Varanus boot splash
An installed system SHALL show a boot splash from the initrd until the login screen: the Varanus
logo centered on a navy background with a spinner below it, and no boot text. It SHALL show on
kernel-cachyos and on kernel-default, with Secure Boot on and off.
Verified by: `tests/installer/agama-vm-test.sh` from the published repos, 2026-12-20: splash frames
on every boot, kernel-default and kernel-cachyos with Secure Boot on, kernel-cachyos with it off
(docs/research/branding.md "VM tests from the published repos"). Esc:
`tests/branding/vm-plymouth.sh` (`PART=esc`), 2026-12-18 (docs/research/branding.md "Plymouth in a
VM"). Not yet on hardware (task 5.5).

#### Scenario: Normal boot
- **WHEN** the installed system boots with the default kernel command line
- **THEN** the screen shows the Varanus logo and a spinner, and no kernel or systemd messages, until the login screen appears

#### Scenario: Either kernel
- **WHEN** the system boots kernel-default, as with Secure Boot on before the certificate is enrolled
- **THEN** the same splash shows as on kernel-cachyos

#### Scenario: Escape shows the messages
- **WHEN** the user presses Esc during the splash
- **THEN** the boot messages show, and Esc again brings the splash back

### Requirement: Splash fits the screen
The splash logo SHALL be centered and SHALL keep its proportions on any screen size and aspect
ratio and SHALL not be cropped. It SHALL be drawn without scaling at a device scale of 1, up to
3840×2160. At a device scale of 2 it is drawn at its 1920×1080 size, upscaled.
Verified by: `tests/branding/vm-look-sizes.sh` at 1024×768, 1920×1080, 2560×1080 and 3840×2160, 72
pass, 2026-12-19, shots checked by eye (docs/research/branding.md "Look VM at four screen sizes");
scale 2 upscaling: `tests/branding/vm-plymouth-scale.sh` (docs/research/branding.md "Watermark
scaling in two-step"). Not yet on a real 4K screen (task 5.5).

#### Scenario: Ultrawide screen
- **WHEN** the system boots on a 21:9 screen
- **THEN** the logo is centered, not stretched, with navy on both sides

#### Scenario: 4K screen
- **WHEN** the system boots on a 3840×2160 screen at a device scale of 1
- **THEN** the logo's edges are as sharp as on a 1920×1080 screen, at the same size in pixels

### Requirement: Disk password at boot
When the root file system is encrypted (Agama's layout, with `/boot` inside it), GRUB SHALL ask
for the password once, before its menu, and that password SHALL unlock the disk for the whole
boot: the splash SHALL NOT ask again. A wrong password SHALL let the user try again.
Verified by: `ENCRYPT=1` in tests/installer/agama-vm-test.sh, 187 pass, 0 fail, 2026-12-20
(docs/research/branding.md "VM tests from the published repos").

#### Scenario: Encrypted root
- **WHEN** a system installed with an encrypted root file system boots
- **THEN** GRUB asks for the password before the Varanus boot menu, and after the correct password the menu and the splash follow with no password field, and the boot continues to the login screen

#### Scenario: Wrong password
- **WHEN** the user types a wrong password at GRUB's prompt
- **THEN** GRUB asks again

### Requirement: Shutdown and update screens
The splash SHALL show the Varanus logo during shutdown and reboot, and during an offline update
that runs at boot.
Verified by: `reboot_installed` in `tests/installer/boot-check.sh` (splash frames during `systemctl
reboot`), in `agama-vm-test.sh` 2026-12-20 and `vm-look-sizes.sh` 2026-12-19. The offline update
screen: not yet (no offline update was run).

#### Scenario: Reboot
- **WHEN** the user reboots from the desktop
- **THEN** the Varanus logo shows until the firmware takes over

### Requirement: No splash where it can't draw
On a GPU with no graphics driver loaded in the initrd, such as the NVIDIA driver before it
starts, the boot SHALL NOT stop or wait for the splash. It SHALL show the splash once a driver
is up, or plain text boot messages.
Verified by: no display device, by hand in the look VM 2026-12-20: `graphical.target` with no added
delay (docs/research/branding.md "More boot and look checks in the look VM"). NVIDIA: not yet
(hardware, task 5.5).

#### Scenario: No display
- **WHEN** the system boots with no display device
- **THEN** it reaches the login prompt or `graphical.target` with no added delay

#### Scenario: NVIDIA driver
- **WHEN** a system with `varanus-nvidia` boots
- **THEN** it reaches the login screen, with or without the splash

### Requirement: Varanus boot menu
On an installed system with GRUB, the boot menu SHALL use the Varanus theme: the Varanus
background and wordmark and a menu list that shows every entry of the flat layout, scrolling
when the entries don't fit. The saved kernel SHALL stay highlighted. This SHALL work with Secure
Boot on and off.
Verified by: `boot_check` (`tests/installer/boot-check.sh`) in `agama-vm-test.sh` 2026-12-20, Secure
Boot on and off, and in `vm-look-sizes.sh` at four sizes; scrolling with 23 entries by hand in the
look VM 2026-12-20 (docs/research/branding.md "More boot and look checks in the look VM"). Other
bootloaders: only that `grub2-branding-varanus` stays out with `grub2-x86_64-efi-bls`
(docs/research/branding.md "Package install test"); not yet booted.

#### Scenario: Menu shows
- **WHEN** the installed system starts and GRUB shows its menu
- **THEN** the menu has the Varanus background and wordmark, and every entry is readable

#### Scenario: Many kernels
- **WHEN** more kernel entries exist than fit on the screen
- **THEN** the list scrolls and the highlighted entry stays visible

#### Scenario: Secure Boot on
- **WHEN** the system boots with Secure Boot on
- **THEN** the themed menu shows, the same as with Secure Boot off

#### Scenario: Other bootloaders
- **WHEN** the system uses systemd-boot or grub2-bls
- **THEN** the menu works as before, without a theme, and the boot splash still shows

### Requirement: The admin's choice wins
The Varanus GRUB theme and splash theme SHALL be defaults. A theme an administrator picks SHALL
stay across package updates.
Verified by: `tests/varanus-branding/install-test.sh` in a container, 81 pass
(docs/research/branding.md "Package install test"); own splash, GRUB and login theme across a
`zypper dup` and a reboot, by hand in the look VM 2026-12-20 (docs/research/branding.md "Admin's and
user's choices across an update"); removal by hand in the look VM (docs/research/branding.md "More
boot and look checks in the look VM").

#### Scenario: Own splash theme
- **WHEN** an administrator runs `plymouth-set-default-theme -R spinner` and later updates the system
- **THEN** the system keeps booting with the spinner theme

#### Scenario: Own GRUB theme
- **WHEN** an administrator sets `GRUB_THEME` to another theme in `/etc/default/grub` and later updates the system
- **THEN** `GRUB_THEME` still names their theme

#### Scenario: Replacing Tumbleweed's GRUB theme
- **WHEN** the Varanus GRUB branding replaces Tumbleweed's on a system whose `GRUB_THEME` names Tumbleweed's theme
- **THEN** `GRUB_THEME` names the Varanus theme

#### Scenario: Removed branding
- **WHEN** an administrator removes the GRUB branding package
- **THEN** GRUB shows its plain menu and the system still boots

### Requirement: Installer boot menu
When the installer ISO boots with UEFI, its GRUB menu SHALL use the Varanus theme: the Varanus
background and wordmark, and every menu entry readable in the menu list. This SHALL work with
Secure Boot on and off. Text mode (the `t` key) SHALL still give a plain text menu.
Verified by: `tests/branding/vm-iso-look.sh` on ISO Build6.1 with Secure Boot on and off
(themed menu, plain menu after `t`, shots checked by eye; docs/research/installer.md "ISO boot
look", 2026-12-20). Real hardware: not yet (no USB boot on a real machine; user OK
2026-12-20). BIOS boot of the ISO is not tested: Varanus installs need UEFI.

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
the installer's screen appears there SHALL be no boot text; a blank screen in between is
accepted, black and then the installer's plain gray background (the installer's display
session takes the screen before it has drawn anything, which Plymouth can't cover; user
choices 2026-12-20). The Failsafe entry SHALL boot without a splash, in text mode, as before.
Verified by: `tests/branding/vm-iso-look.sh` on ISO Build6.1 with Secure Boot on and off: splash
frames, 0 text frames from the splash to the installer, Failsafe in text with no splash, shots
checked by eye (docs/research/installer.md "ISO boot look", 2026-12-20). Real hardware: not
yet (no USB boot on a real machine; user OK 2026-12-20).

#### Scenario: Default entry
- **WHEN** the user boots "Install Varanus KDE (x86_64)"
- **THEN** the Varanus logo and spinner show, then at most a blank screen (black, then plain gray) until the installer appears, with no kernel or systemd messages

#### Scenario: Failsafe
- **WHEN** the user boots the Failsafe entry
- **THEN** the boot shows text messages and reaches the installer or a text console, with no splash
