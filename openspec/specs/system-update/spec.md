# system-update Specification

## Purpose

One command that updates a whole Varanus system: Tumbleweed's distribution upgrade plus the
steps Varanus adds to it, so a user doesn't have to know or remember them.

## Requirements

### Requirement: One command updates the system
`varanus-update` SHALL refresh the repos, run zypper's distribution upgrade with its usual
questions, and then install the missing optimized copies (spec `optimized-libraries`).
Run by a user other than root, it SHALL ask for that user's sudo authorization first.
Verified by: `tests/varanus-update/update-test.sh` (2026-12-29) and the user's machine (2026-12-29); docs/research/hwcaps.md "varanus-hwcaps and the reminder", "Update on the user's machine".

#### Scenario: Update
- **WHEN** a user in `wheel` runs `varanus-update` and answers yes
- **THEN** the repos are refreshed, `zypper dup` runs, and then the missing copies are installed
- **AND** `varanus-hwcaps` then says nothing is missing

#### Scenario: Not authorized
- **WHEN** the user can't authorize with sudo
- **THEN** nothing is refreshed or installed and `varanus-update` exits non-zero

### Requirement: A failed upgrade stops the update
If the distribution upgrade fails or the user declines it, `varanus-update` SHALL NOT run
the later steps, and SHALL exit with zypper's exit code.
Verified by: `tests/varanus-update/update-test.sh` (2026-12-29, answer no; an unresolved problem takes the same exit path, not run on its own); hwcaps.md "varanus-hwcaps and the reminder".

#### Scenario: User answers no
- **WHEN** the user answers no to zypper's question
- **THEN** no copies are installed and `varanus-update` exits with zypper's code

#### Scenario: Problem in the upgrade
- **WHEN** `zypper dup` stops with a dependency problem the user doesn't resolve
- **THEN** no later step runs

### Requirement: The copies step can't fail the update
When the upgrade succeeded and installing the copies fails, `varanus-update` SHALL say so
and exit with the upgrade's own exit code, since the system is updated (a reboot-needed
code stays visible).
Verified by: `tests/varanus-update/update-test.sh` (2026-12-29); hwcaps.md "varanus-hwcaps and the reminder".

#### Scenario: A copy can't be downloaded
- **WHEN** `zypper dup` succeeded and the copies' download fails
- **THEN** `varanus-update` prints that the optimized copies weren't installed and the command to retry
- **AND** exits with the code `zypper dup` returned
