# secureboot-enrollment Specification

## Purpose
After install, Varanus notices when Secure Boot is on and the kernel-cachyos certificate
isn't enrolled, tells the user, and gives them one command to fix it.

## Requirements

### Requirement: Unenrolled cert is detected
At boot, and after a package installs or changes a certificate in `/etc/uefi/certs`, the
system SHALL check whether each certificate there is enrolled, and SHALL flag only those
that aren't, with Secure Boot on.
Verified by: `tests/secureboot/vm-test.sh` (root locked, and `ROOT_PW=1`);
docs/research/secureboot.md "Results".

#### Scenario: Stock certificates
- **WHEN** only the certificates of stock Tumbleweed (shim, kernel-default) are present
- **THEN** nothing is flagged

#### Scenario: kernel-cachyos installed with root locked
- **WHEN** kernel-cachyos is installed and its cert can't be queued (root has no password)
- **THEN** the cert is flagged

### Requirement: Login notification
When a cert is flagged, the user SHALL get a critical desktop notification in their session
that tells them to run `sudo varanus-secureboot`.
Verified by: `tests/secureboot/vm-test.sh` (stub notification server). Not yet: a real
Plasma session on hardware.

#### Scenario: Flagged cert at login
- **WHEN** a user logs in to a graphical session while a cert is flagged
- **THEN** a critical notification names `sudo varanus-secureboot`

### Requirement: Helper queues the cert
`sudo varanus-secureboot` SHALL ask for a one-time password, queue every flagged cert, and
clear the flag. Run again, it SHALL report the cert as already queued. Run without root, it
SHALL refuse.
Verified by: `tests/secureboot/vm-test.sh`.

#### Scenario: Queue and enroll
- **WHEN** the user runs `sudo varanus-secureboot` and enrolls the cert in MokManager
- **THEN** the next boot runs kernel-cachyos and no cert is flagged

#### Scenario: Not root
- **WHEN** a user runs `varanus-secureboot` without sudo
- **THEN** it exits with an error saying it needs root
