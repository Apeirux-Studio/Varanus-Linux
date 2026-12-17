# vendor-repos Specification

## Purpose
How a Varanus install adds a third-party vendor's RPM repo, such as Brave's: only when the user
picks one of the vendor's apps, after the install, with the vendor's keys from the ISO, trusting
only the keys Varanus pins, and never blocking the install. Key changes are caught before they
break installs.

## Requirements

### Requirement: A vendor repo never blocks the install
The installer SHALL NOT load a vendor repo before or during the package install. It SHALL add
a vendor repo to the installed system only when the user picked one of that vendor's apps,
and SHALL install those apps after the system's own packages. If a vendor repo can't be read
or its apps can't be installed, the install SHALL still finish, the vendor's repo and keys
SHALL stay on the target, and the installer SHALL tell the user which app is missing and the
command that installs it.
Verified by: `tests/installer/agama-vm-test.sh` `BRAVE=on|off|unreachable` (tasks 4.1 to
4.1c, and from ISO Build15.3 with the published repos, 2026-12-17) and
`tests/installer/vendor-post-test.sh` (40 pass; docs/research/brave.md). "Never contacts the
vendor's server" when not picked is inferred, not traced: Agama's profile has no vendor repo
(checked in every run) and the post script's unpicked path reads only local files.

#### Scenario: Vendor app not picked
- **WHEN** the user installs without picking any of a vendor's apps
- **THEN** the installer never contacts the vendor's server, and the target has no repo and no key of that vendor

#### Scenario: Vendor server down
- **WHEN** the user picked a vendor's app and the vendor's server can't be reached
- **THEN** the install finishes, the vendor's app is not installed, and the installer shows a notice naming the app and the `zypper install` command for it

### Requirement: Vendor keys come from the ISO
Before an installed system first reads a vendor repo, the installer SHALL import that vendor's
keys into the installed system from files on the ISO, so the repo is used with no key question
and no key fetched from the network, whether the network is up at boot or only after the user
sets it up in the installer.
Verified by: `tests/installer/agama-vm-test.sh` (task 4.1 and Build15.3, 2026-12-17: keys
imported from the ISO, Brave installed with no key question, key `20038257` in rpm). Not yet:
"Network set up later" (every VM run has a wired network at boot).

#### Scenario: Network at boot
- **WHEN** the installer starts with a wired network and the user picked a vendor's app
- **THEN** the vendor's repo is added and its app installed with no key question and no error

#### Scenario: Network set up later
- **WHEN** the installer starts with no network, the user connects in the installer, and picked a vendor's app
- **THEN** the vendor's repo is added and its app installed with no key question and no error

### Requirement: Only pinned keys are trusted
The installer SHALL trust a vendor repo's signature only when it is made with a key whose
fingerprint Varanus pins for that repo. The keys the ISO carries and the pinned fingerprints
SHALL be the same set, or the installer package SHALL fail to build.
Verified by: `tools/local-build installer` (`%check`) and `tests/installer/install-test.sh`, task 3.6
(2026-12-17; a copy with one key file removed fails `%check`); "Repo signed by an unknown key":
`tests/installer/vendor-post-test.sh` mode `wrongkey` (2026-12-17, docs/research/brave.md
"Scenarios added for the specs").

#### Scenario: Key files and pins differ
- **WHEN** the installer package is built with a vendor key file whose fingerprint isn't pinned, or a pinned fingerprint with no key file
- **THEN** the build fails

#### Scenario: Repo signed by an unknown key
- **WHEN** a vendor repo is signed by a key Varanus doesn't pin
- **THEN** nothing from that repo is installed, the install finishes, and the installer tells the user the vendor's app is missing

### Requirement: Key changes are caught
A scheduled check SHALL fail, at least weekly, when a vendor repo is signed by a key Varanus
doesn't ship, when the vendor publishes a key Varanus doesn't ship, when a shipped key
expires within 90 days, or when the vendor's published `.repo` file differs from the copy
Varanus ships.
Verified by: `tests/installer/vendor-keys-test.sh`, 7 pass on 2026-12-17 (passes as shipped; fails
with the window past a key's expiry, a key file removed, a changed `.repo` line, a folder with
no URLs); on GitHub, `vendor-keys.yml` manual run 50049903395 passed on 2026-12-17.

#### Scenario: Vendor adds a key
- **WHEN** a vendor's published key file has a key the ISO doesn't carry
- **THEN** the next scheduled check fails and names the vendor and the key

#### Scenario: Key close to expiry
- **WHEN** a shipped vendor key expires within 90 days
- **THEN** the next scheduled check fails and names the key and its expiry date

#### Scenario: Vendor changes its repo file
- **WHEN** a vendor's published `.repo` file differs from the copy the ISO carries
- **THEN** the next scheduled check fails and names the vendor

#### Scenario: Nothing changed
- **WHEN** every vendor repo is signed by a shipped key, the vendors publish no other keys and the same `.repo` files, and no shipped key expires within 90 days
- **THEN** the check passes
