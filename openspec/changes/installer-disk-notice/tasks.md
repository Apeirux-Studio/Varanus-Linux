# Tasks

## 1. Findings

- [ ] 1.1 Rerun `KEEP=1 ISO=... tests/installer/disk-choice-exp.sh`. From `/api/system` (and
  `/api/proposal`), find the fields that tell disks from the install medium, the OEMDRV disk and
  read-only media, and the field naming the disk the proposal puts `/` on. Verify: the fields
  pick out vda to vdd only, and vda as the target
- [ ] 1.2 Add 1.1's fields to docs/research/installer.md "Several disks" (its 2026-12-28
  findings and repro command are already there)

## 2. Notice

- [ ] 2.1 `installer/load-profile`: after the load, poll the proposal, count the disks (D2), and
  with more than one ask the `varanusDiskNotice` question in the background (D3, D4). Log a
  RESULT line; on any API error, log it and carry on. Bump `varanus-installer` (.changes, spec
  comment naming this change). Verify: `tools/check installer`, `tools/local-build installer`
- [ ] 2.2 Fix the package comments that still name `openspec/changes/retry-vendor-install` in
  `installer/varanus-post.sh` (roadmap note: with this package's next bump)

## 3. Test

- [ ] 3.1 `agama-vm-test.sh DISKS=several` (D6). Verify on the stock Agama ISO with
  `LOCAL_RPMS=build-out/installer`: notice listed and screenshot checked, install on the
  third disk, data disks' sha256 unchanged, 0 fail
- [ ] 3.2 Default run (one disk): no `varanusDiskNotice` question. Verify: 0 fail
- [ ] 3.3 Update the spec's "Verified by:" lines

## 4. Shipping

- [ ] 4.1 (user OK: push) Push; `:Core` builds `varanus-installer`, a release run puts it in
  `:Release`. Verify `osc results` and the run's summary
- [ ] 4.2 (user OK) Rebuild the ISO if OBS doesn't (`osc buildhist`); run 3.1 on the published
  ISO. Verify 0 fail
- [ ] 4.3 Drop the "unplug the other disks" step from `daily-driver-checklist.local.md`
