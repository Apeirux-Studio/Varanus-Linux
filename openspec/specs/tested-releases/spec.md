# tested-releases Specification

## Purpose
How Varanus packages reach users: builds pass a release test in a frozen copy before they are
released into the one repo installed systems and the installer use, so a broken build never
reaches a user.

## Requirements

### Requirement: Users get Varanus packages only from the release repo
An installed system and the installer SHALL take Varanus's own packages only from `:Release`.
No Varanus build project (`:Core`, `:Gaming`, `:Kernel`) or the candidate repo `:Testing` SHALL
be configured on an installed system or in the installer's profile.
Verified by: tests/installer/agama-vm-test.sh, published ISO, Secure Boot on and off; an
unreleased `:Core` build: vm-release-check.sh `NEWER_IN_CORE` (2026-12-26, task 6.2).

#### Scenario: Fresh install
- **WHEN** the installer from the ISO finishes
- **THEN** `zypper lr -u` on the installed system lists one Varanus repo, at `:Release`
- **AND** every installed Varanus package came from `:Release`

#### Scenario: A newer build that wasn't released
- **WHEN** a package builds in `:Core` after the last release
- **THEN** `zypper up` on an installed system doesn't offer it

### Requirement: Only tested builds are released
A build SHALL reach `:Release` only after the release test passed on the same binaries. What
`:Release` holds after a release SHALL be byte for byte the RPMs the test installed. When the
test fails, `:Release` SHALL stay as it was.
Verified by: OBS: release-flow.md "OBS probe" (2026-12-24). Workflow: runs 51838579718, 51849525613
(2026-12-25; release-flow.md "First release, bootstrap", "Second release").

#### Scenario: Test passes
- **WHEN** the release workflow tests a candidate and every check passes
- **THEN** `:Release` holds the candidate's RPMs, with the same checksums as in `:Testing`

#### Scenario: Test fails
- **WHEN** a check fails
- **THEN** nothing is released into `:Release`
- **AND** the workflow run fails, naming the failed check

#### Scenario: A rebuild during the test
- **WHEN** a package rebuilds in its build project while the candidate is under test
- **THEN** the release that follows ships the RPM that was tested, not the new build

#### Scenario: Release from elsewhere
- **WHEN** anything tries to release into `:Release` from a project other than `:Testing`
- **THEN** OBS refuses it

### Requirement: Unsettled or failed builds release nothing
The release workflow SHALL start a candidate only when no build in `:Core`, `:Gaming` or
`:Kernel` is scheduled, building, failed, unresolvable or broken, and something differs from
`:Release`. Otherwise it SHALL end without changing `:Testing` or `:Release` and say why.
The optional controller KMPs (`xpadneo`, `xone` in `:Kernel`) SHALL NOT hold a release: the
workflow SHALL leave such a build out and name it.
Verified by: obs-release-test.sh; runs, 2026-12-25 (release-flow.md "First release").

#### Scenario: A build failed
- **WHEN** one package's build in `:Kernel` failed
- **THEN** the workflow releases nothing and reports that package

#### Scenario: An optional controller KMP failed
- **WHEN** xone's build in `:Kernel` failed and the other builds settled with changes
- **THEN** the workflow tests and releases the other changes
- **AND** it names xone as left out
- **AND** `:Release` keeps the xone build it had, if any

#### Scenario: Nothing new
- **WHEN** every package in the build projects matches `:Release`
- **THEN** the workflow ends with nothing to release

### Requirement: The release test covers install, Secure Boot and update
The release test SHALL install the installer's package set from the candidate on a
Tumbleweed system with Secure Boot on. It enrolls the signing certificate and boots
kernel-cachyos, then checks the KMPs load and SDDM and Plasma start. It SHALL also update a
system installed from the current `:Release` to the candidate, with no question and no
vendor change.
Verified by: tests/release/ci-vm-test.sh, host and runner, 2026-12-25 (release-flow.md).

#### Scenario: Fresh install of the candidate
- **WHEN** the test installs the candidate under Secure Boot and reboots after enrollment
- **THEN** the running kernel is kernel-cachyos with Secure Boot on
- **AND** each installed `*-kmp-cachyos` module loads, or fails only with "No such device"
- **AND** xpadneo's and xone's KMPs are installed when the candidate has a build for its kernel, and a note names any that are missing
- **AND** SDDM's login screen comes up and a Plasma session starts

#### Scenario: Update from the last release
- **WHEN** a system installed from `:Release` runs `zypper -n dup` with the candidate as its Varanus repo
- **THEN** the update ends with exit 0 and no question
- **AND** no installed package changes vendor
