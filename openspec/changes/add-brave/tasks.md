# Tasks

## 1. Facts first

- [x] 1.1 /experiment: turn the 2026-12-16 container run into `tests/brave/install-test.sh` (Brave's documented `zypper addrepo` and `zypper install brave-browser` with `solver.onlyRequires`): the repo file's alias, URL, `gpgcheck` and `gpgkey`; the signing key's fingerprint; no Recommends or Supplements; the cron script exits at once; `brave-browser.desktop` visible. Verify the test passes and `docs/research/brave.md` has the command and results table
- [x] 1.2 Find the system-wide directory Brave reads native messaging hosts from (Brave's source or its binary); verify the finding and its source are in `docs/research/brave.md`
- [x] 1.3 In the look VM (reset overlay) install `brave-browser`, then for a new user read which app `xdg-open https://...` and KDE's default web browser pick; verify the result is in `docs/research/brave.md`
- [x] 1.4 /decide: Brave comes from the product's package list and the image profile, not a meta-package's Requires (design.md D1); verify the entry is in docs/decisions.md and `tools/check docs/` passes

## 2. Installer and tools

- [x] 2.1 `installer/profile.json`: Brave's repo in `extraRepositories` (alias `brave-browser`, name "Brave Browser", the three fingerprints of design.md D3); `installer/varanus.yaml`: `brave-browser` in `mandatory_packages`; `varanus-installer` 0.2.6 with a `.changes` entry. Verify `tools/local-build installer` and `tests/installer/install-test.sh` pass, with a new check that the profile names Brave's repo and fingerprints
- [x] 2.2 `tools/recommends-drift-solve` adds Brave's repo; `tools/recommends-drift` fails when Brave's repo supplies any package other than `brave-browser`, `brave-keyring` or `brave-origin`. Verify a run prints `review=0 stale=0` (or triage the new items into Requires or the baseline) and that a copy with a stricter allow-list fails
- [x] 2.3 `tests/installer/agama-vm-test.sh`: leave Brave's repo out of the mirror rewrite (design.md D6) and add checks: `brave-browser` installed from `brave-browser`; the repo file has Brave's alias, URL, `gpgcheck=1` and `gpgkey`; `zypper -n refresh` exits 0 with no key prompt; Brave's keys in rpm after the first boot. Verify with `bash -n` and shellcheck (`tools/check tests/installer/`)
- [x] 2.4 Design.md D7: `base/`: `Requires: (desktop-file-utils if libgio-2_0-0)`, `varanus-base` 0.6.5 with a `.changes` entry. `tests/varanus-base/install-test.sh`: with a GLib app installed, `desktop-file-utils` is installed and `/usr/share/applications/mimeinfo.cache` lists it. Verify `tools/local-build base` (rpmlint clean), the install test, and `tools/recommends-drift` (`review=0 stale=0`)

- [x] 2.5 Design.md D1: /new-package `patterns/` (`:Core`), building `patterns-varanus-brave`: `Provides: pattern() = varanus_brave`, `pattern-category() = Internet`, summary, description, order and icon, `Requires: brave-browser`. Verify `tools/local-build patterns` (rpmlint clean) and that `rpm -qp --provides` shows the pattern provides
- [x] 2.6 Design.md D1 and D9: `installer/varanus.yaml`: `brave-browser` out of `mandatory_packages`, `user_patterns: - name: varanus_brave, selected: true`; `installer/varanus-post.sh`: remove installed `patterns-varanus-*`, clear their contents' auto-installed mark (as `varanus-unpattern`), remove the `brave-browser` repo when `brave-browser` isn't installed; `.changes` entry (0.2.6). `tests/installer/install-test.sh` checks the product file. Verify the local build and the install test
- [x] 2.7 Design.md D6: `tools/recommends-drift-solve` and `tools/recommends-drift` include the preselected `user_patterns` in the solve, with the local `patterns/` build as a repo. Verify a run prints `review=0 stale=0`

## 3. Desktop integration and vendor keys

- [x] 3.1 Design.md D4 (nothing to set): the research note says Plasma picks Brave with no `mimeapps.list`, and `varanus-desktop-kde` is unchanged. Verify `docs/research/brave.md` "Which app opens web links" says so
- [x] 3.2 Design.md D5 (nothing to ship): `tests/varanus-desktop-kde/install-test.sh` checks that `/etc/opt/chrome/native-messaging-hosts/org.kde.plasma.browser_integration.json` is installed, allows `chrome-extension://cimiefiiaegbelhefglklhhakcgmhkai/`, and names a host binary that exists. Verify the test passes
- [x] 3.3 `tests/varanus-desktop-kde/install-test.sh`: add Brave's repo, install `brave-browser`, then `zypper rm brave-browser` removes only Brave's packages and every Varanus package stays; `zypper dup` doesn't bring it back. Verify the test passes
- [x] 3.4 Apply the first review's findings (2026-12-16, docs/roadmap.md): `base/` `%description` names `desktop-file-utils` and why; `installer/load-profile`'s comment says a user's profile that sets `software.extraRepositories` also replaces our repos, Brave's included; rpmlint `files-duplicate` on the two `50-varanus-cpu-check.conf` (one file and a symlink, or an rpmlint filter with the reason). Verify `tools/check` and `tools/local-build installer base` pass
- [ ] 3.5 /experiment in the Agama VM (the stock ISO with `varanus-installer` 0.2.6 and a key file added to `/usr/lib/rpm/gnupg/keys/` before the web server starts): Brave's repo loads with no key question; whether one file holding Brave's three keys imports all three; whether Agama accepts the profile's `name` field (`load-profile` succeeds, the target's repo file has `name=Brave Browser`); whether the software page's "Try again" imports keys again; with a local `patterns/` repo, whether the software page lists the Brave pattern under Internet, checked, and lets the user uncheck it; with Brave's URL unreachable and Brave unchecked, whether the install is blocked (design.md Risks; if it is, ask the user how to proceed before 4.1). Verify the results table is in docs/research/installer-app-selection.md, and design.md's behavior table is updated
- [ ] 3.6 Design.md D3: Brave's three public keys, one file each, in `installer/vendor-keys/`, installed as `/usr/lib/rpm/gnupg/keys/gpg-pubkey-<short id>-<created>.asc`; `%check` fails unless the key files' fingerprints equal the profile's `gpgFingerprints` per vendor repo (`BuildRequires: gpg2`); drop `name` from the profile if 3.5 found it rejected; `varanus-installer` stays 0.2.6 (unpublished), `.changes` entry updated. `tests/installer/install-test.sh` checks the files and fingerprints. Verify the local build, the install test, and that a copy with one key file removed fails `%check`
- [ ] 3.7 Design.md D8: `tools/vendor-keys-check` and `.github/workflows/vendor-keys.yml` (weekly and by hand). Verify it passes today, fails with a 90-day window moved past a shipped key's expiry, fails with a shipped key file removed, and `tools/check` (shellcheck, actionlint) passes
- [ ] 3.8 /decide: amend decisions.md "Brave install" (Brave is a preselected installer choice through a Varanus pattern, not a mandatory package; design.md D1) and "Patterns and recommends" (Varanus patterns exist only as installer choices and are removed after the install; D9); record the key trust model for vendor repos (keys on the ISO in `varanus-installer`, pinned by fingerprint, weekly rotation check; D3, D8). Verify the entries and `tools/check docs/`
- [ ] 3.9 `package-reviewer` on `installer/`, `base/` and `patterns/`; apply the fixes. Verify `tools/check` and the local builds pass

## 4. VM test

- [ ] 4.1 Full install with the new local RPMs (`MIRROR=1 LOCAL_RPMS="build-out/installer build-out/base build-out/patterns" tests/installer/agama-vm-test.sh`, Secure Boot on): the checks of 2.3 pass, no `patterns-varanus-*` is installed and `zypper packages --unneeded` doesn't list Brave, and the installer journal shows Brave's keys imported at web-server start. If the repo file lacks `gpgkey` or Brave's name, the post script adds them (design.md D2) and the run is repeated. Verify 0 fail, log in `build-out/vm/`
- [ ] 4.1b A second full install with Brave unchecked (the test's profile removes `varanus_brave` from the patterns): no Brave package, no `brave-browser` repo, no Brave key in rpm, no pattern package; the dock has no Brave pin. Add the mode to `tests/installer/agama-vm-test.sh`. Verify 0 fail, log in `build-out/vm/`
- [ ] 4.2 `look-check.sh`: the dock pins Brave first; `xdg-open https://example.org` and `gio open https://example.org` as the user each open a Brave window; Brave started from the dock opens a window, closes, opens again, and opens again after a new login with no "profile in use" error; no core dumps. Verify a full run with Secure Boot on and one with `SECUREBOOT=0` pass with 0 fail
- [ ] 4.3 By hand in the installed VM: add the Plasma Integration extension in Brave; a playing video shows in Plasma's media controls. Verify the steps and a screenshot are in `docs/research/brave.md`

## 5. Ship

- [ ] 5.1 (user OK) Create the `patterns` package in `:Core` (scmsync, as the others) and push `installer/`, `base/` and `patterns/`; verify `varanus-installer` 0.2.6, `varanus-base` 0.6.5 and `patterns` built and published in `:Core` (`x86_64_v3`)
- [ ] 5.2 (user OK) Rebuild the ISO in `home:johnny_swingdice:Varanus:Images`; verify the VM test from the new ISO with the published repos (`MIRROR=1`, no `LOCAL_RPMS`) passes with Secure Boot on and with `SECUREBOOT=0`
- [ ] 5.3 (hardware) Brave on a real GPU: starts, plays a video, starts again after a reboot, no shader cache crash; verify the result is in the research note, or mark it "not yet" in the spec
- [ ] 5.4 `tools/recommends-drift` after publishing; verify nothing untriaged and nothing stale
- [ ] 5.5 (user OK) Push the vendor-keys workflow; verify its first scheduled or manual run on GitHub passes

## 6. Docs

- [ ] 6.1 Fill each "Verified by:" in `specs/web-browser/spec.md` and `specs/vendor-repos/spec.md`; verify `openspec validate add-brave --strict`
- [ ] 6.2 `docs/research/brave.md`: results of tasks 1, 4 and 5, and the reported Tumbleweed issues (decisions.md "Browser") as reproduced or not; verify `tools/check docs/`
- [ ] 6.3 `docs/system-config.md`: tick the Brave item; decisions.md "Browser": what shipped; `docs/roadmap.md`: tick Brave; verify `tools/check docs/`
