# Proposal

## Why

The KDE edition has no command-line clipboard tool. On 2026-12-29, on the user's machine,
`gh auth login` couldn't copy its one-time code, and the user wants such errors gone
(roadmap bump h). Plasma runs on Wayland, where `wl-copy` and `wl-paste` are the tools
CLI programs call. Stock Tumbleweed KDE doesn't pull them in either. In current
Tumbleweed, only neovim, password-store, deskflow and the sway and hyprland patterns
recommend `wl-clipboard`.

## What Changes

- `varanus-desktop-kde` gains `Requires: wl-clipboard` (Tumbleweed's 2.3.0, 175 KiB,
  needs only glibc and libwayland-client). Version 0.5.0 to 0.6.0.
- A text copied with `wl-copy` in the Plasma session can be read back with `wl-paste`,
  and pasted in a GUI app.
- Later desktops (COSMIC and others, all Wayland) are expected to require it too. This
  change doesn't touch them, since none is packaged yet.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `desktop-kde`: a new requirement, "Command-line clipboard on the desktop".

## Impact

- Package: `varanus-desktop-kde` (`desktop-kde/`), built in `home:johnny_swingdice:Varanus:Core`,
  released to `:Testing` and `:Release` by the release flow. It isn't on the ISO
  (`images/agama-installer.kiwi` carries only the installer's packages): installs take it from
  `:Release`, so no ISO rebuild is needed.
- Tests: `tests/varanus-desktop-kde/install-test.sh` (installed, with what it needs),
  `tests/installer/agama-vm-test.sh` (copy and paste round-trip in the Plasma session).
- Installs without a desktop get nothing new: `varanus-base` is untouched.
- decisions.md entries relied on: "Desktop: KDE Plasma first; COSMIC and others later"
  (Wayland desktops only), "Patterns and recommends" (what a package needs is
  `Requires:`), "Desktop Recommends" (the meta package requires extras that stock
  Tumbleweed gets only through Recommends; this one goes past stock, like the helper list
  in the spec's comments). No new decision is needed.
