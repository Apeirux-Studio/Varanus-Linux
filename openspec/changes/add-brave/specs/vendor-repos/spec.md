# Spec Delta

## Purpose

How a Varanus install trusts a third-party vendor's RPM repo, such as Brave's: the vendor's
keys come on the ISO, only the keys Varanus pins are trusted, and key changes are caught
before they break installs.

## ADDED Requirements

### Requirement: Vendor keys are trusted from the ISO
For each vendor repo in the image profile, the installer SHALL verify the repo's signature with
keys that come on the ISO, so the repo loads with no key question whether the network is up at
boot or only after the user sets it up in the installer.
Verified by: not yet (VM install test, task 4.1; key import, task 3.5).

#### Scenario: Network at boot
- **WHEN** the installer starts with a wired network and loads the vendor repos
- **THEN** each vendor repo loads with no key question and no error

#### Scenario: Network set up later
- **WHEN** the installer starts with no network and the user connects in the installer
- **THEN** each vendor repo loads with no key question and no error

### Requirement: Only pinned keys are trusted
The installer SHALL trust a vendor repo's signature only when it is made with a key whose
fingerprint Varanus pins for that repo. The keys the ISO carries and the pinned fingerprints
SHALL be the same set, or the installer package SHALL fail to build.
Verified by: not yet (package build check and install test, task 3.6).

#### Scenario: Key files and pins differ
- **WHEN** the installer package is built with a vendor key file whose fingerprint isn't pinned, or a pinned fingerprint with no key file
- **THEN** the build fails

#### Scenario: Repo signed by an unknown key
- **WHEN** a vendor repo is signed by a key Varanus doesn't pin
- **THEN** the installer doesn't load that repo and shows an error, and nothing from it is installed

### Requirement: Key changes are caught
A scheduled check SHALL fail, at least weekly, when a vendor repo is signed by a key Varanus
doesn't ship, when the vendor publishes a key Varanus doesn't ship, or when a shipped key
expires within 90 days.
Verified by: not yet (task 3.7).

#### Scenario: Vendor adds a key
- **WHEN** a vendor's published key file has a key the ISO doesn't carry
- **THEN** the next scheduled check fails and names the vendor and the key

#### Scenario: Key close to expiry
- **WHEN** a shipped vendor key expires within 90 days
- **THEN** the next scheduled check fails and names the key and its expiry date

#### Scenario: Nothing changed
- **WHEN** every vendor repo is signed by a shipped key, the vendors publish no other keys, and no shipped key expires within 90 days
- **THEN** the check passes
