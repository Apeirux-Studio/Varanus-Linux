# package-dependencies Specification

## Purpose
On Varanus, zypper installs only hard dependencies, so a package the user removes stays
removed. Varanus packages declare everything they need as Requires.

## Requirements

### Requirement: Recommends are not installed
zypper SHALL NOT install a package's Recommends, through a vendor setting that ships in
`/usr/etc/zypp/zypp.conf.d/` and doesn't edit `/etc/zypp/zypp.conf`.
Verified by: `tests/varanus-settings/install-test.sh` (container; htop no longer pulls
strace); docs/research/pattern-reinstall.md and recommends-update.md (removed packages
stay removed through `dup` and `up` only with this setting).

#### Scenario: Package with a Recommends
- **WHEN** a user installs htop, which recommends strace
- **THEN** strace is not installed

#### Scenario: Removed package after an update
- **WHEN** the user removed a recommended package and the recommending package is updated
- **THEN** the removed package is not installed again

### Requirement: The user can turn Recommends back on
A drop-in of the user's in `/etc/zypp/zypp.conf.d/` SHALL override the Varanus setting.
Verified by: not yet. Based on libzypp's UAPI.6 config merge
(docs/research/pattern-reinstall.md, docs/research/tw-defaults.md); not tested.

#### Scenario: Override
- **WHEN** the user adds `/etc/zypp/zypp.conf.d/50-varanus.conf` with `solver.onlyRequires = false`
- **THEN** zypper installs Recommends again
