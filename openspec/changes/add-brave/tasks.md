# Tasks

## 1. Facts first

- [x] 1.1 /experiment: turn the 2026-12-16 container run into `tests/brave/install-test.sh` (Brave's documented `zypper addrepo` and `zypper install brave-browser` with `solver.onlyRequires`): the repo file's alias, URL, `gpgcheck` and `gpgkey`; the signing key's fingerprint; no Recommends or Supplements; the cron script exits at once; `brave-browser.desktop` visible. Verify the test passes and `docs/research/brave.md` has the command and results table
- [ ] 1.2 Find the system-wide directory Brave reads native messaging hosts from (Brave's source or its binary); verify the finding and its source are in `docs/research/brave.md`
- [ ] 1.3 In the look VM (reset overlay) install `brave-browser`, then for a new user read which app `xdg-open https://...` and KDE's default web browser pick; verify the result is in `docs/research/brave.md`
- [ ] 1.4 /decide: Brave comes from the product's package list and the image profile, not a meta-package's Requires (design.md D1); verify the entry is in docs/decisions.md and `tools/check docs/` passes

## 2. Installer and tools

- [ ] 2.1 `installer/profile.json`: Brave's repo in `extraRepositories` (alias `brave-browser`, name "Brave Browser", the three fingerprints of design.md D3); `installer/varanus.yaml`: `brave-browser` in `mandatory_packages`; `varanus-installer` 0.2.6 with a `.changes` entry. Verify `tools/local-build installer` and `tests/installer/install-test.sh` pass, with a new check that the profile names Brave's repo and fingerprints
- [ ] 2.2 `tools/recommends-drift-solve` adds Brave's repo; `tools/recommends-drift` fails when Brave's repo supplies any package other than `brave-browser`, `brave-keyring` or `brave-origin`. Verify a run prints `review=0 stale=0` (or triage the new items into Requires or the baseline) and that a copy with a stricter allow-list fails
- [ ] 2.3 `tests/installer/agama-vm-test.sh`: leave Brave's repo out of the mirror rewrite (design.md D6) and add checks: `brave-browser` installed from `brave-browser`; the repo file has Brave's alias, URL, `gpgcheck=1` and `gpgkey`; `zypper -n refresh` exits 0 with no key prompt; Brave's keys in rpm after the first boot. Verify with `bash -n` and shellcheck (`tools/check tests/installer/`)

## 3. Desktop integration

- [ ] 3.1 Design.md D4: if task 1.3 found another app opening links, add Brave to a vendor `mimeapps.list` in `varanus-desktop-kde-settings`; otherwise note "nothing to set" in the research note. Verify with `tests/varanus-desktop-kde/install-test.sh` (a check on the file, or none needed)
- [ ] 3.2 Design.md D5: a symlink to `org.kde.plasma.browser_integration.json` in the directory from task 1.2, shipped by `varanus-desktop-kde` 0.2.1 with a `.changes` entry. Verify `tools/local-build desktop-kde` (rpmlint clean) and an `install-test.sh` check that the link resolves
- [ ] 3.3 `tests/varanus-desktop-kde/install-test.sh`: add Brave's repo, install `brave-browser`, then `zypper rm brave-browser` removes only Brave's packages and every Varanus package stays; `zypper dup` doesn't bring it back. Verify the test passes
- [ ] 3.4 `package-reviewer` on `installer/` and `desktop-kde/`; apply the fixes. Verify `tools/check` and both local builds pass

## 4. VM test

- [ ] 4.1 Full install with the new local RPMs (`MIRROR=1 LOCAL_RPMS="build-out/installer build-out/desktop-kde" tests/installer/agama-vm-test.sh`, Secure Boot on): the checks of 2.3 pass. If the repo file lacks `gpgkey` or Brave's name, the post script adds them (design.md D2) and the run is repeated. Verify 0 fail, log in `build-out/vm/`
- [ ] 4.2 `look-check.sh`: the dock pins Brave first; `xdg-open https://example.org` as the user opens a Brave window; Brave started from the dock opens a window, closes, opens again, and opens again after a new login with no "profile in use" error; no core dumps. Verify a full run with Secure Boot on and one with `SECUREBOOT=0` pass with 0 fail
- [ ] 4.3 By hand in the installed VM: add the Plasma Integration extension in Brave; a playing video shows in Plasma's media controls. Verify the steps and a screenshot are in `docs/research/brave.md`

## 5. Ship

- [ ] 5.1 (user OK) Push `installer/` and `desktop-kde/`; verify `varanus-installer` 0.2.6 and `varanus-desktop-kde` 0.2.1 built and published in `:Core` (`x86_64_v3`)
- [ ] 5.2 (user OK) Rebuild the ISO in `home:johnny_swingdice:Varanus:Images`; verify the VM test from the new ISO with the published repos (`MIRROR=1`, no `LOCAL_RPMS`) passes with Secure Boot on and with `SECUREBOOT=0`
- [ ] 5.3 (hardware) Brave on a real GPU: starts, plays a video, starts again after a reboot, no shader cache crash; verify the result is in the research note, or mark it "not yet" in the spec
- [ ] 5.4 `tools/recommends-drift` after publishing; verify nothing untriaged and nothing stale

## 6. Docs

- [ ] 6.1 Fill each "Verified by:" in `specs/web-browser/spec.md`; verify `openspec validate add-brave --strict`
- [ ] 6.2 `docs/research/brave.md`: results of tasks 1, 4 and 5, and the reported Tumbleweed issues (decisions.md "Browser") as reproduced or not; verify `tools/check docs/`
- [ ] 6.3 `docs/system-config.md`: tick the Brave item; decisions.md "Browser": what shipped; `docs/roadmap.md`: tick Brave; verify `tools/check docs/`
