# Proposal

## Why

Varanus has no web browser. Recommends are off, so stock KDE's Firefox never arrives, and
the dock's first pin (Brave) stays empty on a new install. decisions.md "Browser"
(2026-12-12) settled on Brave from Brave's own RPM repo, the method Brave documents for
openSUSE (`zypper addrepo https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo`,
then `zypper install brave-browser`). The desktop look shipped on 2026-12-16, so this is the
next desktop gap.

## What Changes

- The KDE ISO installs `brave-browser` from Brave's repo, and the installed system keeps that
  repo, on and checked with Brave's key, so Brave updates come with the system's updates.
- The installed repo matches what Brave's documented `zypper addrepo` creates (alias
  `brave-browser`, Brave's URL and key URL), so Brave's own instructions and later key changes
  apply as written.
- Brave is the browser that opens links on a new install (the only browser installed), from
  KDE apps and from GTK apps. For GTK apps `varanus-base` now requires `desktop-file-utils`
  where GLib is installed: with Recommends off it was missing, the desktop file index
  (`mimeinfo.cache`) was never built, and GLib found no app to open any link or file.
- Plasma's browser integration (media controls, downloads, tabs in KRunner) can talk to Brave
  once the user adds the Plasma Integration extension. Brave reads native messaging hosts from
  Google Chrome's system directory, where Plasma's own package already puts its host file, so
  Varanus ships nothing for it; a test makes sure it stays that way.
- Brave is a default, not a dependency: no Varanus meta-package requires it. A user can remove
  it, and updates don't bring it back.
- Varanus builds and hosts nothing of Brave's: only the repo definition and the key's
  fingerprint are ours.

## Capabilities

### New Capabilities
- `web-browser`: the browser a Varanus install comes with, where its updates come from, and how
  it fits the desktop (links, Plasma integration, removal).

### Modified Capabilities
(none: the dock's Brave pin in `desktop-kde-look` "Pinned apps" already depends on Brave being
installed at first login, and the requirement doesn't change.)

## Impact

- `installer/` (`varanus-installer`, OBS `home:johnny_swingdice:Varanus:Core`): the image
  profile `profile.json` gets Brave's repo, the product file `varanus.yaml` gets `brave-browser`;
  the post script may finish the repo file. A version bump, then an ISO rebuild in
  `home:johnny_swingdice:Varanus:Images`.
- `desktop-kde/`: no change. Brave opens links through Plasma with nothing set (task 1.3), and
  Plasma's browser integration needs no Varanus file (task 1.2); docs/research/brave.md.
- `base/` (`varanus-base`, `:Core`): `Requires: (desktop-file-utils if libgio-2_0-0)` and a
  version bump. This fixes link and file opening from every GTK app, not only for Brave.
- `tools/recommends-drift-solve`: the solve needs Brave's repo now that the product names
  `brave-browser`.
- Tests: `tests/installer/agama-vm-test.sh` checks Brave on the installed system; a container
  test of Brave's install with Recommends off.
- docs/decisions.md entries relied on: "Browser", "Patterns and recommends". The open question
  there, image profile or a `varanus-repos` package for repos, stays open: this change follows
  how the three Varanus repos are added today (the image profile). Not making Brave a Requires
  of `varanus-desktop-kde` is a new choice, recorded with /decide.
- Outside network dependency: installs need `brave-browser-rpm-release.s3.brave.com` reachable.
