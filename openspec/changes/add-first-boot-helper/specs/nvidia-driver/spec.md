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
Verified by: `tests/varanus-firstboot/vm-nvidia-test.sh`, 64 pass on 2026-12-23, packages only
(installed system, a sample Turing sysfs tree, the offer through the window: with Secure Boot
on and the certificate enrolled, and with Secure Boot off, it installs `varanus-nvidia`,
NVIDIA's G07 userspace 620.85.02, the cachyos KMP 620.85.02_k7.3.8_1 with `nvidia.ko` signed by
the enrolled OBS certificate, and switcheroo-control, then asks only for a restart). Not yet:
the driver loading (hardware, task 5.3).

#### Scenario: Install on a Varanus system
- **WHEN** the NVIDIA offer finished on a system with kernel-cachyos
- **THEN** `varanus-nvidia` and `nvidia-open-driver-G07-signed-kmp-cachyos` are installed and the helper asks for a restart

### Requirement: Waits for the signing certificate under Secure Boot
With Secure Boot on, while the Varanus signing certificate isn't enrolled (flagged by
`varanus-secureboot`, or queued but not yet confirmed in MokManager), the helper SHALL NOT
install NVIDIA's driver: it SHALL tell the user to run `sudo varanus-secureboot`, restart and
confirm the enrollment, and SHALL offer no install. The root helper SHALL refuse the NVIDIA
install in that state before any change. Once the certificate is enrolled, the helper SHALL
offer the NVIDIA driver again.
Verified by: `tests/varanus-firstboot/state-test.py`, 46 pass on 2026-12-23 (flag, the queued
list, `MokNew` with the certificate, another certificate, Secure Boot off); `ui-test.py`, 24
pass (box texts, no license or button while waiting, the helper's refusal); `root-test.sh`, 51
pass (exit 9, nothing added: flagged, `MokNew`, the queued list);
`tests/varanus-firstboot/vm-nvidia-test.sh`, 64 pass on 2026-12-23 (installed system, Secure
Boot on: a throwaway certificate flagged, then queued by `sudo varanus-secureboot`; the window
at login has the enroll text and no install button, the root helper refuses with nothing
added; after `mokutil --revoke-import` it is flagged again).

#### Scenario: Certificate flagged
- **WHEN** Secure Boot is on and `varanus-secureboot` flagged the certificate
- **THEN** the NVIDIA box names `sudo varanus-secureboot` and has no install button, and no NVIDIA repo, key or package is added

#### Scenario: Certificate queued, not yet confirmed
- **WHEN** the user ran `sudo varanus-secureboot` and hasn't restarted to confirm the enrollment
- **THEN** the NVIDIA box asks for a restart and the confirmation, and has no install button

#### Scenario: Certificate enrolled
- **WHEN** Secure Boot is on and the certificate is enrolled
- **THEN** the helper offers the NVIDIA driver, and after the install asks only for a restart

#### Scenario: Secure Boot off
- **WHEN** the NVIDIA offer finished with Secure Boot off
- **THEN** the helper asks only for a restart
