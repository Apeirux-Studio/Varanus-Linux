# update-repos Specification

## Purpose
How an installed Varanus system gets Varanus's own package repos: one zypp service owned by a
package, so an update can change the repos and no copy is left that no package owns.

## Requirements

### Requirement: Our repos come from one service
An installed system SHALL have Varanus's `Release` repo, enabled and refreshed automatically,
from a zypp repo service named `varanus` that a package owns. It SHALL have no other repo
file pointing at a Varanus OBS repo.
Verified by: tests/repos/install-test.sh (2026-12-25); tests/release/vm-release-check.sh, mirror
(task 4.3) and the published ISO, Secure Boot on and off (2026-12-26, task 6.2).

#### Scenario: After install
- **WHEN** the install from the ISO finishes
- **THEN** `zypper ls` lists the `varanus` service
- **AND** `zypper lr` lists one Varanus repo, `varanus:release`, from that service

#### Scenario: A plain copy is present
- **WHEN** the service package is installed on a system that has a plain `varanus-release.repo`, `varanus-core.repo`, `varanus-gaming.repo` or `varanus-kernel.repo`
- **THEN** that file is moved aside as `.rpmsave` and the service's repo takes its place

### Requirement: An update can move the repos
When a new version of the service package changes a repo's URL, adds a repo or removes one,
the installed system SHALL use the new set after that package's update, with no step by the
user.
Verified by: tests/repos/install-test.sh; tests/repos/service-move-test.sh, 2026-12-24; docs/research/release-flow.md "Moving the service to one repo". Package update: tests/repos/install-test.sh, 0.1.1 to 0.2.0, 2026-12-25.

#### Scenario: Repo URL changed
- **WHEN** an update of the service package points a repo at another OBS project
- **THEN** after the update, `zypper lr -u` shows the new URL for that repo

#### Scenario: Three repos become one
- **WHEN** a system has the service's `core`, `gaming` and `kernel` repos and the package update lists only `release`
- **THEN** at the next `zypper up`, `zypper dup` or `zypper ref` the three repos and their files are gone and `varanus:release` is there, with no question
- **AND** `zypper up` reinstalls nothing that `:Release` has in the same build

#### Scenario: The user turned a repo off
- **WHEN** the user disabled one of the service's repos and the package updates
- **THEN** that repo stays disabled

### Requirement: Our repo keys come from the package
The installed system SHALL trust Varanus's repos with the signing key the service package
ships. A refresh SHALL NOT ask the user to trust a key, and SHALL NOT trust a key fetched
from the network for these repos.
Verified by: tests/repos/install-test.sh; tests/release/vm-release-check.sh, 2026-12-24; docs/research/release-package.md "Installed system checks". A release project signed by that key: docs/research/release-flow.md "OBS probe", 2026-12-24.

#### Scenario: First refresh
- **WHEN** `zypper -n refresh` runs on a freshly installed system
- **THEN** the Varanus repo refreshes with no key question

#### Scenario: Installed where the key isn't trusted yet
- **WHEN** the service package is installed on a system whose rpm database lacks the key
- **THEN** within 10 minutes of the transaction's end, `zypper -n refresh` refreshes the
  Varanus repo with no key question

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
- **THEN** the Varanus repo points at that directory
