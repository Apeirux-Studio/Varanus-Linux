# Spec Delta

## ADDED Requirements

### Requirement: Varanus wallpaper
A new user's desktop SHALL show the Varanus wallpaper: the Varanus logo, wordmark and tagline on
the swoosh and hexagon background. It SHALL fill the screen without stretching the logo, at
16:9, 16:10, 21:9 and 4:3, up to 3840×2160. The wallpaper picker SHALL list it as "Varanus".
Verified by: `look_branding` (`tests/installer/look-check.sh`) in `agama-vm-test.sh` 2026-12-20 and
in `tests/branding/vm-look-sizes.sh` at 4:3, 16:9, 21:9 and 3840×2160, shots checked by eye
(docs/research/branding.md "Look VM at four screen sizes"); the picker by hand
(docs/research/branding.md "More boot and look checks in the look VM"). 16:10: the look VM's
1280×800 (task 5.4 shots). Not yet on a real 4K screen (task 5.5).

#### Scenario: First login
- **WHEN** a new user logs in for the first time
- **THEN** the desktop shows the Varanus wallpaper

#### Scenario: Ultrawide screen
- **WHEN** the screen is 21:9
- **THEN** the logo is centered and not stretched, and the background fills the screen

### Requirement: Varanus lock screen
The Plasma lock screen SHALL show the Varanus background (swooshes and hexagons, no logo
behind the password field) for a user who hasn't picked a lock screen wallpaper.
Verified by: `look_branding` (lock, screenshot, unlock) in `agama-vm-test.sh` 2026-12-20 and
`vm-look-sizes.sh` at four sizes (docs/research/branding.md "Look VM at four screen sizes").

#### Scenario: Lock
- **WHEN** a new user locks the screen
- **THEN** the lock screen shows the Varanus background with the clock and password field readable on it

### Requirement: Varanus login splash
Between login and the desktop, Plasma SHALL show the Varanus logo with a spinner on the navy
background, in place of Breeze's splash.
Verified by: `look_login` (Plasma splash frames) and `look_spinner`
(`tests/installer/look-check.sh`) in `agama-vm-test.sh` 2026-12-20 and `vm-look-sizes.sh`
(docs/research/branding.md "Look VM at four screen sizes").

#### Scenario: Login
- **WHEN** a user logs in at the login screen
- **THEN** the Varanus logo and spinner show until the desktop is ready

### Requirement: Varanus logo in the launcher and About page
The app launcher button SHALL show the simplified Varanus mark, no larger than the tray icons.
System Settings > About this System SHALL show the Varanus logo and link to the Varanus website.
Verified by: `look_branding` (launcher icon and SVG, About shot) in `agama-vm-test.sh` 2026-12-20
and `vm-look-sizes.sh`; the website link in the About shot (docs/research/branding.md "More boot and
look checks in the look VM").

#### Scenario: Launcher button
- **WHEN** a new user logs in for the first time
- **THEN** the launcher pill shows the Varanus mark, readable at the panel's size

#### Scenario: About page
- **WHEN** the user opens System Settings > About this System
- **THEN** the page shows the Varanus logo and a link to the Varanus website

## MODIFIED Requirements

### Requirement: The user's choices win
The look is a default. A theme, color, icon or panel change a user makes SHALL stay, across logins
and package updates.
Verified by: by hand in the look VM, the first four scenarios (docs/research/desktop-look.md
"Scenarios by hand"); own wallpaper and splash (Breeze and None, picked in System Settings) across a
`zypper dup`, 2026-12-20 (docs/research/branding.md "Admin's and user's choices across an update").

#### Scenario: Another global theme
- **WHEN** the user picks Breeze Dark in System Settings and logs in again
- **THEN** Breeze Dark is still in use

#### Scenario: Changed panels
- **WHEN** the user removes a widget or a pin, and a later update changes the Varanus layout
- **THEN** the user's panels stay as they were

#### Scenario: User from before this change
- **WHEN** a user who already has panels gets the look through an update
- **THEN** their panels and desktop stay as they were

#### Scenario: Back to Varanus
- **WHEN** the user picks Varanus in System Settings, with its desktop layout
- **THEN** the Varanus theme, top bar and dock are back

#### Scenario: Own wallpaper
- **WHEN** the user picks another wallpaper and a later update changes the Varanus wallpaper
- **THEN** the user's wallpaper stays

#### Scenario: Own splash
- **WHEN** the user picks Breeze or "None" as the splash screen and logs in again
- **THEN** their pick is used
