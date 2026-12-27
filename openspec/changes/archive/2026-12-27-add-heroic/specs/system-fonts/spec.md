# Spec Delta

## ADDED Requirements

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
