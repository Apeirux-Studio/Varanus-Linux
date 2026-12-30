# Tasks

## 1. Facts

- [x] 1.1 `tests/installer/agama-vm-test.sh`: a `TIMEZONE=<zone>` input that adds
  `l10n.timezone` to the test settings (beside `LOCALE`). Add a test-only post script, run
  before varanus-post, that logs `agama config show | jq .l10n` and `ls -l /mnt/etc/localtime`.
  Run it twice on the published ISO: default, and `TIMEZONE=Europe/Berlin` (the "picked the
  default" case). Also run `TIMEZONE=America/Chicago` if the second run doesn't settle it.
  Verify: docs/research/installer.md "Time zone" gets a table row for each fact marked
  "not yet" in design.md "Context" (config after the install, link present at post time),
  with the command. Note that a profile load stands in for the web UI's pick. If the config
  can't tell picked from unpicked, stop and take it back to the user (design.md "Risks").

## 2. Installer

- [x] 2.1 `installer/varanus-post.sh`: step 1b writes the marker when `.l10n.timezone` is
  absent, with the zone from `/mnt/etc/localtime` or the `Europe/Berlin` fallback. Add the
  header line and a `RESULT timezone` line (design.md D1). Verify: `tools/check installer`.
- [x] 2.2 A post-script test in the style of `tests/installer/post-grub-test.sh`: a fake
  `agama` that prints a config with and without `l10n.timezone`, a `/mnt` tree with and
  without `etc/localtime`. Check the marker's presence, content and mode 0644. Verify: the new
  test passes with 0 fail, and its run command is in its header and in installer.md.
- [x] 2.3 `installer/varanus-installer.spec`: 0.4.0 to 0.5.0, `.changes` entry. Verify:
  `tools/check installer`, `tools/local-build installer`.

## 3. Varanus Setup

- [x] 3.1 `firstboot/varanus_firstboot.py`: the marker path, `current_zone()` (reads the
  `/etc/localtime` link), `timezone_state()`, `system_state()["timezone"]`, `offers_left()`
  listing `timezone` when the marker zone equals the current one (design.md D2). Add the
  `zone.tab` and `iso3166.tab` readers and `zones_for_country()` (design.md D5). Paths are
  parameters, so tests can pass sample trees. Verify: `tests/varanus-firstboot/state-test.py`
  gains cases for no marker, marker equal, marker different, marker with an unreadable link,
  `DK` → `Europe/Copenhagen`, `US` → 29 zones with `America/New_York` first, `XX` → none, and
  a zone missing from the system's list dropped. All pass.
- [x] 3.2 `firstboot/root`: the `timezone` verb with `--set ZONE` or `--keep` (exactly one),
  as in design.md D3. Verify: `tests/varanus-firstboot/root-test.sh` gains cases: an unknown
  zone exits 2 and leaves `/etc/localtime` and the marker; `--keep` removes the marker and
  exits 0, and a second `--keep` exits 0; `--set` with no timedated (the container has none)
  fails with `!!`, and the marker stays. The set path itself is checked in task 4.1. All pass.
- [x] 3.3 `firstboot/varanus-firstboot`: the Time zone box, Detect in a thread, Set, Keep,
  texts and `OFFER_NAME` (design.md D5, D6). The intro widens. Verify:
  `tests/varanus-firstboot/ui-test.py` gains cases with a fake root helper and a fake lookup:
  the box is hidden without the offer; Detect `DK` selects `Europe/Copenhagen` and starts no
  root command; Detect `US` lists only US zones, New York selected; a network error and
  `Unknown` keep the selection and show their text; no lookup runs before the click; the log
  shows no IP address; Set sends `timezone --set <zone>`; Keep sends `timezone --keep`;
  pkexec 126 shows "Authentication was canceled"; `--autostart` opens with only the time zone
  offer left. All pass.
- [x] 3.4 `firstboot/org.varanus.firstboot.policy` (description and message, design.md D4),
  both desktop files' `Comment=`, `%description`. In `firstboot/varanus-firstboot.spec`:
  0.1.4 to 0.2.0, `Requires: systemd` and `Requires: timezone` with their reasons, `%dir` and
  `%ghost` for the marker, and a `.changes` entry. Verify: `tools/check firstboot`,
  `tools/local-build firstboot`, `tests/varanus-firstboot/install-test.sh` passes, and
  `rpm -qf /var/lib/varanus-firstboot/timezone-default` names the package.

## 4. On an installed system

- [x] 4.1 `tests/varanus-firstboot/vm-test.sh`: the first login shows the time zone offer
  with `Europe/Berlin`. Canceling the password changes nothing. Detect selects a US zone (the
  VM's address is the host's). Set `America/Chicago` through the window: `timedatectl` says
  `America/Chicago`, the marker is gone, and the Plasma clock shows Chicago's time (screenshot
  and `date` in the session). Answer the offer before the run's final "no offer left" check.
  Then a separate overlay: `timedatectl set-timezone` as root, and the next login has no time
  zone offer. Run with `MIRROR=1 LOCAL_RPMS="build-out/firstboot build-out/installer ..."`
  `agama-vm-test.sh` first, so the install writes the marker. Verify: vm-test.sh 0 fail.
  Done 2026-12-30: 54 pass, 0 fail. The zone set as root is checked in the same VM before
  Set (America/Denver, then Europe/Berlin back), not in a separate overlay (firstboot.md
  "Time zone offer").
- [x] 4.2 `TIMEZONE=America/Chicago tests/installer/agama-vm-test.sh` with the local
  installer: no marker, the system's zone is `America/Chicago`, and the first login shows no
  time zone box. Verify: 0 fail, results in installer.md "Time zone".

## 5. Release (user OK for each)

- [x] 5.1 (user OK) Push, then `tools/tw osc results home:johnny_swingdice:Varanus:Core`
  for `varanus-installer` and `varanus-firstboot`. Verify: both succeeded, 0.5.0 and 0.2.0.
- [ ] 5.2 (user OK) Release run (`.github/workflows/release.yml`, dispatched), after
  `tools/obs-release status` shows both built. Verify: both in `:Release`.
- [ ] 5.3 (user OK) `osc rebuild` of the ISO, then an ISO test run on the published ISO
  (`ISO=... tests/installer/agama-vm-test.sh`, default zone): the marker is written, and the
  first login shows the offer. Verify: 0 fail, `osc buildhist` shows the new build.

## 6. Docs

- [ ] 6.1 docs/research/firstboot.md: test dates, commands and results for tasks 3.1 to 4.1.
  docs/research/installer.md "Time zone": tasks 1.1, 4.2, 5.3. Set each requirement's
  "Verified by:" line in the delta spec to its tests and note.
- [ ] 6.2 decisions.md "Time zone": one line naming the lookup server and the marker (design
  D1, D5), with the date.
- [ ] 6.3 `docs/roadmap.md`: bump d done. The user's machine has no marker (installed before
  0.5.0): say so, and that `sudo timedatectl set-timezone` is the fix if its zone is still wrong.

## Workflow follow-up

- Archive the change (`/opsx:archive`): the new `system-time-zone` spec is created, and
  `openspec/specs/first-boot-helper/spec.md` "Purpose" is edited to name the time zone offer.
