## MODIFIED Requirements

### Requirement: Progress and failures are shown
While it works, the helper SHALL show what it is doing. When a step fails (no network, a
server down, a solver problem), it SHALL say which offer failed and why, SHALL keep that offer
listed, and SHALL open again at the next login. If Packman lags a Tumbleweed library, it
SHALL name the library and say to try again later.
Verified by: `vm-test.sh` (2026-12-23, 2026-12-30), `root-test.sh` and `ui-test.py` (2026-12-30); research/firstboot.md.

#### Scenario: No network
- **WHEN** the user picks an offer while the system has no network
- **THEN** the helper says the offer failed because the server couldn't be reached, and offers it again at the next login

#### Scenario: Packman hasn't rebuilt for this Tumbleweed
- **WHEN** the user picks the codecs offer and a Packman codec build needs a shared library that no enabled repo provides
- **THEN** the helper says the codecs weren't set up, names the missing library, says Packman probably hasn't rebuilt its codecs for this Tumbleweed yet and to try again in a day or two, and offers it again at the next login

#### Scenario: Other dependency problem
- **WHEN** the codecs install stops on any other dependency problem
- **THEN** the helper says zypper found a dependency problem and that the log shows zypper's message
