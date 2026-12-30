## ADDED Requirements

### Requirement: A failed codecs offer leaves no new Packman repo
When the codecs offer fails after it added Packman's repo, it SHALL remove that repo again,
whether the refresh or the install failed. A Packman repo that was there before the offer
SHALL stay as it was. Packman's pinned key, once imported, MAY stay.
Verified by: `tests/varanus-firstboot/root-test.sh` (2026-12-30; research/firstboot.md).

#### Scenario: Install step fails
- **WHEN** the codecs offer added Packman's repo and the codec install then stops on a dependency problem
- **THEN** the system has no Packman repo afterwards, and no package changed vendor

#### Scenario: Existing Packman repo
- **WHEN** a repo with the alias `packman` was there before the offer and the codec install fails
- **THEN** that repo is still there, unchanged
