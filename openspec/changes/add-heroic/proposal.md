# Proposal

## Why

Heroic, the launcher for GOG, Epic and Amazon games, was planned for `varanus-gaming`
(docs/system-config.md) but left out on 2026-12-05, when Tumbleweed's
`heroic-games-launcher` 2.22.4 could not be installed (it needed `libwoff2dec.so.1.0.2`).
On 2026-12-26 the same version resolves again (`tools/tw-pkg plan heroic-games-launcher`,
exit 0). The user wants it optional, not preinstalled: it is about 600 MiB installed, and
many Steam players never use it (decisions.md "Heroic").

## What Changes

- The KDE ISO's installer offers Heroic in its software step, under a Gaming heading,
  unchecked by default. Checked, the install puts Tumbleweed's `heroic-games-launcher` on the
  target, counted as installed by the user. Unchecked, nothing of Heroic is installed.
- The choice is a new Varanus pattern, `varanus_heroic` (`patterns-varanus-heroic`), that
  requires `heroic-games-launcher`. Heroic comes from Tumbleweed's own repo, so Agama's
  solver installs it with the rest of the system, with no post-script install. The post
  script's existing pattern step (step 6c) already marks a pattern's apps as installed by the
  user and removes the pattern packages, so the installed system still has no patterns.
- `varanus-gaming` still doesn't require Heroic. Its comment that says Heroic can't be
  installed is updated with its next bump, not alone.
- On an installed system, `sudo zypper install heroic-games-launcher` adds it. The pattern's
  description says so.
- Generic sans-serif text stays Noto Sans with Heroic installed. Heroic's Electron brings
  Roboto, which Tumbleweed's `fonts-config` prefers; `varanus-settings` pins Noto Sans
  (design.md D4).

## Capabilities

### New Capabilities
None.

### Modified Capabilities
- `installer-software`: a new requirement that the software step offers Heroic, unchecked,
  and installs it only when checked.
- `system-fonts`: a new requirement that `sans-serif` is Noto Sans whatever apps are
  installed.

## Impact

- `patterns/` (`patterns-varanus`, `:Core`): new subpackage `patterns-varanus-heroic`;
  version 0.2.0.
- `installer/` (`varanus-installer`, `:Core`): the product file's `user_patterns` lists
  `varanus_heroic` with `selected: false`; version 0.3.1. The ISO (`:Images`) picks it up with
  its next build. The stale `openspec/changes/add-brave` and `add-release-flow` paths in this
  package's comments become the archive paths with this bump (roadmap note).
- `settings/` (`varanus-settings`, `:Core`): `59-varanus-sans.conf`; version 0.9.0.
  `tests/fonts/roboto-test.sh` checks it against Tumbleweed's `fonts-config`.
- `tests/installer/agama-vm-test.sh`: a `HEROIC=off|on` switch and checks for both.
- `tests/release/ci-vm-test.sh`: a dry run of each user pattern the product doesn't preselect,
  a NOTE when it can't be installed (design.md D3), so a broken Heroic in Tumbleweed shows up.
- Decisions relied on: "Heroic" (2026-12-26), "Brave install" (the pattern mechanism),
  "Patterns and recommends" (no patterns on the installed system), "Gaming package set",
  "Fonts".
- Released through the release flow ("Release flow"): `:Core` to `:Testing` to `:Release`.
