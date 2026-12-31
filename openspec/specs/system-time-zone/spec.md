# system-time-zone Specification

## Purpose

The installed system's time zone is the one the user meant. When the installer's default was
kept, Varanus asks at the first login, and it looks the zone up from the network only when
the user asks it to.

## Requirements

### Requirement: A zone kept from the installer's default is asked about at login
When the user didn't pick a time zone in the installer, the first-login helper SHALL offer to
set the time zone. The offer SHALL show the current zone. It SHALL NOT appear when the user
picked a zone in the installer, even the same zone as the default. This holds with Secure Boot
on and off, and on every CPU target and desktop.
Verified by: `post-timezone-test.sh`, `agama-vm-test.sh` (stock ISO twice, published ISO Build7.6), `vm-test.sh`, 2026-12-30; installer.md "Time zone".

#### Scenario: Default kept
- **WHEN** the user installs without opening the installer's time zone setting and logs in for the first time
- **THEN** the helper opens and lists the time zone offer with the current zone, `Europe/Berlin`

#### Scenario: Zone picked in the installer
- **WHEN** the user picks a time zone in the installer, and every other offer is set up or doesn't apply
- **THEN** the helper doesn't open at the first login, and its window lists no time zone offer

#### Scenario: Picked the default itself
- **WHEN** the user picks `Europe/Berlin` in the installer
- **THEN** the time zone offer isn't shown

### Requirement: Setting a zone changes the system's zone
When the user picks a zone and sets it, the system's time zone SHALL become that zone at once,
after the admin authentication succeeds. The offer SHALL then be gone for every user. Only
zones the system knows SHALL be accepted. A canceled or failed authentication SHALL change
nothing and keep the offer.
Verified by: `tests/varanus-firstboot/root-test.sh`, `ui-test.py`, `vm-test.sh`, 2026-12-30; firstboot.md "Time zone offer".

#### Scenario: Zone set
- **WHEN** the user picks `America/Chicago` and sets it, and the authentication succeeds
- **THEN** the system's time zone is `America/Chicago`, the desktop clock shows Chicago's time, and the offer doesn't come back at the next login

#### Scenario: Authentication canceled
- **WHEN** the user sets a zone and cancels the password prompt
- **THEN** the time zone is unchanged and the offer is still listed

#### Scenario: Unknown zone
- **WHEN** the helper's root side is asked to set a zone the system doesn't list
- **THEN** it refuses, changes nothing, and the offer stays

### Requirement: Keeping the zone ends the offer
When the user keeps the current zone, the zone SHALL stay as it is and the offer SHALL be gone
for every user, after the admin authentication succeeds.
Verified by: `tests/varanus-firstboot/root-test.sh`, `ui-test.py`, 2026-12-30; firstboot.md "Time zone offer" (not pressed in the VM).

#### Scenario: Keep
- **WHEN** the user clicks Keep and the authentication succeeds
- **THEN** the zone is unchanged, and no admin user is offered a time zone at later logins

### Requirement: A zone changed elsewhere ends the offer
When the system's time zone was changed by any other means after the install, the offer SHALL
NOT be shown.
Verified by: `tests/varanus-firstboot/state-test.py`, `vm-test.sh` (`timedatectl`), 2026-12-30; firstboot.md "Time zone offer".

#### Scenario: Changed in the desktop's settings
- **WHEN** the user changes the time zone in the desktop's settings or with `timedatectl`, then logs in again
- **THEN** the time zone offer isn't shown

### Requirement: Detect asks the network only when clicked
The offer SHALL look up the user's location only when the user clicks Detect. It SHALL name the
server it asks before the click. It SHALL send nothing but the request itself. The lookup
SHALL preselect a zone of the user's country and SHALL NOT set it. Without the click, Varanus
SHALL make no location lookup for the time zone.
Verified by: `tests/varanus-firstboot/ui-test.py`, `vm-test.sh`, 2026-12-30; firstboot.md "Time zone offer".

#### Scenario: Country with one zone
- **WHEN** the user clicks Detect from Denmark
- **THEN** `Europe/Copenhagen` is selected, and the zone is unchanged until the user sets it

#### Scenario: Country with several zones
- **WHEN** the user clicks Detect from the United States
- **THEN** the list shows only the United States' zones with their area labels, `America/New_York` ("Eastern (most areas)") is selected, and the user can pick another before setting it

#### Scenario: Never clicked
- **WHEN** the offer is shown and the user doesn't click Detect
- **THEN** no request goes to the lookup server

### Requirement: A failed lookup is shown and changes nothing
When the lookup fails, the offer SHALL say so and why, SHALL leave the selection and the zone
as they were, and SHALL let the user pick a zone by hand.
Verified by: `tests/varanus-firstboot/ui-test.py`, 2026-12-30; firstboot.md "Time zone offer".

#### Scenario: No network
- **WHEN** the user clicks Detect while the system is offline
- **THEN** the offer says the server couldn't be reached, the zone is unchanged, and the list can still be searched and used

#### Scenario: Unknown country
- **WHEN** the server answers with no country, or one tzdata has no zone for
- **THEN** the offer says the location is unknown and the selection is unchanged
