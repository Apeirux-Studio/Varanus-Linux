# update-repos Specification

## Purpose
How an installed Varanus system gets Varanus's own package repos: one zypp service owned by a
package, so an update can change the repos and no copy is left that no package owns.

## ADDED Requirements

### Requirement: Our repos come from one service
An installed system SHALL have Varanus's `Core`, `Gaming` and `Kernel` repos, enabled and
refreshed automatically, from a zypp repo service named `varanus` that a package owns. It
SHALL have no other repo file pointing at a Varanus OBS repo.
Verified by: `tests/repos/install-test.sh` (container, task 4.3); `tests/installer/post-repos-test.sh` (container, task 5.2: the post script removes the plain files Agama writes); tests/release/vm-release-check.sh, 2026-12-24 (VM, Secure Boot on and off).

#### Scenario: After install
- **WHEN** the install from the ISO finishes
- **THEN** `zypper ls` lists the `varanus` service
- **AND** `zypper lr` lists the three Varanus repos once each, all from that service

#### Scenario: A plain copy is present
- **WHEN** the service package is installed on a system that has a plain `varanus-core.repo`, `varanus-gaming.repo` or `varanus-kernel.repo`
- **THEN** that file is moved aside as `.rpmsave` and the service's repo takes its place

### Requirement: An update can move the repos
When a new version of the service package changes a repo's URL, adds a repo or removes one,
the installed system SHALL use the new set after that package's update, with no step by the
user.
Verified by: `tests/repos/install-test.sh` (container, task 4.3).

#### Scenario: Repo URL changed
- **WHEN** an update of the service package points `Core` at another OBS project
- **THEN** after the update, `zypper lr -u` shows the new URL for that repo

#### Scenario: The user turned a repo off
- **WHEN** the user disabled one of the service's repos and the package updates
- **THEN** that repo stays disabled

### Requirement: Our repo keys come from the package
The installed system SHALL trust Varanus's repos with the signing key the service package
ships. A refresh SHALL NOT ask the user to trust a key, and SHALL NOT trust a key fetched
from the network for these repos.
Verified by: `tests/repos/install-test.sh` (container, task 4.3; the importer run by hand); tests/release/vm-release-check.sh, 2026-12-24 (VM, Secure Boot on and off); docs/research/release-package.md "Installed system checks, Secure Boot on and off".

#### Scenario: First refresh
- **WHEN** `zypper -n refresh` runs on a freshly installed system
- **THEN** all three Varanus repos refresh with no key question

#### Scenario: Installed where the key isn't trusted yet
- **WHEN** the service package is installed on a system whose rpm database lacks the key
- **THEN** within 10 minutes of the transaction's end, `zypper -n refresh` refreshes the
  Varanus repos with no key question

#### Scenario: Wrong signature
- **WHEN** a Varanus repo's metadata is signed by a key the package doesn't ship
- **THEN** the refresh of that repo fails

### Requirement: Later CPU targets reuse the service
The repo service SHALL take the CPU target's repo directory (`x86_64_v3` today) from a zypp
variable the system sets, so a system for another target uses the same service with another
value.
Verified by: `tests/repos/install-test.sh` (container, task 4.3).

#### Scenario: Variable changed
- **WHEN** the variable names another repo directory
- **THEN** all three repos point at that directory
