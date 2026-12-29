# Tasks

## 1. Findings first

- [x] 1.1 Reminder channel (D6): in a throwaway container, a probe commit plugin that prints at
  `COMMITEND`, and a probe package with `%transfiletriggerin` on `/usr` that echoes. Run `zypper
  install` of a small package and see which text zypper shows, and where. Pick D6's mechanism
  and record it in docs/research/hwcaps.md "Reminder". Verify: the test prints
  `[plugin] -> shown/not shown`, `[trigger] -> shown/not shown`
- [x] 1.2 Lock file (D5): `zypper addlock libzstd1-x86-64-v3`, `zypper addlock '*-x86-64-v*'`,
  then read `/etc/zypp/locks`. Record the keys and match types in hwcaps.md. Verify: in
  `tests/hwcaps/test.sh`, one result line per lock form
- [x] 1.3 `zypper dup` exit code when the user answers no, on an image with updates pending
  (D8). Verify: in `tests/hwcaps/test.sh`, `[dup, answer n] -> <code>`
- [x] 1.4 All 122 copies follow D3 (name `<pkg>-x86-64-v3`, Supplements naming `<pkg>` and the
  pattern), read through `python3-solv` from the zypp cache. Verify: in `tests/hwcaps/test.sh`,
  `[copies matching D3] -> 122/122`, or each exception listed in hwcaps.md

## 2. Finder and `varanus-hwcaps`

- [x] 2.1 `/new-package` `varanus-update` in `update/` (`:Core`, noarch, Requires `zypper`,
  `/usr/bin/python3`, `python3-solv`). Verify: `tools/check update`, `tools/local-build update`
- [x] 2.2 The finder module (D2 to D5) and `varanus-hwcaps` (D9). Verify:
  `tests/varanus-update/finder-test.sh` (container, a local repo with fake `libfoo-x86-64-v3` and
  `-v4` copies and a stub loader): the spec `optimized-libraries` scenarios for listing, levels,
  level unknown, locks, not root, and install leaves nothing missing
- [x] 2.3 Against real Tumbleweed: install the built RPM in a container with onlyRequires and the
  hwcaps pattern. Verify: `varanus-hwcaps` lists the same 17 as `tests/hwcaps/test.sh`, then
  `install` and the list is empty

## 3. Reminder and `varanus-update`

- [x] 3.1 The reminder by 1.1's mechanism (D6), 5 s limit, never failing the transaction.
  Verify: `tests/varanus-update/reminder-test.sh`. `zypper install libFLAC++11` shows the note
  with the count. A run with nothing missing shows none. A run with a broken solv cache still
  exits 0
- [x] 3.2 `varanus-update` (D8). Verify: `tests/varanus-update/update-test.sh` (container): copies
  installed after `dup`, answer no stops before the copies, a failing copies step keeps `dup`'s
  code, not root re-runs through sudo
- [x] 3.3 User doc: `docs/user/updating.md` (what `varanus-update` and `varanus-hwcaps` do, how
  to lock copies). Verify: each command in it runs as written in the container of 3.2

## 4. Base, drift job, installer

- [x] 4.1 `varanus-base`: drop the 38 hwcaps Requires and their comment, add
  `Requires: varanus-update`, bump. Verify: `tools/check base`, `tools/local-build base`,
  `tests/varanus-base/install-test.sh`
- [x] 4.2 `installer/varanus-post.sh` step 6d (D7), `varanus-installer` bump. Verify:
  `tools/check installer`, `tests/installer/agama-vm-test.sh` with
  `LOCAL_RPMS=build-out/installer` and the local `varanus-update`/`varanus-base`: a new check
  "hwcaps: nothing missing", Secure Boot on and `SECUREBOOT=0`, 0 fail
- [x] 4.3 Same run with the network cut during step 6d (a mirror that drops the copies). Verify:
  install finishes, `RESULT hwcaps FAIL` in the post log, the copies listed after boot
- [x] 4.4 `tools/recommends-drift` drops the hwcaps report (D10). Verify:
  `tools/recommends-drift --from <saved solve>` has no hwcaps section and reports nothing new

## 5. Upgrade path

- [x] 5.1 Container with `varanus-base` 0.9.1 from `:Release` and its copies, then `dup` with the
  local new `varanus-base` and `varanus-update`. Verify: every copy still installed, and what
  `zypper packages --unneeded` says about them recorded in hwcaps.md (Risks)
- [x] 5.2 Removing a library removes its copy, and a library version bump (an older/newer local
  pair) leaves no orphan copy. Verify: result lines in `tests/varanus-update/finder-test.sh`

## 6. Shipping

- [ ] 6.1 (user OK: push) Push. `:Core` builds `varanus-update`, `varanus-base` and
  `varanus-installer`, and one release run puts them in `:Release`. Verify `osc results` and
  the run's summary
- [ ] 6.2 (user OK) Rebuild the ISO if OBS doesn't (`osc buildhist`). Run 4.2 on the published
  ISO. Verify 0 fail
- [ ] 6.3 (hardware) On the user's machine: `sudo varanus-update`, then `varanus-hwcaps` says
  nothing is missing, and the old `libcodec2-1_2` copy gap is gone. Then clear the "unneeded"
  mark the 0.9.1 copies get (user's choice, 2026-12-29):
  `sudo zypper in -f $(rpm -qa --qf '%{NAME}\n' '*-x86-64-v[0-9]')`, and
  `zypper packages --unneeded` names no copy. Verify by the user's output
- [ ] 6.4 Update the specs' "Verified by:" lines, docs/research/hwcaps.md with 2.3 to 5.2's
  results, the roadmap (bump b done), and docs/system-config.md if it lists the copies

## Workflow follow-up

- Archive the change (`/opsx:archive`) after 6.4.
