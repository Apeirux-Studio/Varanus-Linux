# Proposal

## Why

On a machine with several disks, the installer quietly preselects the first disk and erases it
unless the user opens the Storage page (`tests/installer/disk-choice-exp.sh`, 2026-12-28, ISO
Build7.2, Agama 26). The overview only says "Use device vda (40 GiB) · Potential data loss", and
Install works without visiting Storage. Agama already offers what other distros do: pick the
disk, erase it or shrink partitions, or partition by hand. But nothing makes the user look.
Stock Agama can't block Install until a disk is picked: a profile drive that matches no disk
gives "Invalid storage settings" with only a reset, which drops our settings. The user chose a
notice and a multi-disk test (2026-12-28). They declined smarter preselection and an upstream
request for now.

## What Changes

- When the live system sees more than one disk it could install to, the installer shows a
  Varanus notice over Agama's page at startup. The notice names the disk Agama picked (model,
  size, what's on it), says that disk will be erased, and says where to change it (Storage →
  ⋯ → Change target disk, Actions on current content, Details).
- With one disk, nothing new is shown.
- `tests/installer/agama-vm-test.sh` gets a several-disks mode. Data disks come before the
  target. The run checks the notice, installs to a disk that isn't first, and checks that the
  other disks are byte-for-byte unchanged.
- Storage behavior is otherwise unchanged: Agama's proposal, its UI, and our `compress=zstd:1`
  on `/` (kept when the user changes the disk in the UI, seen 2026-12-28).

## Capabilities

### New Capabilities
- `installer-storage`: what the installer does with the machine's disks: which one it
  proposes, what it tells the user before it erases anything, and that the user can change it.

### Modified Capabilities
(none)

## Impact

- Package `varanus-installer` (`installer/load-profile`, maybe a new helper next to it) in
  `home:johnny_swingdice:Varanus:Core`; the ISO `agama-installer:Varanus_KDE` in `:Images`
  picks it up once released.
- Tests: `tests/installer/agama-vm-test.sh` (new mode), `tests/installer/disk-choice-exp.sh`
  (the experiment).
- Docs: `docs/research/installer.md` "Several disks" (findings), and
  `daily-driver-checklist.local.md` (private) loses its "unplug the other disks" advice once
  this ships.
- Relies on decisions.md "Installer" (stock Agama, our product file, profile and post script)
  and "Installer post script". It doesn't need a new decision. The notice uses the same Agama
  question mechanism as the MOK notice (decisions.md "kernel-cachyos MOK enrollment").
