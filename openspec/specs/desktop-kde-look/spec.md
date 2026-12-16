# desktop-kde-look Specification

## Purpose
The KDE edition has its own look and layout out of the box: the Varanus theme, a top bar with
floating pills and a bottom dock. They are defaults that give way to what the user picks.

## Requirements

### Requirement: Varanus theme by default
A user who hasn't picked a global theme SHALL get the Varanus theme: Klassy for apps and title
bars, the Varanus colors, the Varanus panel theme and the BeautyLine icons.
Verified by: `tests/varanus-desktop-kde/install-test.sh` (container, the files and every name in
the theme's defaults on disk); `tests/installer/agama-vm-test.sh` with `look-check.sh` (VM, first
login of the installed user on kernel-default and kernel-cachyos with Secure Boot on, kernel-cachyos
with it off, standard VGA, no core dumps; from the published repos 2026-12-16, 100 pass);
Flatpak app by hand (docs/research/desktop-look.md "Scenarios by hand").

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
A new user's desktop SHALL have a bar along the top screen edge, made of pills: the app launcher
and the open apps on the left, the clock in the center, and on the right the system monitor pill
and the system tray. Each SHALL be on its own pill, and the launcher's icon SHALL be no larger
than the tray icons. It SHALL NOT have a virtual desktop switcher.
Verified by: `look-check.sh` in `tests/installer/agama-vm-test.sh` (widget order, five pills at the
top edge, the clock's pill within 3 px of center, a maximized window below the top bar);
docs/research/desktop-look.md "VM test of the look". Not yet: a click on an open app's icon
bringing its window to the front (seen only that Konsole's icon shows in the pill).

#### Scenario: Layout
- **WHEN** a new user logs in for the first time
- **THEN** the top bar shows the launcher, open apps, clock, system monitor and tray in that order, each on its own pill
- **AND** the clock is in the center of the screen

#### Scenario: Open apps
- **WHEN** the user opens an app
- **THEN** its icon shows in the open-apps pill, and a click on it brings the window to the front

#### Scenario: Maximized window
- **WHEN** the user maximizes a window
- **THEN** the top bar stays visible above it

### Requirement: System monitor pill
The top bar SHALL show the current CPU, GPU and memory use next to the system tray.
Verified by: `look-check.sh` (the widget is in the top bar) and the VM screenshots (CPU and
memory shown with no GPU load reported); docs/research/desktop-look.md "VM test of the look".
Not yet (needs hardware, task 6.2): a GPU that reports its load, and whether a hybrid laptop's
second GPU still sleeps with the pill on.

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
Verified by: `look-check.sh` (a maximized Konsole reaches the bottom edge; the dock's box has 1
color when hidden and over 1000 after the pointer slides along the bottom edge);
docs/research/desktop-look.md "VM test of the look".

#### Scenario: Window over the dock
- **WHEN** the user maximizes a window
- **THEN** the dock hides and the window reaches the bottom screen edge

#### Scenario: Bring it back
- **WHEN** the dock is hidden and the pointer touches the bottom screen edge
- **THEN** the dock slides in over the window

### Requirement: Pinned apps
The dock SHALL pin Brave, Steam, Lutris, Discord, Konsole and Dolphin, in that order from left to
right. It SHALL pin only those that are installed when the user logs in for the first time.
Verified by: `look-check.sh` (Brave and Discord not installed: pins Steam, Lutris, Konsole,
Dolphin); all six by hand with stub `.desktop` files (docs/research/desktop-look.md "Scenarios by
hand").

#### Scenario: App not installed
- **WHEN** Brave and Discord aren't installed at a user's first login
- **THEN** the dock pins Steam, Lutris, Konsole and Dolphin, with no blank or broken icon

#### Scenario: All installed
- **WHEN** all six apps are installed at a user's first login
- **THEN** the dock pins all six in the order above

### Requirement: Plain desktop
A new user's desktop SHALL show the wallpaper with no icons, also when `~/Desktop` has files. A
right click on it SHALL still open the desktop menu.
Verified by: `look-check.sh` (the desktop is `org.kde.desktopcontainment`); the right-click menu
seen by hand with a new user, 2026-12-15. Not yet: a new user whose `~/Desktop` already has files.

#### Scenario: First login
- **WHEN** a new user logs in for the first time
- **THEN** the desktop shows no icons, and a right click opens the desktop menu

### Requirement: Konsole in the Varanus colors
Konsole SHALL start with the Varanus profile and its Varanus color scheme for a user who hasn't
picked a default profile. A user's own default profile SHALL win. The look SHALL NOT require Konsole.
Verified by: `look-check.sh` (Konsole runs the Varanus profile); `install-test.sh` (the look
doesn't require Konsole). Not yet: a user's own default profile winning.

#### Scenario: New user
- **WHEN** a user who hasn't set a default profile opens Konsole
- **THEN** it uses the Varanus colors

#### Scenario: Own default profile
- **WHEN** the user sets another default profile in Konsole and opens a new window
- **THEN** Konsole uses that profile

### Requirement: Readable text
Text in the Varanus colors SHALL have a contrast of at least 4.5:1 against its background, in
apps, title bars and panels, and inactive text and selected text too. Disabled controls are exempt.
In Konsole, the foreground and the normal and intense colors SHALL reach 4.5:1 on the background,
except black, which is meant as a background; faint colors are dim on purpose and exempt.
Verified by: `python3 -I tests/varanus-desktop-kde/contrast-test.py` (130 pairs in
`Varanus.colors`, lowest 4.74:1; 17 in `Varanus.colorscheme`, lowest 4.83:1).

#### Scenario: Color pairs
- **WHEN** the contrast of every text and background pair in the Varanus color scheme is computed
- **THEN** each pair reaches at least 4.5:1

### Requirement: The user's choices win
The look is a default. A theme, color, icon or panel change a user makes SHALL stay, across logins
and package updates.
Verified by: by hand in the look VM, all four scenarios (docs/research/desktop-look.md "Scenarios
by hand").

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

### Requirement: A removed theme part doesn't break the desktop
A user SHALL be able to remove a part of the look. Removing Klassy SHALL remove only
`varanus-desktop-kde`: the rest of the look stays, and only the app style and title bars fall
back to Breeze. Removing another part (Panel Colorizer, BeautyLine, the panel theme) SHALL remove
the look's defaults and `varanus-desktop-kde`. Neither SHALL remove a default app, and the next
login SHALL still start a usable Plasma session.
Verified by: `install-test.sh` (what `zypper rm` of Klassy, BeautyLine and Kate removes, and that
the look stays after Kate); Remove Klassy with a new login by hand (docs/research/desktop-look.md
"Scenarios by hand"). Not yet: a login after removing BeautyLine, Panel Colorizer or the panel theme.

#### Scenario: Remove Klassy
- **WHEN** the user runs `zypper rm klassy` and logs in again
- **THEN** Plasma starts with Breeze title bars and app style, and the Varanus colors, icons, panel theme, bars and Konsole colors
- **AND** every default app is still installed

#### Scenario: Remove another part
- **WHEN** the user runs `zypper rm beautyline-icon-theme` and logs in again
- **THEN** Plasma starts with Breeze, and every default app is still installed

#### Scenario: Remove a default app
- **WHEN** the user runs `zypper rm kate`
- **THEN** the look stays as it was
