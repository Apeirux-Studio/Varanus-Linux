# Design

## Context

Findings (`tests/installer/disk-choice-exp.sh`, 2026-12-28, ISO Build7.2, Agama 26, four virtio
disks: whole-disk btrfs "File Dump", GPT btrfs "Games", GPT ESP + MSR + NTFS, GPT ESP + btrfs):
- With our profile (`installer/profile.json`: one drive, no `search`, `delete: true` on every
  partition), Agama's proposal erases `/dev/vda`, the first disk. `/api/proposal` lists the
  actions ("Delete btrfs on /dev/vda", ...).
- Storage → ⋯ on the device row offers Details (partitions by hand), Change target disk (each disk
  with size and content labels, Windows spotted), and Actions on current content (Remove all
  data, or Keep current data and shrink). The last one is greyed for a whole-disk filesystem,
  where nothing can be kept.
- After Change target disk, `agama config show` names the new disk
  (`search.condition.name`) and keeps `compress=zstd:1`. The proposal touches only that disk.
- A drive that matches no disk (`ifNotFound: "error"`) gives "Invalid storage settings" with only
  "Reset to the default configuration". So stock Agama can't hold Install until a disk is picked.
- The MOK and vendor notices already use `agama questions ask` in the background (an OK dialog
  over the page; `installer/varanus-post.sh` steps 3b and 7).

## Goals / Non-Goals

Goals: on a machine with several disks, the user learns which disk will be erased and where to
change it, before Install. Keep a test that installs to a disk other than the first one.
Non-goals: a different preselection rule, blocking Install, an Agama fork, an upstream request
(the user's choice, 2026-12-28). Partitioning stays Agama's.

## Decisions

D1. `installer/load-profile` starts the notice right after it loads the profile. It's ours, it runs
at every boot of the ISO before the user reaches the page, and it already waits for Agama. A
separate unit would add ordering for no gain. The notice is a helper next to it
(`installer/disk-notice`), started with `setsid -f`: it waits up to 180 s for the proposal, and
the unit runs before agama-autoinstall, which must not wait for that. The helper outlives the
oneshot unit and logs to its journal (seen in the VM, 2026-12-28).

D2. Which disks count: Agama's `candidateDrives` (`/api/system`, the API the web UI reads), minus
read-only drives (`/sys/block/<name>/ro`) and a drive labelled OEMDRV. Agama already leaves out
the install medium (the USB stick and `sr*`; installer.md "Several disks", API fields). A USB
disk that isn't the install medium counts: Agama can install to it, so it's one more disk to
get wrong. Using Agama's list means the notice names the disks Change target disk shows.

D3. Which disk is "picked": read the settled proposal (`/api/proposal` storage `actions` and
`devices`), poll until it has actions (the experiment needed about 20 s after the load), and
take the disk the proposal creates `/` on. The text gives its model, size and the labels or
filesystems on it, as the picker shows them.

D4. The notice is an Agama question (class `varanusDiskNotice`, one OK action), asked in the
background with `setsid -f agama questions ask`, as the MOK notice. With `questions.policy`
"auto" (unattended) Agama answers it at once, so nothing stops (spec scenario "Unattended
install"). A user's later `inst.auto` profile still loads after ours (decisions.md "Installer
post script").

D5. Asked once at startup. If the user changes the disk, the notice isn't asked again: by then
they've seen the Storage page.

D6. Test mode in `tests/installer/agama-vm-test.sh`, `DISKS=several`: two data disks before the
target, made on the host as raw images (`mkfs.btrfs --rootdir` and `mkfs.ext4 -d`, so a marker
file needs no mount; btrfs-progs isn't Tumbleweed tooling, and the tools container lacks it). Their sha256 is taken before and after. The run checks the notice in
`agama questions list` and takes a screenshot, then loads storage that names the target
(the config the UI writes, as read back in the experiment), installs, and boots. The installed
system must be on the target and the data disks' sha256 unchanged.

## Risks / Trade-offs

- A notice is easy to dismiss. It's the most stock Agama allows (see Context). The overview's
  "Potential data loss" line stays.
- Agama's API is internal and can change between Agama versions. Then the loader skips the
  notice (logs it) and never fails the boot. The test catches a missing notice.
- The text is English only, like the MOK notice.
