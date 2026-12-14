# Spec Delta

## Purpose

The KDE edition has its own look and layout out of the box: the Varanus theme, a top bar with
floating pills and a bottom dock. They are defaults that give way to what the user picks.

## ADDED Requirements

### Requirement: Varanus theme by default
A user who hasn't picked a global theme SHALL get the Varanus theme: Klassy for apps and title
bars, the Varanus colors, the Varanus panel theme and the BeautyLine icons.
Verified by: not yet (container and VM tests, tasks 4 and 5).

#### Scenario: First login
- **WHEN** a new user logs in for the first time
- **THEN** Plasma shows the Varanus theme, with no dialog and no second login needed

#### Scenario: Either kernel
- **WHEN** the system boots kernel-default, as with Secure Boot on before the certificate is enrolled
- **THEN** the look is the same as on kernel-cachyos

#### Scenario: Without a hardware GPU driver
- **WHEN** Plasma is rendered in software, as in a VM with standard VGA
- **THEN** both bars and the theme still show, and `plasmashell` and `kwin_wayland` don't crash

#### Scenario: Flatpak app
- **WHEN** the user runs a Qt app from Flathub, whose runtime has no Klassy
- **THEN** the app starts in a style from its own runtime

### Requirement: Top bar
A new user's desktop SHALL have a bar at the top screen edge, made of floating pills: the app
launcher on the left, the clock in the center, and on the right the system monitor pill and the
system tray. It SHALL NOT have a virtual desktop switcher.
Verified by: not yet (VM test, task 5).

#### Scenario: Layout
- **WHEN** a new user logs in for the first time
- **THEN** the top bar shows the launcher, clock, system monitor and tray in that order, each on its own pill
- **AND** the clock is in the center of the screen

#### Scenario: Maximized window
- **WHEN** the user maximizes a window
- **THEN** the top bar stays visible above it

### Requirement: System monitor pill
The top bar SHALL show the current CPU, GPU and memory use next to the system tray.
Verified by: not yet (CPU and memory in the VM, task 5; GPU on hardware, task 6).

#### Scenario: GPU that reports its use
- **WHEN** the GPU driver reports its load to Plasma's system monitor
- **THEN** the pill shows CPU, GPU and memory use

#### Scenario: GPU that doesn't report its use
- **WHEN** the GPU driver reports no load, as in a VM
- **THEN** the pill still shows CPU and memory use

### Requirement: Bottom dock
A new user's desktop SHALL have a centered dock at the bottom screen edge with pinned apps and
open apps. The dock SHALL slide away when a window touches it, and SHALL come back when the
pointer reaches the bottom screen edge.
Verified by: not yet (VM test, task 5).

#### Scenario: Window over the dock
- **WHEN** the user maximizes a window
- **THEN** the dock hides and the window reaches the bottom screen edge

#### Scenario: Bring it back
- **WHEN** the dock is hidden and the pointer touches the bottom screen edge
- **THEN** the dock slides in over the window

### Requirement: Pinned apps
The dock SHALL pin Brave, Steam, Lutris, Discord, Konsole and Dolphin, in that order from left to
right. It SHALL pin only those that are installed when the user logs in for the first time.
Verified by: not yet (VM test, task 5).

#### Scenario: App not installed
- **WHEN** Brave and Discord aren't installed at a user's first login
- **THEN** the dock pins Steam, Lutris, Konsole and Dolphin, with no blank or broken icon

#### Scenario: All installed
- **WHEN** all six apps are installed at a user's first login
- **THEN** the dock pins all six in the order above

### Requirement: Readable text
Text in the Varanus colors SHALL have a contrast of at least 4.5:1 against its background, in
apps, title bars and panels, and inactive text and selected text too. Disabled controls are exempt.
Verified by: not yet (contrast test, task 3.1).

#### Scenario: Color pairs
- **WHEN** the contrast of every text and background pair in the Varanus color scheme is computed
- **THEN** each pair reaches at least 4.5:1

### Requirement: The user's choices win
The look is a default. A theme, color, icon or panel change a user makes SHALL stay, across logins
and package updates.
Verified by: not yet (VM test, task 5).

#### Scenario: Another global theme
- **WHEN** the user picks Breeze Dark in System Settings and logs in again
- **THEN** Breeze Dark is still in use

#### Scenario: Changed panels
- **WHEN** the user removes a widget or a pin, and a later update changes the Varanus layout
- **THEN** the user's panels stay as they were

#### Scenario: User from before this change
- **WHEN** a user who already has panels gets the look through an update
- **THEN** their panels stay as they were

#### Scenario: Back to Varanus
- **WHEN** the user picks Varanus in System Settings, with its desktop layout
- **THEN** the Varanus theme, top bar and dock are back

### Requirement: A removed theme part doesn't break the desktop
A user SHALL be able to remove a part of the look. That SHALL remove the look's defaults and
`varanus-desktop-kde`, and no default app. The next login SHALL still start a usable Plasma session.
Verified by: not yet (container and VM tests, tasks 4 and 5).

#### Scenario: Remove Klassy
- **WHEN** the user runs `zypper rm klassy` and logs in again
- **THEN** Plasma starts with Breeze title bars and app style, and every default app is still installed

#### Scenario: Remove a default app
- **WHEN** the user runs `zypper rm kate`
- **THEN** the look stays as it was
