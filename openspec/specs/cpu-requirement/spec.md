# cpu-requirement Specification

## Purpose
Varanus runs only on CPUs that support x86-64-v3. The installer and the package manager
refuse older CPUs with a message that names the requirement, instead of failing later or
installing code that crashes.

## Requirements

### Requirement: Installer refuses a CPU below x86-64-v3
When the installer ISO boots on a CPU below x86-64-v3, the system SHALL NOT start the
graphical installer or an unattended install, and SHALL show a message on the text console
that explains the CPU requirement.
Verified by: `tests/installer/cpu-vm-test.sh` on Build14.3 (QEMU `-cpu IvyBridge`);
docs/research/cpu-check.md "The installer ISO on a CPU below x86-64-v3".

#### Scenario: Old CPU
- **WHEN** the installer ISO boots on a CPU whose top supported level is x86-64-v2
- **THEN** the graphical installer and the unattended install do not start
- **AND** the text console shows the CPU requirement message above the login prompt
- **AND** the boot splash is gone, so the console is visible

#### Scenario: Supported CPU
- **WHEN** the installer ISO boots on an x86-64-v3 or newer CPU
- **THEN** the graphical installer starts as usual

### Requirement: Installer starts when the CPU level can't be read
If the installer can't determine the CPU level (the loader's output is missing or not
recognized), the installer SHALL start as on a supported CPU.
Verified by: `tests/installer/install-test.sh` (container, stub loader).

#### Scenario: Unrecognized loader output
- **WHEN** the CPU check gets loader output it doesn't recognize
- **THEN** no refusal flag is written and the installer starts

### Requirement: Package manager refuses x86-64-v3 packages on older CPUs
On a CPU below x86-64-v3, installing a Varanus meta package SHALL fail in the solver, and
the error SHALL name `varanus-needs-x86-64-v3-cpu`, not an individual v3 package.
Verified by: `tests/cpu-check/arch-gate.sh` (container, `arch = x86_64` simulates the old
CPU); docs/research/cpu-check.md "Readable error under the arch gate".

#### Scenario: Meta package on an old CPU
- **WHEN** a user on a CPU below x86-64-v3 installs `varanus-gaming` or `varanus-base`
- **THEN** zypper reports `nothing provides 'varanus-needs-x86-64-v3-cpu'`

#### Scenario: Meta package on a supported CPU
- **WHEN** a user on an x86-64-v3 CPU installs the same meta package
- **THEN** it resolves and pulls in the v3 packages and the marker

### Requirement: kernel-cachyos refuses an older CPU at install time
Installing kernel-cachyos on a CPU below x86-64-v3 SHALL be refused before any file is
installed, unless `VARANUS_SKIP_CPU_CHECK=1` is set.
Verified by: `tests/cpu-check/vm-test.sh` (QEMU `-cpu IvyBridge` and `-cpu host`) for
`varanus-cpu-check`; docs/research/cpu-check.md "The gate in a VM". Inferred, not tested
with the kernel itself: kernel-cachyos has `Requires(pre): varanus-cpu-check`.

#### Scenario: Old CPU
- **WHEN** `varanus-cpu-check` is installed on a CPU below x86-64-v3
- **THEN** the transaction fails with a message that the CPU doesn't support x86-64-v3

#### Scenario: Override
- **WHEN** the same install runs with `VARANUS_SKIP_CPU_CHECK=1`
- **THEN** the package installs
