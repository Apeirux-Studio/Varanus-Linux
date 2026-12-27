# system-fonts Specification

## Purpose
Which writing systems a Varanus install can show and how its text is rendered by default, the
same on every desktop edition and whatever language the system was installed in.

## Requirements

### Requirement: Major scripts display on every install
A system with a graphical stack SHALL have a font for Latin, Greek, Cyrillic, Chinese (Simplified
and Traditional), Japanese, Korean, Arabic, Hebrew, Armenian, Georgian, Devanagari, Bengali,
Gurmukhi, Gujarati, Oriya, Tamil, Telugu, Kannada, Malayalam, Sinhala, Thai, Lao, Khmer, Myanmar and
Ethiopic. CJK text tagged with its language SHALL use its region's glyph forms.
Verified by: `tests/varanus-base/install-test.sh`, the VM test (docs/research/fonts.md). Not yet: an
upgrade.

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
Text SHALL be antialiased in grayscale, not with RGB subpixels, for a user who hasn't picked a
subpixel setting, on every desktop edition; hinting and the rest stay Tumbleweed's. X11-only apps on
Plasma that read X resources keep Plasma's default, RGB, so Plasma's Fonts settings keep working for
them (add-fonts design D3).
Verified by: `tests/varanus-base/install-test.sh`, `tests/installer/agama-vm-test.sh`, by hand
(docs/research/fonts.md). Not yet: a real screen (hardware).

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
A subpixel or antialiasing choice the user makes in the desktop's font settings, or writes to their
own fontconfig file, SHALL apply over the Varanus default. So SHALL a choice an admin writes to
`/etc/fonts/local.conf`. Package updates SHALL NOT undo either.
Verified by: `tests/fonts/grayscale-test.sh`, the VM test, Plasma's Fonts page by hand
(docs/research/fonts.md). Not yet: an update after a choice.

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

### Requirement: Noto Sans is the default sans-serif
Generic `sans-serif` text SHALL use Noto Sans whatever apps are installed, Roboto included.
Language-tagged text SHALL keep its script's font, a request for Roboto by name SHALL get it,
and an admin's or user's fontconfig preference SHALL win (design.md D4).
Verified by: `tests/fonts/roboto-test.sh`, `tests/installer/agama-vm-test.sh` `HEROIC=on` (2026-12-26; docs/research/fonts.md "Roboto and the default sans-serif").

#### Scenario: Heroic installed
- **WHEN** a system has Heroic, and so `google-roboto-fonts`, and a user's app asks fontconfig for `sans-serif`
- **THEN** fontconfig picks Noto Sans

#### Scenario: Language-tagged text
- **WHEN** an app asks for `sans-serif` with `lang=ja`
- **THEN** fontconfig picks Noto Sans CJK JP, as without Roboto

#### Scenario: App asks for Roboto
- **WHEN** an app asks fontconfig for Roboto by name
- **THEN** it gets Roboto
