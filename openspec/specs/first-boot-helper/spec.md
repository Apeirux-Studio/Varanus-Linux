# first-boot-helper Specification

## Purpose
After install, Varanus offers the software it may not ship itself (media codecs, NVIDIA's
driver) and, when the installer's default time zone was kept, a time zone choice
(spec system-time-zone), in one small window that opens at login and in any desktop, and stops
asking once everything is set up or the user says no.

## Requirements

### Requirement: Opens at login while something is left to set up
When a user who may administer the system logs in to a graphical session, the helper SHALL open if
at least one of its offers applies to this system and isn't set up yet, unless that user turned it
off. It SHALL NOT open by itself for other users, nor once every offer that applies is set up.
Verified by: `tests/varanus-firstboot/vm-test.sh` (2026-12-22 and 2026-12-23;
docs/research/firstboot.md).

#### Scenario: First login of the installer's user
- **WHEN** the user created by the installer logs in for the first time and Packman isn't set up
- **THEN** the helper's window opens and lists the codecs offer

#### Scenario: Everything set up
- **WHEN** an admin user logs in and every offer that applies to this system is set up
- **THEN** the helper doesn't open

#### Scenario: Not an admin
- **WHEN** a user who may not administer the system logs in
- **THEN** the helper doesn't open by itself

### Requirement: The user can turn it off
The helper SHALL let the user stop it from opening at their login, and SHALL stay available
from the app menu after that.
Verified by: `tests/varanus-firstboot/vm-test.sh`, 33 pass on 2026-12-22 and with 0.1.3 on 2026-12-23
(installed system, Secure Boot on; "Show at
login" off writes `autostart=false`, no window at the next login, `kioclient exec` of the menu
entry opens it).

#### Scenario: Don't show again
- **WHEN** the user turns off "Show at login" and logs in again
- **THEN** the helper doesn't open, and the app menu still starts it

### Requirement: Changes need an admin's password
The helper SHALL change the system only after the system's admin authentication succeeds, and
SHALL change nothing when it is canceled or fails.
Verified by: `tests/varanus-firstboot/vm-test.sh`, 33 pass on 2026-12-22 and with 0.1.3 on 2026-12-23
(installed system, Secure Boot on; polkit
dialog canceled: same repos, keys and package vendors, offer still listed).

#### Scenario: Authentication canceled
- **WHEN** the user picks an offer and cancels the password prompt
- **THEN** no repo, key or package is added, and the offer is still listed

### Requirement: Progress and failures are shown
While it works, the helper SHALL show what it is doing. When a step fails (no network, a
server down, a solver problem), it SHALL say which offer failed and why, SHALL keep that offer
listed, and SHALL open again at the next login. If Packman lags a Tumbleweed library, it
SHALL name the library and say to try again later.
Verified by: `vm-test.sh` (2026-12-23, 2026-12-30), `root-test.sh` and `ui-test.py` (2026-12-30); research/firstboot.md.

#### Scenario: No network
- **WHEN** the user picks an offer while the system has no network
- **THEN** the helper says the offer failed because the server couldn't be reached, and offers it again at the next login

#### Scenario: Packman hasn't rebuilt for this Tumbleweed
- **WHEN** the user picks the codecs offer and a Packman codec build needs a shared library that no enabled repo provides
- **THEN** the helper says the codecs weren't set up, names the missing library, says Packman probably hasn't rebuilt its codecs for this Tumbleweed yet and to try again in a day or two, and offers it again at the next login

#### Scenario: Other dependency problem
- **WHEN** the codecs install stops on any other dependency problem
- **THEN** the helper says zypper found a dependency problem and that the log shows zypper's message
