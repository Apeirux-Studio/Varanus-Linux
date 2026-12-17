# Spec Delta

## Purpose

Which writing systems a Varanus install can show and how its text is rendered by default, the
same on every desktop edition and whatever language the system was installed in.

## ADDED Requirements

### Requirement: Major scripts display on every install
A Varanus system with a graphical stack SHALL have a font for Latin, Greek, Cyrillic, Chinese
(Simplified and Traditional), Japanese, Korean, Arabic, Hebrew, Armenian, Georgian, Devanagari,
Bengali, Gurmukhi, Gujarati, Oriya, Tamil, Telugu, Kannada, Malayalam, Sinhala, Thai, Lao, Khmer,
Myanmar and Ethiopic, whatever language it was installed in. Chinese, Japanese and Korean text
SHALL use its own region's glyph forms when the text is tagged with its language.
Verified by: not yet (new check in `tests/varanus-base/install-test.sh` and the VM test, tasks
2.2 and 4.1).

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
stay Tumbleweed's.
Verified by: not yet (`fc-match` check in the install test and the VM test, tasks 2.2 and 4.1).

#### Scenario: New user
- **WHEN** a new user logs in and fontconfig resolves `sans-serif`
- **THEN** the result has `rgba` none and Tumbleweed's slight hinting

#### Scenario: Japanese install
- **WHEN** the system was installed in Japanese
- **THEN** text is still grayscale, and CJK fonts keep Tumbleweed's CJK hinting

### Requirement: The user's and admin's rendering choices win
A subpixel or antialiasing choice the user makes in the desktop's font settings, or writes to
their own fontconfig file, SHALL apply over the Varanus default. So SHALL a choice an admin
writes to `/etc/fonts/local.conf`. Package updates SHALL NOT undo either.
Verified by: not yet (VM test, task 4.2).

#### Scenario: User picks RGB in Plasma
- **WHEN** the user sets sub-pixel rendering to RGB in Plasma's Fonts settings and restarts an app
- **THEN** that app renders text with RGB subpixels

#### Scenario: Admin picks RGB system-wide
- **WHEN** an admin sets `rgba` to `rgb` in `/etc/fonts/local.conf`
- **THEN** every user without their own setting gets RGB subpixel text

#### Scenario: Update after a choice
- **WHEN** the user or admin has made a choice and the system runs `zypper dup`
- **THEN** the choice still applies

### Requirement: A removed font stays removed
A user SHALL be able to remove one of these fonts. That SHALL remove the font and
`varanus-base`, and no other font. Later updates SHALL NOT install the removed font again.
Verified by: not yet (install test, task 2.2).

#### Scenario: Remove the Thai font
- **WHEN** the user runs `zypper rm google-noto-sans-thai-fonts`
- **THEN** zypper removes it and `varanus-base`, every other font stays installed, and a later `zypper dup` doesn't bring it back
