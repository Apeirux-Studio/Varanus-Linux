# Spec Delta

## MODIFIED Requirements

### Requirement: Key changes are caught
At least weekly, a scheduled check SHALL fail when a vendor repo is signed by, or the vendor
publishes, a key Varanus doesn't ship, when a shipped key expires within 90 days, or when the
vendor's `.repo` file differs from Varanus' copy. It SHALL cover the ISO's and the first-boot
helper's keys (Packman, NVIDIA).
Verified by: `tests/installer/vendor-keys-test.sh` (2026-12-22; docs/research/packman.md);
`vendor-keys.yml` run 50049903395, 2026-12-17. Not yet: one with the helper's keys (task 2.3).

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
