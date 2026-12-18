# Spec Delta

## ADDED Requirements

### Requirement: File search indexes names, not content, by default
For a user who hasn't changed it, Plasma's file search SHALL index file names and SHALL NOT
read file content. Search by name SHALL keep working. A user who turns content indexing on in
the File Search settings SHALL get it, with no install, and updates SHALL NOT turn it off
again. Files Baloo already indexed by name SHALL get their content when they change or when the
user rebuilds the index (`balooctl6 purge`), as the release notes for this default say. Removing a default app SHALL NOT turn content indexing back on.
Verified by: `tests/installer/agama-vm-test.sh` `baloo_check` (New user; full install from
the published repos, Secure Boot on and off, 2026-12-18); `tests/varanus-desktop-kde/install-test.sh`
(the vendor file and a user's `only basic indexing=false` winning); VM by hand, docs/research/baloo.md
"Plasma's File Search page" (User turns content indexing on, with a package reinstall standing
in for `zypper dup`). Default app removed: the install test's `zypper rm kate` removes only
kate, kate-plugins and varanus-desktop-kde, so `varanus-desktop-kde-settings` and its
`baloofilerc` stay (2026-12-18).

#### Scenario: New user
- **WHEN** a new user logs in and Baloo has finished its first pass over `$HOME`
- **THEN** a file in `~/Documents` is found by its name and not by a word inside it

#### Scenario: User turns content indexing on
- **WHEN** the user turns on file content indexing in Plasma's File Search settings
- **THEN** a word inside a file in `~/Documents` created or changed after that finds that file, after `balooctl6 purge` so does a word inside a file from before, and both still do after a `zypper dup`

#### Scenario: Default app removed
- **WHEN** the user runs `zypper rm kate`, which also removes varanus-desktop-kde
- **THEN** file search still indexes names only

### Requirement: File search skips game folders
Plasma's file search SHALL NOT index the folders games are installed in: `~/Games` (Lutris and
Heroic), and Steam's, Lutris', Bottles', Heroic's and Wine's own folders, native and Flatpak,
even if the user turns on hidden-folder indexing. A user SHALL be able to remove a folder from
that list in the File Search settings, and their list SHALL win over later updates.
Verified by: `tests/installer/agama-vm-test.sh` `baloo_check` (Game installed in ~/Games, with
a test file standing in for a game; full install, Secure Boot on and off, 2026-12-18);
`tests/baloo/test.sh` (Hidden folders turned on; Existing install updated, in a container);
VM, docs/research/baloo.md "In a Plasma session" (Existing install updated: `gamer`'s 0.2.0
index) and "Plasma's File Search page" (User edits the list, with a package reinstall standing
in for `zypper dup`).

#### Scenario: Game installed in ~/Games
- **WHEN** a user installs a game with Lutris into `~/Games` and Baloo runs
- **THEN** no file under `~/Games` is in the index

#### Scenario: Hidden folders turned on
- **WHEN** the user turns on hidden-folder indexing and Steam has games in `~/.local/share/Steam`
- **THEN** no file under `~/.local/share/Steam` is in the index

#### Scenario: User edits the list
- **WHEN** the user removes `~/Games` from the excluded folders in the File Search settings
- **THEN** Baloo indexes `~/Games` for that user, and still does after a `zypper dup`

#### Scenario: Existing install updated
- **WHEN** a system installed before this change, whose user never changed Baloo's settings, runs `zypper dup`
- **THEN** from the user's next login, files under game folders leave the index and files changed after that are indexed by name only
