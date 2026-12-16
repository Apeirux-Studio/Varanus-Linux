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

## What Changes

- The KDE ISO offers Brave in the installer's software step, under Internet, checked by
  default. The user can uncheck it: Varanus pushes no browser on anyone (user, 2026-12-16). If
  Brave stays checked, it comes from Brave's repo, and the installed system keeps that repo,
  on and checked with Brave's key, so Brave updates come with the system's updates. If it is
  unchecked, nothing of Brave's is left on the installed system, its repo included.
- The choice is a Varanus pattern (`Requires: brave-browser`) offered as an Agama user
  pattern and preselected. After the install the post script removes the pattern package and
  clears the auto-installed mark on what it pulled in, so the installed system still has no
  patterns (decisions.md "Patterns and recommends") and Brave stays as if the user had
  installed it. This is the mechanism `add-app-selection` later extends to more categories and
  apps; here it carries Brave only.
- The installed repo matches what Brave's documented `zypper addrepo` creates (alias
  `brave-browser`, Brave's URL and key URL), so Brave's own instructions and later key changes
  apply as written.
- Vendor repos in general: for a vendor repo that serves no `repomd.xml.key`, `varanus-installer`
  ships each of the vendor's keys on the ISO, one file per key in `/usr/lib/rpm/gnupg/keys/`,
  and the image profile pins the same fingerprints. The package build fails if the key files
  and the pinned fingerprints differ. A scheduled check fails when a vendor signs with a key we
  don't ship, publishes a new key, or a shipped key expires within 90 days, so the ISO is
  rebuilt before installs break. Adding another vendor repo later is a key file, a profile
  entry and an allow-list entry.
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
- `vendor-repos`: how the installer trusts a third-party vendor's repo (keys on the ISO, pinned
  fingerprints) and how key changes are caught before they break installs.

### Modified Capabilities
(none: the dock's Brave pin in `desktop-kde-look` "Pinned apps" already depends on Brave being
installed at first login, and the requirement doesn't change.)

## Impact

- `installer/` (`varanus-installer`, OBS `home:johnny_swingdice:Varanus:Core`): the image
  profile `profile.json` gets Brave's repo, the product file `varanus.yaml` offers the Brave
  pattern preselected in `user_patterns` (not in `mandatory_packages`), and the package installs
  Brave's three public keys into `/usr/lib/rpm/gnupg/keys/` (the package is on the ISO only, not
  on installed systems). The post script removes Varanus pattern packages, clears their
  contents' auto-installed mark, drops Brave's repo when Brave wasn't picked, and may finish the
  repo file. 0.2.6 is not published yet, so it keeps its version. Then an ISO rebuild in
  `home:johnny_swingdice:Varanus:Images`.
- New `patterns/` package (Varanus pattern RPMs, `:Core`): the Brave pattern, category
  Internet. Its name and layout are the start of `add-app-selection`'s set.
- `desktop-kde/`: no change. Brave opens links through Plasma with nothing set (task 1.3), and
  Plasma's browser integration needs no Varanus file (task 1.2); docs/research/brave.md.
- `base/` (`varanus-base`, `:Core`): `Requires: (desktop-file-utils if libgio-2_0-0)` and a
  version bump. This fixes link and file opening from every GTK app, not only for Brave.
- `tools/recommends-drift-solve`: the solve needs Brave's repo now that the product names
  `brave-browser`.
- New `tools/vendor-keys-check` and a weekly GitHub workflow that runs it.
- Tests: `tests/installer/agama-vm-test.sh` checks Brave on the installed system; a container
  test of Brave's install with Recommends off; `tests/installer/install-test.sh` checks the key
  files.
- docs/decisions.md entries relied on: "Browser", "Brave install", "Patterns and recommends".
  The open question there, image profile or a `varanus-repos` package for repos, stays open:
  this change follows how the three Varanus repos are added today (the image profile). The key
  trust model (keys on the ISO, pinned, rotation checked) is a new choice, recorded with /decide.
  Two entries change, also with /decide: "Brave install" (Brave becomes a preselected installer
  choice, no longer a mandatory package) and "Patterns and recommends" (Varanus patterns exist
  only as installer choices and are removed after the install).
- Outside network dependency: installs with Brave checked need
  `brave-browser-rpm-release.s3.brave.com` reachable; probably installs with it unchecked too,
  since Agama loads every extra repo (inferred; design.md Risks, task 3.5).
