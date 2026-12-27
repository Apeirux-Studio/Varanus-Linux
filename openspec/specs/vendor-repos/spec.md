# vendor-repos Specification

## Purpose
How a Varanus install adds a third-party vendor's RPM repo, such as Brave's: only when the user
picks one of the vendor's apps, after the install, with the vendor's keys from the ISO, trusting
only the keys Varanus pins, and never blocking the install. Key changes are caught before they
break installs.

## Requirements

### Requirement: A vendor repo never blocks the install
The installer SHALL NOT load a vendor repo before or during the package install. It SHALL add one
only for a picked app of that vendor, installed after the system's own packages, and try a failed
install again before giving up. If it still fails, the install SHALL finish, keep the vendor's repo
and keys, and name the missing app and its install command.
Verified by: `vendor-post-test.sh`, `agama-vm-test.sh` (2026-12-27; installer-app-selection.md).
Not traced: no contact with an unpicked vendor.

#### Scenario: Vendor app not picked
- **WHEN** the user installs without picking any of a vendor's apps
- **THEN** the installer never contacts the vendor's server, and the target has no repo and no key of that vendor

#### Scenario: Vendor server down
- **WHEN** the user picked a vendor's app and the vendor's server can't be reached
- **THEN** the install finishes, the vendor's app is not installed, and the installer shows a notice naming the app and the `zypper install` command for it

#### Scenario: Short fault on the first try
- **WHEN** the user picked a vendor's app and its first install try fails for a fault that is gone by a later try
- **THEN** the app is installed, from the vendor's repo, with no notice

#### Scenario: A Tumbleweed repo fails to refresh
- **WHEN** the user picked a vendor's app, the vendor's server is up, and a Tumbleweed repo of the target can't be refreshed (for example a mirror that lacks a file of the new snapshot)
- **THEN** the app is installed, because its dependencies from Tumbleweed were installed with the system (the app's installer choice requires them); if the app needs a Tumbleweed package that wasn't, the install finishes as for "Vendor server down"

### Requirement: Vendor keys come from the ISO
Before an installed system first reads a vendor repo, the installer SHALL import that vendor's keys
into the installed system from files on the ISO, so the repo is used with no key question and no key
fetched from the network, whether the network is up at boot or only after the user sets it up in the
installer.
Verified by: `tests/installer/agama-vm-test.sh` (2026-12-17; docs/research/brave.md). Not yet:
"Network set up later" (every VM run has a wired network at boot).

#### Scenario: Network at boot
- **WHEN** the installer starts with a wired network and the user picked a vendor's app
- **THEN** the vendor's repo is added and its app installed with no key question and no error

#### Scenario: Network set up later
- **WHEN** the installer starts with no network, the user connects in the installer, and picked a vendor's app
- **THEN** the vendor's repo is added and its app installed with no key question and no error

### Requirement: Only pinned keys are trusted
The installer SHALL trust a vendor repo's signature only when it is made with a key whose
fingerprint Varanus pins for that repo. The keys the ISO carries and the pinned fingerprints SHALL
be the same set, or the installer package SHALL fail to build.
Verified by: `tools/local-build installer` (`%check`), `tests/installer/install-test.sh`,
`tests/installer/vendor-post-test.sh` `wrongkey` (2026-12-17; docs/research/brave.md).

#### Scenario: Key files and pins differ
- **WHEN** the installer package is built with a vendor key file whose fingerprint isn't pinned, or a pinned fingerprint with no key file
- **THEN** the build fails

#### Scenario: Repo signed by an unknown key
- **WHEN** a vendor repo is signed by a key Varanus doesn't pin
- **THEN** nothing from that repo is installed, the install finishes, and the installer tells the user the vendor's app is missing

### Requirement: Key changes are caught
At least weekly, a scheduled check SHALL fail when a vendor repo is signed by, or the vendor
publishes, a key Varanus doesn't ship, when a shipped key expires within 90 days, or when the
vendor's `.repo` file differs from Varanus' copy. It SHALL cover the ISO's and the first-boot
helper's keys (Packman, NVIDIA).
Verified by: `tests/installer/vendor-keys-test.sh` (2026-12-22; docs/research/packman.md);
`vendor-keys.yml` run 51400772246 with the helper's keys, 2026-12-23.

#### Scenario: Vendor adds a key
- **WHEN** a vendor's published key file has a key the ISO doesn't carry
- **THEN** the next scheduled check fails and names the vendor and the key

#### Scenario: Key close to expiry
- **WHEN** a shipped vendor key expires within 90 days
- **THEN** the next scheduled check fails and names the key and its expiry date

#### Scenario: Helper key close to expiry
- **WHEN** the Packman key the first-boot helper ships expires within 90 days
- **THEN** the next scheduled check fails and names the key and its expiry date

#### Scenario: Vendor changes its repo file
- **WHEN** a vendor's published `.repo` file differs from the copy the ISO carries
- **THEN** the next scheduled check fails and names the vendor

#### Scenario: Nothing changed
- **WHEN** every vendor repo is signed by a shipped key, the vendors publish no other keys and the same `.repo` files, and no shipped key expires within 90 days
- **THEN** the check passes
