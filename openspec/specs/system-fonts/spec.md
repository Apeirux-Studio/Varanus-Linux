# system-fonts Specification

## Purpose
Which writing systems a Varanus install can show and how its text is rendered by default, the
same on every desktop edition and whatever language the system was installed in.

## Requirements

### Requirement: Major scripts display on every install
A Varanus system with a graphical stack SHALL have a font for Latin, Greek, Cyrillic, Chinese
(Simplified and Traditional), Japanese, Korean, Arabic, Hebrew, Armenian, Georgian, Devanagari,
Bengali, Gurmukhi, Gujarati, Oriya, Tamil, Telugu, Kannada, Malayalam, Sinhala, Thai, Lao, Khmer,
Myanmar and Ethiopic, whatever language it was installed in. Chinese, Japanese and Korean text
SHALL use its own region's glyph forms when the text is tagged with its language.
Verified by: `tests/varanus-base/install-test.sh` (every font installed, `fc-list :lang=XX`
for each script, `lang=ja` and `lang=zh-cn` pick JP and SC) and `tests/installer/agama-vm-test.sh`
(the same in a full install, Brave on `tests/fonts/scripts.html`, no boxes by eye);
docs/research/fonts.md "Package install test" and "VM install". Minimal install: the PipeWire
chain in "Who brings `fonts-config` and `fontconfig`". Upgrade from an older Varanus: not yet
(follows from the Requires; no `zypper dup` from 0.6.5 was run).

#### Scenario: English install
- **WHEN** a user installs Varanus in English and opens a page with Chinese, Japanese, Korean, Arabic, Hindi and Thai text in Brave
- **THEN** every script shows as text, with no boxes

#### Scenario: Language-tagged CJK text
- **WHEN** a page tags one Han character as `lang="ja"` and the same one as `lang="zh-CN"`
- **THEN** fontconfig picks Noto Sans CJK JP for the first and Noto Sans CJK SC for the second

#### Scenario: Upgrade from an older Varanus
- **WHEN** a system installed before this change runs `zypper dup`
- **THEN** it gets the same fonts as a new install

#### Scenario: Minimal install
- **WHEN** a system has `varanus-base` and no desktop
- **THEN** it still has these fonts, because `varanus-base` brings fontconfig through PipeWire

### Requirement: Grayscale antialiasing by default
Text SHALL be antialiased in grayscale, not with RGB subpixels, for a user who hasn't picked
a subpixel setting, on every desktop edition. Hinting and the other rendering settings SHALL
stay Tumbleweed's. On Plasma, apps that run only on X11 (under XWayland) and take their
settings from X resources get Plasma's own default, RGB: Varanus leaves it, so a choice in
Plasma's Fonts settings keeps working for them
(`openspec/changes/archive/2026-12-18-add-fonts/design.md` D3).
Verified by: `tests/varanus-base/install-test.sh` and `tests/installer/agama-vm-test.sh`
(`fc-match` rgba none and slight hinting, Brave 0 colored edge pixels); the X11-only, Qt, GTK3
and Steam cases by hand in a VM (docs/research/fonts.md "X11 apps and Plasma's Fonts settings").
Japanese install: `fc-match :lang=ja` in `tests/fonts/grayscale-test.sh`, not an install in
Japanese. On a real screen: not yet (hardware, task 4.3; user, 2026-12-18).

#### Scenario: New user
- **WHEN** a new user logs in and fontconfig resolves `sans-serif`
- **THEN** the result has `rgba` none and Tumbleweed's slight hinting

#### Scenario: X11-only app on Plasma
- **WHEN** a user who hasn't picked a subpixel setting starts a GTK3 app forced to X11 in a Plasma session
- **THEN** it renders with RGB subpixels, Plasma's default; the same app on Wayland, Qt apps, Brave and Steam render grayscale

#### Scenario: Japanese install
- **WHEN** the system was installed in Japanese
- **THEN** text is still grayscale, and CJK fonts keep Tumbleweed's CJK hinting

### Requirement: The user's and admin's rendering choices win
A subpixel or antialiasing choice the user makes in the desktop's font settings, or writes to
their own fontconfig file, SHALL apply over the Varanus default. So SHALL a choice an admin
writes to `/etc/fonts/local.conf`. Package updates SHALL NOT undo either.
Verified by: `tests/fonts/grayscale-test.sh` (`/etc/fonts/local.conf` and the user's
`fonts.conf` win), the VM test's rgb control in Brave, and Plasma's Fonts page by hand in a VM
(Konsole and Brave turn RGB; docs/research/fonts.md "X11 apps and Plasma's Fonts settings").
Update after a choice: not yet (no package owns those files; no `zypper dup` was run after one).

#### Scenario: User picks RGB in Plasma
- **WHEN** the user sets sub-pixel rendering to RGB in Plasma's Fonts settings and restarts an app
- **THEN** a restarted Qt app or Brave renders text with RGB subpixels; GTK3 apps on Wayland stay grayscale (GTK's own behavior) and Steam stays grayscale

#### Scenario: Admin picks RGB system-wide
- **WHEN** an admin sets `rgba` to `rgb` in `/etc/fonts/local.conf`
- **THEN** every user without their own setting gets RGB subpixel text

#### Scenario: Update after a choice
- **WHEN** the user or admin has made a choice and the system runs `zypper dup`
- **THEN** the choice still applies

### Requirement: A removed font stays removed
A user SHALL be able to remove one of these fonts. That SHALL remove the font and
`varanus-base`, and no other font. Later updates SHALL NOT install the removed font again.
Verified by: `tests/varanus-base/install-test.sh` (docs/research/fonts.md "Package install test").

#### Scenario: Remove the Thai font
- **WHEN** the user runs `zypper rm google-noto-sans-thai-fonts`
- **THEN** zypper removes it and `varanus-base`, every other font stays installed, and a later `zypper dup` doesn't bring it back
