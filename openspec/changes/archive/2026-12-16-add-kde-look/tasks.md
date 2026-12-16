# Tasks

## 1. Try the parts on Plasma 6.8 (VM)

Use a copy of the disk installed from ISO Build15.2 (`build-out/vm/agama-run/`). Record results and
screenshots in docs/research/desktop-look.md.

- [x] 1.1 Klassy 6.7.3 from the author's OBS project as app style and decoration; verify a window opens with Klassy title bars, the journal has no plugin errors and there are no core dumps. If it fails, try a `6.8temp` commit (design.md D7)
- [x] 1.2 Panel Colorizer 8.3.0 with a hand-made pill preset, `enableDBusService=false` and floating dialogs off; verify one pill per widget, no Python process, and no `plasmashell` crash after 10 minutes and a second login
- [x] 1.3 A minimal test theme named by `/usr/etc/xdg/kdeglobals` (design.md D3); verify with a new user (theme and layout applied), a user with panels (panels kept), a user who picked Breeze Dark (kept), and after removing Klassy and the vendor file (Breeze session starts). Decide `/usr/etc/xdg` or `/etc/xdg`
- [x] 1.4 Layout script parts: `applicationExists()` for an RPM and a Flatpak app, the missing-app pin, the sensor names, `dodgewindows`; look up Brave's desktop file name in its RPM; verify each has a result in the note
- [x] 1.5 Sweet's `Ambar-Blue` theme at `e8865ce` with a `metadata.json`; verify panels, dialogs and the tray popup draw with no missing parts. List every color its SVGs use
- [x] 1.6 Record with /decide: what is in the bars and the pin rule ("Desktop look"), desktop add-ons in `:Core` ("Planned OBS project layout"), and the 1.1 and 1.3 outcomes; update design.md where they differ; verify `tools/check docs/ openspec/`

## 2. Upstream packages

Each: scaffold with /new-package, pinned `_service`, `obs/packages/<name>.meta.xml`, README layout
row; verify `tools/check <dir>`, `tools/local-build <dir>` and a look at `rpm -qlp` and `--requires`.

- [x] 2.1 `klassy/` (`BUILD_QT5=OFF`, CPU check, the source without upstream's screenshots)
- [x] 2.2 `plasma-panel-colorizer/` (C++ plugin on, CPU check, Requires python313-dbus-python and python313-gobject or their version-neutral names; Recommends spectacle, a default app, see design.md D8)
- [x] 2.3 `beautyline-icon-theme/` (noarch, tag 3.0.5, artwork unchanged); also verify `Inherits` and that `index.theme` keeps the upstream name

## 3. Varanus colors and panel theme

- [x] 3.1 Write `desktop-kde/Varanus.colors` from the palette (docs/roadmap.md item 1) and `tests/varanus-desktop-kde/contrast-test.py`, which computes every text and background pair of the spec's "Readable text"; verify the test passes, and fails on a copy with white text on teal
- [x] 3.2 `plasma-theme/`: package `varanus-plasma-theme` with the recolor script (design.md D6), `metadata.json`, credits and the CC BY-SA 4.0 text; verify `tools/local-build plasma-theme`, that no Sweet blue is left in the built SVGs, and that an unknown color fails the build

- [x] 3.3 Extend `contrast-test.py` to `desktop-kde/Varanus.colorscheme` (foreground, normal and intense colors except black, on the background); verify it passes, and fails on a copy with a dark red

## 4. The look package

- [x] 4.1 Subpackage `varanus-desktop-kde-look` in `desktop-kde/`: global theme (`metadata.json`, `defaults`, layout script per design.md D4 and D5, preview), vendor `kdeglobals` and `klassyrc`, Requires on the four packages; `varanus-desktop-kde` requires it; version bump with a `.changes` entry; verify `tools/check desktop-kde/` and `tools/local-build desktop-kde`
- [x] 4.2 Extend `tests/varanus-desktop-kde/install-test.sh`: look files in place, every name in `defaults` exists on disk, `zypper rm klassy` removes the look and the meta-package and no default app, `zypper rm kate` keeps the look; verify it passes in a container
- [x] 4.3 `tools/tw-pkg plan` on the new RPMs; give each Recommends a Requires or a baseline skip with a reason; verify a second run has nothing untriaged
- [x] 4.4 Review by the `package-reviewer` agent, for all five packages (user OK to run the agent); fix what it finds; verify `tools/check`

- [x] 4.5 Task 5.3 results in the look package (design.md D2, D4, D11): move the Klassy Requires from the look to `varanus-desktop-kde`, the look requires `hicolor-icon-theme`; Konsole files, launcher icon and the containment key (already in the working tree); verify `tools/check desktop-kde/` and `tools/local-build desktop-kde`, and `rpm -qp --requires` on both
- [x] 4.6 Update `install-test.sh`: `zypper rm klassy` removes only the meta-package and keeps the look; `zypper rm beautyline-icon-theme` removes the look and the meta-package and no default app; Konsole files, launcher icon and the containment line in place; verify it passes in a container

## 5. VM test

- [x] 5.1 Extend `tests/installer/agama-vm-test.sh` after the login: theme, style, decoration and icons in use, both panels with the expected widgets in order, pins match the installed apps, no core dumps, screenshots of the desktop, a maximized window and the dock brought back; verify `tools/check tests/installer/` and a run with `MIRROR=1 LOCAL_RPMS=...`, Secure Boot on (both kernels) and `SECUREBOOT=0`
- [x] 5.2 By hand in that VM: the scenarios of "The user's choices win", "Remove Klassy", a Qt Flatpak app, and all six pins with stub desktop files for Brave and Discord; verify each is in the research note
- [x] 5.3 Show the user the screenshots (title-bar buttons, pills, dock, colors) and adjust until approved (user OK)

- [x] 5.4 Center the clock again (20 px left of center in pill-v4); then update `tests/installer/look-check.sh` (top bar order with open apps, pills not floating, the desktop containment, Konsole's default profile) and rerun 5.1 and the "Remove Klassy" scenario of 5.2 with the new expectation; verify the results are in the research note

## 6. Ship

- [x] 6.1 (user OK) Push the four package directories, apply their metas, wait for `x86_64_v3` builds to publish, then add the `.obs/workflows.yml` steps and push `desktop-kde/`; verify all five are published in `:Core` and a fresh `MIRROR=1` VM run passes from the repos only
- [x] 6.2 (hardware) GPU use in the pill on AMD, Intel or NVIDIA, blur, and on a hybrid laptop whether the second GPU still sleeps with the pill on; verify the result is in the research note, or mark it "not yet" in the spec. Marked "not yet" (user, 2026-12-16): no hardware run; spec and research note "Ship" list the open checks
- [x] 6.3 `tools/recommends-drift` after publishing; verify nothing untriaged and nothing stale

## 7. Docs

- [x] 7.1 Fill each "Verified by:" in `specs/desktop-kde-look/spec.md`; verify `openspec validate add-kde-look --strict`
- [x] 7.2 docs/research/desktop-look.md: results of tasks 1, 5 and 6, the GitHub source of the Sweet theme, and the rest of its "To verify" list; verify `tools/check docs/`
- [x] 7.3 docs/system-config.md: add the look as shipped, and note under Brave and Discord that they need to be installed before the first login or add their own dock pin; docs/roadmap.md: tick the look, keep branding open; verify `tools/check docs/`
