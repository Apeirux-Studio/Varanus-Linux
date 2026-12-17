# web-browser Specification

## Purpose
The web browser the Varanus installer offers by default: Brave from Brave's own repo, checked
but optional, kept up to date with the system, opening links and working with the desktop, and
removable like any default.

## Requirements

### Requirement: The installer offers Brave, checked by default
The KDE edition's installer SHALL offer Brave as a choice in its software step, under
Internet, checked by default. If it stays checked, the install SHALL put `brave-browser` on the
target system from Brave's repo, with Secure Boot on or off. If the user unchecks it, the
install SHALL leave nothing of Brave's on the target: no package, no repo, no key. Either way
the installed system SHALL have no Varanus pattern installed. Brave's server SHALL NOT be
needed to install Varanus: if it can't be reached, an install with Brave checked SHALL finish
without Brave, keep Brave's repo, and tell the user how to install Brave later. On a CPU below
x86-64-v3 the installer refuses as before (spec `cpu-requirement`), so nothing is installed.
Verified by: `tests/installer/agama-vm-test.sh` from ISO Build15.3 with the published repos
(2026-12-17, docs/research/brave.md "Ship to OBS"): Secure Boot on 131 pass, `SECUREBOOT=0` 94
pass, `BRAVE=unreachable` 135 pass, 0 fail each; `BRAVE=off` 105 pass (task 4.1b). Software
step: task 3.5 screenshots (docs/research/installer-app-selection.md). Not yet: "Network set
up in the installer" (every VM run has a wired network at boot); "Brave's server down, Brave
unchecked" was not run: inferred from the profile having no Brave repo (checked in every run)
and the post script's unpicked path reading only local files.

#### Scenario: Default install
- **WHEN** the user installs from the KDE ISO with the defaults
- **THEN** `brave-browser` is installed, from Brave's repo

#### Scenario: Brave in the software step
- **WHEN** the user opens the installer's software step
- **THEN** Brave is listed under Internet, checked, with a short description

#### Scenario: User unchecks Brave
- **WHEN** the user unchecks Brave and installs
- **THEN** no Brave package is installed, the installed system has no `brave-browser` repo and no Brave key, and no browser is installed by Varanus

#### Scenario: No pattern left behind
- **WHEN** the install finishes, with Brave checked or not
- **THEN** no Varanus pattern package is installed, and `zypper packages --unneeded` doesn't list Brave

#### Scenario: Brave's server down, Brave unchecked
- **WHEN** Brave's server can't be reached and the user unchecks Brave and installs
- **THEN** the install runs and finishes as it does with the server up, with nothing of Brave's on the target

#### Scenario: Brave's server down, Brave checked
- **WHEN** Brave's server can't be reached and the user installs with Brave checked
- **THEN** the install finishes without `brave-browser`, the installer shows a notice that names `sudo zypper install brave-browser`, the target has Brave's repo and keys, and that command installs Brave once the server is back

#### Scenario: Secure Boot off
- **WHEN** the user installs with Secure Boot off
- **THEN** `brave-browser` is installed the same way

#### Scenario: Network set up in the installer
- **WHEN** the machine has no network at boot and the user connects (for example to Wi-Fi) in the installer
- **THEN** Brave's repo loads with no key error, and `brave-browser` is installed

#### Scenario: First login
- **WHEN** the installed user logs in for the first time after a default install
- **THEN** the dock pins Brave first, with Brave's icon

### Requirement: Brave updates with the system
When Brave was installed, the installed system SHALL keep Brave's repo, enabled and signature-checked, as Brave's own
`zypper addrepo` instructions create it: alias `brave-browser`, Brave's URL and key URL. Brave's
signing key SHALL be trusted from the install on, so refreshes and updates run with no key prompt.
Verified by: `tests/installer/agama-vm-test.sh` (repo file, key and `zypper -n refresh` checks,
Build15.3, 2026-12-17) and `tests/installer/vendor-post-test.sh` (Brave's own commands, and
`zypper dup` from an older Brave to the newest, 2026-12-17; docs/research/brave.md "Scenarios
added for the specs"). A real new Brave release after an install is not yet seen.

#### Scenario: Refresh without a prompt
- **WHEN** root runs `zypper -n refresh` on the installed system
- **THEN** Brave's repo refreshes with no key question and no error

#### Scenario: New Brave release
- **WHEN** Brave publishes a newer `brave-browser`
- **THEN** `zypper dup` or `zypper up` installs it from Brave's repo

#### Scenario: Brave's own instructions
- **WHEN** a user follows Brave's openSUSE instructions on an installed system
- **THEN** zypper reports that the `brave-browser` repo already exists, and `zypper install brave-browser` says it is installed

### Requirement: Brave opens links
For a user who hasn't picked a default browser, web links opened from other apps, KDE or GTK,
SHALL open in Brave. A browser the user picks SHALL win.
Verified by: `tests/installer/agama-vm-test.sh` (`look_brave`: `xdg-open` and `gio open` each
open Brave, Secure Boot on and off, task 4.2, 2026-12-17; docs/research/brave.md "Dock, links
and logout"). Not yet: "User's own default" (a browser picked in System Settings), which is
Plasma's own behavior; Varanus sets no default browser.

#### Scenario: Link from a KDE app
- **WHEN** a new user opens an `https://` link from a KDE app, such as Konsole, or with `xdg-open`
- **THEN** the link opens in Brave

#### Scenario: Link from a GTK app
- **WHEN** a new user opens an `https://` link through GLib, as GTK apps do (`gio open`)
- **THEN** the link opens in Brave

#### Scenario: User's own default
- **WHEN** the user installs another browser and sets it as default in System Settings
- **THEN** links open in that browser

### Requirement: Brave starts reliably
Brave SHALL start in a new user's Plasma session, also with software rendering as in a VM, and
SHALL start again after it was closed or the session ended, without a profile-lock error.
Verified by: `tests/installer/agama-vm-test.sh` (`look_brave`: dock start, close and start
again, logout and login with no "profile in use", no core dumps but the logout NOTE; software
rendering in the VM; task 4.2 and Build15.3, 2026-12-17; docs/research/brave.md "Dock, links and
logout"). On a real GPU: task 5.3, not yet.

#### Scenario: First start
- **WHEN** a new user opens Brave from the dock
- **THEN** a Brave window opens and Brave doesn't crash

#### Scenario: Start again
- **WHEN** the user closes Brave, or logs out and in again, and opens Brave
- **THEN** a Brave window opens with no "profile in use" error

### Requirement: Plasma integration reaches Brave
Plasma's browser integration SHALL work with Brave once the user adds the Plasma Integration
extension to Brave: Brave SHALL find Plasma's native messaging host with no setup by the user.
Verified by: by hand in the task 4.2 VM (task 4.3, 2026-12-17; docs/research/brave.md "Plasma
Integration and media controls"): extension 2.2.1 from the Chrome Web Store, a playing video
in Plasma's Media Player, pause from there pauses Brave.

#### Scenario: Extension added
- **WHEN** the user adds the Plasma Integration extension in Brave
- **THEN** the extension connects to Plasma, and a video playing in Brave shows in Plasma's media controls

### Requirement: Brave is removable
A user SHALL be able to remove Brave. Removing `brave-browser` SHALL NOT remove any Varanus
package or other default app, and later updates SHALL NOT install it again.
Verified by: `tests/varanus-desktop-kde/install-test.sh` (task 3.3, 2026-12-16: `zypper rm
brave-browser` removes only Brave; a dry-run `zypper dup` after that doesn't bring it back).

#### Scenario: Remove Brave
- **WHEN** root runs `zypper rm brave-browser`
- **THEN** only Brave's own packages are removed, and every Varanus package stays installed

#### Scenario: Update after removal
- **WHEN** root runs `zypper dup` after removing Brave
- **THEN** Brave is not installed again
