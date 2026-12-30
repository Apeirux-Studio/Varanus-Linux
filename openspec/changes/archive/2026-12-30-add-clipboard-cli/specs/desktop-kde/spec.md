# Spec Delta

## ADDED Requirements

### Requirement: Command-line clipboard on the desktop
An installed KDE edition SHALL include `wl-copy` and `wl-paste`, so command-line programs
in the Plasma session can copy text to the clipboard and read it back. Desktop apps SHALL
paste the same text. Installs without a desktop get neither. Same with either kernel.
Verified by: `tests/varanus-desktop-kde/install-test.sh`, `tests/installer/agama-vm-test.sh`
(2026-12-29; 2026-12-30 on ISO Build7.5), docs/research/desktop-kde.md "Command-line clipboard".

#### Scenario: Copy from a terminal
- **WHEN** a user runs `echo hello | wl-copy` in Konsole in the Plasma session
- **THEN** `wl-paste` prints `hello`, and pasting in Kate inserts `hello`

#### Scenario: A CLI tool copies a code
- **WHEN** a program that copies through `wl-copy`, such as `gh auth login`, puts its code
  on the clipboard
- **THEN** it reports no clipboard error, and the code can be pasted in the browser

#### Scenario: Default app removed
- **WHEN** a user removes `wl-clipboard`
- **THEN** `varanus-desktop-kde` goes with it, and later updates don't bring it back,
  as with the other default apps
