# Proposal

## Why

Varanus has no web browser. Recommends are off, so stock KDE's Firefox never arrives, and
the dock's first pin (Brave) stays empty on a new install. decisions.md "Browser"
(2026-12-12) settled on Brave from Brave's own RPM repo, the method Brave documents for
openSUSE (`zypper addrepo https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo`,
then `zypper install brave-browser`). The desktop look shipped on 2026-12-16, so this is the
next desktop gap.

The first build of this change (`varanus-installer` 0.2.6, task 3.4's review) can't work:
Agama trusts only keys that are in the live ISO's `/usr/lib/rpm/gnupg/keys/` when its web
server starts, and Brave's server has no `repomd.xml.key`, so a fingerprint in the image
profile has no key to match (docs/research/installer-app-selection.md). Any vendor repo
without `repomd.xml.key` (LibreWolf and Vivaldi have none either) hits the same wall, so the
fix is a general way to trust vendor repos at install time, with Brave as its first user.

The second build (Brave's repo in the image profile, a preselected pattern requiring Brave)
can't stay either: Agama won't start an install while any of its repos is unreadable, so
with Brave's server down nobody could install Varanus, even with Brave unchecked (task 3.5,
2026-12-16). Vendor repos therefore stay out of Agama, and the installer adds a picked vendor
app after the install (user, 2026-12-16).

## What Changes

- The KDE ISO offers Brave in the installer's software step, under Internet, checked by
  default. The user can uncheck it: Varanus pushes no browser on anyone (user, 2026-12-16). If
  Brave stays checked, it comes from Brave's repo, and the installed system keeps that repo,
  on and checked with Brave's key, so Brave updates come with the system's updates. If it is
  unchecked, nothing of Brave's is left on the installed system, its repo included.
- The choice is a Varanus pattern offered as an Agama user pattern and preselected. It requires
  nothing: Agama never loads Brave's repo, so Brave's server can't block an install. If the
  pattern was picked, the installer's post script adds Brave's repo to the new system, with
  Brave's keys from the ISO, and installs `brave-browser`. If that fails (Brave's server down,
  an unknown key), Varanus still installs, the repo stays, and the installer tells the user to
  run `sudo zypper install brave-browser` later. The post script then removes the pattern
  packages, so the installed system still has no patterns (decisions.md "Patterns and
  recommends") and Brave stays as if the user had installed it. This is the mechanism
  `add-app-selection` later extends to more categories and apps; here it carries Brave only.
- The installed repo file is a copy of the one Brave's documented `zypper addrepo` fetches
  (alias `brave-browser`, Brave's URL and key URL), so Brave's own instructions and later key
  changes apply as written.
- Vendor repos in general: `varanus-installer` ships one folder per vendor repo on the ISO
  (`installer/vendor-repos/<alias>/`): the vendor's `.repo` file, one file per key, the pinned
  fingerprints, the pattern that picks it and the packages to install. The post script imports
  only those keys into the new system. The package build fails if the key files and the pinned
  fingerprints differ. A scheduled check fails when a vendor signs with a key we don't ship,
  publishes a new key, changes its `.repo` file, or a shipped key expires within 90 days, so
  the ISO is rebuilt before installs break. Adding another vendor repo later is a folder, its
  URLs in the check and an allow-list entry.
- Brave is the browser that opens links on a new install (the only browser installed), from
  KDE apps and from GTK apps. For GTK apps `varanus-base` now requires `desktop-file-utils`
  where GLib is installed: with Recommends off it was missing, the desktop file index
  (`mimeinfo.cache`) was never built, and GLib found no app to open any link or file.
- Plasma's browser integration (media controls, downloads, tabs in KRunner) can talk to Brave
  once the user adds the Plasma Integration extension. Brave reads native messaging hosts from
  Google Chrome's system directory, where Plasma's own package already puts its host file, so
  Varanus ships nothing for it; a test makes sure it stays that way.
- Brave is a default, not a dependency: no Varanus meta-package requires it. A user can remove
  it, and updates don't bring it back. It isn't in the product's mandatory packages either.
- Varanus builds and hosts nothing of Brave's: only the repo definition, Brave's public keys
  and their fingerprints are ours.

Out of scope, each a later change: more categories and apps in the installer's software step
(`add-app-selection`: other browsers such as LibreWolf, gaming, media); dock pins by role
instead of by app. The dock already pins Brave only if it is installed (`desktop-kde-look`
"Pinned apps"), so an unchecked Brave needs no dock change.

## Capabilities

### New Capabilities
- `web-browser`: the browser the installer offers by default, where its updates come from, and
  how it fits the desktop (links, Plasma integration, removal).
- `vendor-repos`: how the installer adds a third-party vendor's repo (after the install, keys
  from the ISO, pinned fingerprints, never blocking the install) and how key changes are caught
  before they break installs.

### Modified Capabilities
(none: the dock's Brave pin in `desktop-kde-look` "Pinned apps" already depends on Brave being
installed at first login, and the requirement doesn't change.)

## Impact

- `installer/` (`varanus-installer`, OBS `home:johnny_swingdice:Varanus:Core`): the image
  profile `profile.json` keeps only Varanus's repos; the product file `varanus.yaml` offers the
  Brave pattern preselected in `user_patterns` (not in `mandatory_packages`); the package
  ships `vendor-repos/brave-browser/` (Brave's `.repo` file, its three public keys, their
  fingerprints) under `/usr/share/varanus-installer/` (the package is on the ISO only, not on
  installed systems). The post script installs Brave when its pattern was picked, tells the
  user if that fails, and removes Varanus pattern packages and their contents'
  auto-installed mark. 0.2.6 is not published yet, so it keeps its version. Then an ISO
  rebuild in `home:johnny_swingdice:Varanus:Images`.
- New `patterns/` package (Varanus pattern RPMs, `:Core`): the Brave pattern, category
  Internet, a marker with no Requires. Its name and layout are the start of
  `add-app-selection`'s set.
- `desktop-kde/`: no change. Brave opens links through Plasma with nothing set (task 1.3), and
  Plasma's browser integration needs no Varanus file (task 1.2); docs/research/brave.md.
- `base/` (`varanus-base`, `:Core`): `Requires: (desktop-file-utils if libgio-2_0-0)` and a
  version bump. This fixes link and file opening from every GTK app, not only for Brave.
- `tools/recommends-drift-solve`: the solve adds Brave's repo and `brave-browser` when the
  Brave pattern is preselected, as the post script does.
- New `tools/vendor-keys-check` and a weekly GitHub workflow that runs it.
- Tests: `tests/installer/agama-vm-test.sh` checks Brave on the installed system, with Brave
  unchecked, and with Brave's server down; a container
  test of Brave's install with Recommends off; `tests/installer/install-test.sh` checks the key
  files.
- docs/decisions.md entries relied on: "Browser", "Brave install", "Patterns and recommends".
  The open question there, image profile or a `varanus-repos` package for repos, stays open:
  this change follows how the three Varanus repos are added today (the image profile). The key
  trust model (vendor repos added after the install, keys on the ISO, pinned, rotation
  checked) is a new choice, recorded with /decide. Two entries change, also with /decide:
  "Brave install" (Brave becomes a preselected installer choice that the post script installs,
  no longer a mandatory package) and "Patterns and recommends" (Varanus patterns exist
  only as installer choices and are removed after the install).
- Outside network dependency: only installs with Brave checked contact
  `brave-browser-rpm-release.s3.brave.com`, and if it is down they finish without Brave
  (design.md D10).
