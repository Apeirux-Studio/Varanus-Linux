# Spec Delta

## Purpose
How a Varanus system with an NVIDIA GPU gets NVIDIA's driver: offered only where it applies,
installed from NVIDIA's repo with a pinned key, with the kernel module built for the
running Varanus kernel.

## ADDED Requirements

### Requirement: Offered only for supported NVIDIA GPUs
The helper SHALL offer the NVIDIA driver only when the system has an NVIDIA display controller
that the open G07 kernel module supports. With an older NVIDIA GPU it SHALL say that Varanus
keeps the built-in open driver for it and offer nothing to install. With no NVIDIA GPU it
SHALL NOT mention NVIDIA.
Verified by: `tests/varanus-firstboot/state-test.py`, 27 pass on 2026-12-22 (detection with sample
sysfs trees: no NVIDIA, Pascal, Turing, Ampere, Intel plus NVIDIA, NVIDIA audio only);
`tests/varanus-firstboot/ui-test.py`, 21 pass on 2026-12-22 (window texts: no NVIDIA box with no
GPU, the "older" text and no button for Pascal). Not yet: real GPUs (task 5.3, hardware).

#### Scenario: No NVIDIA GPU
- **WHEN** the system has only AMD or Intel graphics
- **THEN** the helper doesn't mention NVIDIA

#### Scenario: GPU too old for the open module
- **WHEN** the only NVIDIA GPU is older than Turing (GeForce GTX 10 series or earlier)
- **THEN** the helper explains the GPU keeps the built-in open driver and offers no install

#### Scenario: Supported GPU
- **WHEN** the system has a Turing or newer NVIDIA GPU and NVIDIA's driver isn't installed
- **THEN** the helper offers the NVIDIA driver

### Requirement: NVIDIA's repo with the pinned key
Picking the NVIDIA offer SHALL add NVIDIA's Tumbleweed repo and SHALL trust it only with the
key whose fingerprint Varanus pins, with no key question. If the repo is signed by another
key, nothing from it SHALL be installed and the helper SHALL say so.
Verified by: `tests/varanus-firstboot/root-test.sh`, 42 pass on 2026-12-22 (NVIDIA's repo added
and read with no key question, root helper only). Not yet: a repo signed by another key for
NVIDIA (the same code path as Packman's, tested there).

#### Scenario: Pinned key
- **WHEN** the user picks the NVIDIA offer
- **THEN** NVIDIA's repo is added and read with no key question

### Requirement: The user accepts NVIDIA's license
Before the NVIDIA install, the helper SHALL show the text of NVIDIA's license that NVIDIA's
packages carry, and SHALL install NVIDIA's packages only after the user accepted it. Without
that acceptance it SHALL change nothing.
Verified by: `tests/varanus-firstboot/root-test.sh`, 42 pass on 2026-12-22 (without
`--accept-license` exit 8, no key added; with it, no license question);
`tests/varanus-firstboot/ui-test.py`, 21 pass on 2026-12-22 (install button off until the
license is loaded and the box ticked, then the helper gets `--accept-license`);
`state-test.py`, 33 pass (license text from NVIDIA's susedata format, repomd signature by the
pinned key only). The window read the live text (5,723 characters) from NVIDIA's signed repo
on 2026-12-22.

#### Scenario: License not accepted
- **WHEN** the user hasn't ticked "I accept NVIDIA's license"
- **THEN** the NVIDIA install can't be started, and no NVIDIA repo, key or package is added

#### Scenario: License accepted
- **WHEN** the user ticks "I accept NVIDIA's license" and starts the NVIDIA install
- **THEN** NVIDIA's packages are installed with no license question

### Requirement: Driver for the Varanus kernel
Picking the NVIDIA offer SHALL install NVIDIA's G07 userspace, the open kernel module built
for kernel-cachyos when that kernel is installed, and switcheroo-control, then SHALL tell the
user to restart.
Verified by: not yet (task 4.2 checks packages only, in a VM with no NVIDIA GPU; the driver
loading needs hardware).

#### Scenario: Install on a Varanus system
- **WHEN** the NVIDIA offer finished on a system with kernel-cachyos
- **THEN** `varanus-nvidia` and `nvidia-open-driver-G07-signed-kmp-cachyos` are installed and the helper asks for a restart

### Requirement: Secure Boot key reminder
With Secure Boot on, when the Varanus signing certificate isn't enrolled yet, the helper SHALL
tell the user after the NVIDIA install that the driver loads only after enrolling it, and name
`sudo varanus-secureboot`.
Verified by: not yet (task 4.2 VM test with Secure Boot on and off).

#### Scenario: Certificate not enrolled
- **WHEN** the NVIDIA offer finished with Secure Boot on and the certificate flagged by `varanus-secureboot`
- **THEN** the helper's message names `sudo varanus-secureboot`

#### Scenario: Secure Boot off
- **WHEN** the NVIDIA offer finished with Secure Boot off
- **THEN** the helper asks only for a restart
