# Spec Delta

## Purpose

How kernel-cachyos updates reach an installed Varanus system, and how `zypper purge-kernels`
removes the builds that are no longer needed, as it does for Tumbleweed's own kernels.

## ADDED Requirements

### Requirement: purge-kernels removes old kernel-cachyos builds
While a kernel-cachyos runs, `zypper purge-kernels` SHALL remove the kernel-cachyos builds that
libzypp's `multiversion.kernels` doesn't keep (by default the latest, the one before and the
running one), with their KMPs, as it does for kernel-default. It SHALL never remove the running
kernel. Secure Boot on or off makes no difference.
Verified by: stubs, `tests/kernel-cachyos/purge-test.sh` (2026-12-26, kmp.md "kernel-cachyos
version fix"); OBS RPMs not yet (task 4.2).

#### Scenario: Three versions, newest running
- **WHEN** kernel-cachyos 7.4.1, 7.4.2 and 7.4.3 are installed, 7.4.3 runs, and `zypper purge-kernels` runs
- **THEN** 7.4.1 is removed with its KMPs, and 7.4.2 and 7.4.3 stay

#### Scenario: Running an older version
- **WHEN** kernel-cachyos 7.4.1 to 7.4.4 are installed, 7.4.1 runs, and `zypper purge-kernels` runs
- **THEN** 7.4.2 is removed, and 7.4.1 (running), 7.4.3 and 7.4.4 stay

#### Scenario: Builds from before the fix
- **WHEN** a system has kernel-cachyos 7.4.0.4 and 7.4.0.5 (the old version form) and 7.4.1 and 7.4.2, 7.4.2 runs, and `zypper purge-kernels` runs
- **THEN** both 7.4.0.x builds are removed, and 7.4.1 and 7.4.2 stay

### Requirement: Kernel updates arrive with the system's updates
A kernel-cachyos build with a newer kernel version, or a newer CachyOS tag of the same kernel
version, SHALL be installed by `zypper up` and `zypper dup` next to the running kernel, with no
question. This SHALL hold for the first update from the old version form (7.4.0.x) to 7.4.1.
Verified by: stubs, `tests/kernel-cachyos/purge-test.sh` (2026-12-26, kmp.md "kernel-cachyos
version fix"); OBS RPMs not yet (task 4.2).

#### Scenario: From the old version form
- **WHEN** a system with kernel-cachyos 7.4.0.5 runs `zypper dup` and 7.4.1 is in its repo
- **THEN** 7.4.1 is installed next to 7.4.0.5, with no question

#### Scenario: A CachyOS re-tag of the same kernel version
- **WHEN** a system with the build of cachyos-7.4.1-1 runs `zypper up` and the build of cachyos-7.4.1-2 is in its repo
- **THEN** the new build is installed next to the old one, with its own uname
