# Spec Delta

## MODIFIED Requirements

### Requirement: A vendor repo never blocks the install
The installer SHALL NOT load a vendor repo before or during the package install. It SHALL add one
only for a picked app of that vendor, installed after the system's own packages, and try a failed
install again before giving up. If it still fails, the install SHALL finish, keep the vendor's repo
and keys, and name the missing app and its install command.
Verified by: `vendor-post-test.sh`, `agama-vm-test.sh` (2026-12-27; installer-app-selection.md).
Not traced: no contact with an unpicked vendor.

#### Scenario: Vendor app not picked
- **WHEN** the user installs without picking any of a vendor's apps
- **THEN** the installer never contacts the vendor's server, and the target has no repo and no key of that vendor

#### Scenario: Vendor server down
- **WHEN** the user picked a vendor's app and the vendor's server can't be reached
- **THEN** the install finishes, the vendor's app is not installed, and the installer shows a notice naming the app and the `zypper install` command for it

#### Scenario: Short fault on the first try
- **WHEN** the user picked a vendor's app and its first install try fails for a fault that is gone by a later try
- **THEN** the app is installed, from the vendor's repo, with no notice

#### Scenario: A Tumbleweed repo fails to refresh
- **WHEN** the user picked a vendor's app, the vendor's server is up, and a Tumbleweed repo of the target can't be refreshed (for example a mirror that lacks a file of the new snapshot)
- **THEN** the app is installed, because its dependencies from Tumbleweed were installed with the system (the app's installer choice requires them); if the app needs a Tumbleweed package that wasn't, the install finishes as for "Vendor server down"
