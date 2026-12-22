# Spec Delta

## MODIFIED Requirements

### Requirement: Key changes are caught
A scheduled check SHALL fail, at least weekly, when a vendor repo is signed by a key Varanus
doesn't ship, when the vendor publishes a key Varanus doesn't ship, when a shipped key
expires within 90 days, or when the vendor's published `.repo` file differs from the copy
Varanus ships. This SHALL cover the keys the ISO carries and the keys the first-boot helper
ships (Packman, NVIDIA).
Verified by: `tests/installer/vendor-keys-test.sh`, 7 pass on 2026-12-17 (passes as shipped; fails
with the window past a key's expiry, a key file removed, a changed `.repo` line, a folder with
no URLs); on GitHub, `vendor-keys.yml` manual run 50049903395 passed on 2026-12-17. The
helper's keys: `tests/installer/vendor-keys-test.sh`, 13 pass on 2026-12-22 (Packman and
NVIDIA pass as shipped; `--days 120` names Packman's key and 2027-03-31; an NVIDIA key file
removed). Not yet: a `vendor-keys.yml` run with the helper's keys (task 2.3).

#### Scenario: Vendor adds a key
- **WHEN** a vendor's published key file has a key the ISO doesn't carry
- **THEN** the next scheduled check fails and names the vendor and the key

#### Scenario: Key close to expiry
- **WHEN** a shipped vendor key expires within 90 days
- **THEN** the next scheduled check fails and names the key and its expiry date

#### Scenario: Helper key close to expiry
- **WHEN** the Packman key the first-boot helper ships expires within 90 days
- **THEN** the next scheduled check fails and names the key and its expiry date

#### Scenario: Vendor changes its repo file
- **WHEN** a vendor's published `.repo` file differs from the copy the ISO carries
- **THEN** the next scheduled check fails and names the vendor

#### Scenario: Nothing changed
- **WHEN** every vendor repo is signed by a shipped key, the vendors publish no other keys and the same `.repo` files, and no shipped key expires within 90 days
- **THEN** the check passes
