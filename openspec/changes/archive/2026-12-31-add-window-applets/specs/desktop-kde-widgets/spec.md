# Spec Delta

## Purpose
The extra Plasma panel widgets the KDE edition installs beyond Plasma's own, and that each
one loads and works on the Plasma version Varanus ships.

## ADDED Requirements

### Requirement: Window Buttons widget
An installed KDE edition SHALL include the Window Buttons widget (`org.kde.windowbuttons`),
listed in "Add Widgets". On a panel it SHALL show close, maximize and minimize buttons that
act on the active window. Its settings SHALL list the installed window decorations and
color schemes to pick from.
Verified by: not yet (add-window-applets tasks).

#### Scenario: Buttons act on the active window
- **WHEN** a user adds Window Buttons to a panel and clicks its close button with Kate active
- **THEN** Kate's window closes, and the journal has no QML error from the widget

#### Scenario: Settings menus list choices
- **WHEN** the user opens the widget's settings
- **THEN** the decoration and color menus open and list the installed decorations (Klassy
  and Breeze on a default install) and color schemes, and a pick is applied to the buttons

### Requirement: Window Title widget
An installed KDE edition SHALL include the Window Title widget (`org.kde.windowtitle`),
listed in "Add Widgets". On a panel it SHALL show the active window's title or app name,
with its icon, and follow focus changes.
Verified by: not yet (add-window-applets tasks).

#### Scenario: Title follows the active window
- **WHEN** a user adds Window Title to a panel, then switches from Konsole to Dolphin
- **THEN** the widget shows Dolphin's title and icon, and the journal has no QML error from
  the widget

### Requirement: The default layout is unchanged
Installing the widgets SHALL NOT add them to the default top bar or dock. A new user's first
login SHALL show the same panels as before.
Verified by: not yet (add-window-applets tasks).

#### Scenario: First login
- **WHEN** a new user logs in for the first time on a KDE edition install
- **THEN** neither Window Buttons nor Window Title is on a panel

### Requirement: A removed widget stays removed
A user SHALL be able to remove either widget package. That removes the widget and the
`varanus-desktop-kde` meta-package and nothing else. Later updates SHALL NOT install it
again. A panel that held the removed widget keeps its other widgets.
Verified by: not yet (add-window-applets tasks).

#### Scenario: Remove Window Title
- **WHEN** the user runs `zypper rm plasma6-window-title-applet`
- **THEN** it and `varanus-desktop-kde` are removed, and every other default app stays

#### Scenario: Update after removal
- **WHEN** the user later runs `zypper dup`
- **THEN** the widget is not installed again
