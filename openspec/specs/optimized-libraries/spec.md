# optimized-libraries Specification

## Purpose

How an installed Varanus system gets the CPU-optimized copies of its libraries
(Tumbleweed's `<pkg>-x86-64-vN` glibc-hwcaps packages), although Recommends and Supplements
are off, and keeps getting them as packages change.

## Requirements

### Requirement: The system lists the copies it could use
`varanus-hwcaps` SHALL list each copy that is in an enabled repo, is not installed, belongs
to an installed package, and is for a glibc-hwcaps level the CPU supports. It SHALL change
nothing and work for any user, from the repo data last refreshed.
Verified by: `tests/varanus-update/finder-test.sh` and `tw-test.sh` (2026-12-29); hwcaps.md "varanus-hwcaps and the reminder".

#### Scenario: Copies missing
- **WHEN** `libzstd1` is installed, `libzstd1-x86-64-v3` is not, and the CPU supports x86-64-v3
- **THEN** `varanus-hwcaps` lists `libzstd1-x86-64-v3`
- **AND** no package is installed or removed

#### Scenario: Package not installed
- **WHEN** a repo has `libfoo-x86-64-v3` and `libfoo` is not installed
- **THEN** `varanus-hwcaps` does not list `libfoo-x86-64-v3`

#### Scenario: Nothing missing
- **WHEN** every installed package that has a copy for a supported level has it installed
- **THEN** `varanus-hwcaps` says nothing is missing and exits 0

### Requirement: Only levels the CPU supports
The copies listed and installed SHALL be only those for levels the CPU supports, as glibc
reports them. If the level can't be determined, `varanus-hwcaps` SHALL say so, list and
install nothing, and exit 0.
Verified by: `tests/varanus-update/finder-test.sh` (2026-12-29, stub loader); hwcaps.md "varanus-hwcaps and the reminder".

#### Scenario: v4 copy on a v3 CPU
- **WHEN** a repo has `libfoo-x86-64-v4`, `libfoo` is installed, and the CPU supports x86-64-v3 but not x86-64-v4
- **THEN** `varanus-hwcaps` does not list `libfoo-x86-64-v4`

#### Scenario: v4 copy on a v4 CPU
- **WHEN** the same system runs on a CPU that supports x86-64-v4
- **THEN** `varanus-hwcaps` lists `libfoo-x86-64-v4`

#### Scenario: Level unknown
- **WHEN** glibc's loader output is missing or not recognized
- **THEN** `varanus-hwcaps install` installs nothing and says why

### Requirement: The listed copies can be installed in one step
`varanus-hwcaps install`, run as root, SHALL refresh the repos and install every copy it
would list, in one zypper transaction. Afterwards `varanus-hwcaps` SHALL list nothing.
Verified by: `tests/varanus-update/finder-test.sh` and `tw-test.sh` (2026-12-29); hwcaps.md "varanus-hwcaps and the reminder".

#### Scenario: Install
- **WHEN** root runs `varanus-hwcaps install` while copies are missing
- **THEN** one zypper transaction installs them
- **AND** `varanus-hwcaps` then says nothing is missing

#### Scenario: Not root
- **WHEN** a user other than root runs `varanus-hwcaps install`
- **THEN** nothing is installed and the message says to run it with sudo

### Requirement: A locked copy is left alone
A copy that matches a zypper lock SHALL NOT be listed as missing, installed, or counted by
the reminder, so a user can opt out of one copy or of all.
Verified by: `tests/varanus-update/finder-test.sh` (2026-12-29); hwcaps.md "For the finder", "varanus-hwcaps and the reminder".

#### Scenario: One copy locked
- **WHEN** the user ran `zypper addlock libzstd1-x86-64-v3` and that copy is missing
- **THEN** `varanus-hwcaps install` does not install it and installs the other missing copies

#### Scenario: All copies locked
- **WHEN** the user ran `zypper addlock '*-x86-64-v*'`
- **THEN** `varanus-hwcaps` lists nothing and the reminder stays silent

### Requirement: A reminder after package changes
After a zypper transaction, the system SHALL print, in zypper's output, how many copies are
missing and the command that installs them. It SHALL print nothing when none are missing,
and SHALL NOT install or remove anything itself.
Verified by: `tests/hwcaps/reminder-channel.sh` and `tests/varanus-update/reminder-test.sh` (2026-12-29); hwcaps.md "Reminder", "varanus-hwcaps and the reminder".

#### Scenario: Library installed later
- **WHEN** the user runs `zypper install` for a package that brings `libFLAC++11`, and `libFLAC++11-x86-64-v3` exists
- **THEN** zypper's output ends with a note that one optimized copy is missing and `sudo varanus-hwcaps install`
- **AND** `libFLAC++11-x86-64-v3` is still not installed

#### Scenario: Nothing missing
- **WHEN** a zypper transaction ends and no copy is missing
- **THEN** no reminder is printed

### Requirement: A new install has the copies
A system installed from the Varanus ISO SHALL have, at the first boot, the copy of every
installed package that has one for the CPU's levels, with Secure Boot on or off. If the
copies can't be installed, the install SHALL still finish.
Verified by: `tests/installer/agama-vm-test.sh` (2026-12-29: local RPMs; `NO_HWCAPS_NET=1`; published ISO Build7.5); hwcaps.md "Installer step 6d".

#### Scenario: Default install
- **WHEN** the user installs from the KDE ISO on an x86-64-v3 CPU, with Secure Boot on or off
- **THEN** after the first boot `varanus-hwcaps` says nothing is missing

#### Scenario: No network for the copies
- **WHEN** the copies can't be downloaded during the install
- **THEN** the install finishes and `varanus-hwcaps` lists the missing copies after the first boot

### Requirement: Copies already installed stay installed
Updating a system whose `varanus-base` still required the 38 copies SHALL NOT remove any
installed copy.
Verified by: `tests/varanus-update/upgrade-test.sh` (2026-12-29) and the user's machine (2026-12-29); hwcaps.md "varanus-hwcaps and the reminder", "Update on the user's machine".

#### Scenario: Update from the old varanus-base
- **WHEN** a system with `varanus-base` 0.9.1 and its copies runs `zypper dup` to the new `varanus-base`
- **THEN** every copy installed before is still installed
