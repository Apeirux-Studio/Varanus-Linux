# Tasks

## 1. Package

- [x] 1.1 `desktop-kde/varanus-desktop-kde.spec`: add `Requires: wl-clipboard` (sorted into
  the list) and a comment line on why (design.md D1). Version 0.5.0 to 0.6.0, `.changes`
  entry. Verify: `tools/check desktop-kde` passes.
- [x] 1.2 `tests/varanus-desktop-kde/install-test.sh`: check that `wl-clipboard` is installed
  and that `wl-copy --version` runs, and print which of `shared-mime-info`, `xdg-utils`
  and `mailcap` are installed (design.md D2). Add a Requires for any missing one that text
  copying needs. Verify: `tools/local-build desktop-kde`, then the test passes in its container.
- [x] 1.3 `tools/recommends-drift --local build-out/desktop-kde`: verify review 0 and stale 0,
  or add the reported entries to `docs/recommends-baseline.txt` with reasons.

## 2. Session test

- [ ] 2.1 (user OK) Push the package change, then check the `:Core` build with
  `tools/tw osc results home:johnny_swingdice:Varanus:Core varanus-desktop-kde`.
  Verify: succeeded, and its Requires list `wl-clipboard`.
- [x] 2.2 `tests/installer/agama-vm-test.sh`: after login, check `WAYLAND_DISPLAY` in the
  user manager (`as_user printenv WAYLAND_DISPLAY`), then copy a random string with
  `wl-copy` and read it back with `wl-paste -n` (design.md D3). Verify: `tools/check tests/installer`.
- [x] 2.3 Run the VM test on an ISO with the local `varanus-desktop-kde` 0.6.0 (or on
  `:Core`'s repos before release). Verify: the round-trip check passes, 0 fail. If
  `wl-copy` needs a focused window, change the check to run in Konsole and record why.
- [x] 2.4 Check which clipboard tool `gh auth login --clipboard` calls, from gh's source
  (its clipboard library). Record the result in the research note. Verify: the note
  names the file and version checked.

## 3. Release

- [ ] 3.1 (user OK) Release run (`.github/workflows/release.yml`, dispatched). Verify:
  `varanus-desktop-kde` 0.6.0 in `:Release` (`tools/tw osc ls -b home:johnny_swingdice:Varanus:Release`).
- [ ] 3.2 ISO test run on the published ISO (no rebuild: `varanus-desktop-kde` isn't on the
  ISO, `images/agama-installer.kiwi`; installs take it from `:Release`). Verify:
  `ISO=build-out/vm/varanus-iso/<build>/... tests/installer/agama-vm-test.sh` passes with
  0 fail, `varanus-desktop-kde-0.6.0` installed, and the clipboard checks pass.

## 4. Docs

- [x] 4.1 Research note: `docs/research/desktop-kde.md`, section "Command-line clipboard":
  test dates, commands, results table (tasks 1.2, 2.3, 2.4). Set the spec's
  "Verified by:" to the tests and the note.
- [ ] 4.2 `docs/roadmap.md`: bump h done, with the release run and ISO build.
  `docs/system-config.md`: add `wl-clipboard` to the shipped KDE list if it keeps one.

## Workflow follow-up

- Archive the change (`/opsx:archive`) after 3.2 and 4.x.
