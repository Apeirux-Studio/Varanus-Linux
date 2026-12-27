# Tasks

## 1. The pattern

- [x] 1.1 Rebuild the tools container (`tools/tw --rebuild`; the image was 7 days old on 2026-12-26) and repeat `tools/tw-pkg plan heroic-games-launcher` against current Tumbleweed. Verify exit 0; record the version and install size in docs/research/installer-app-selection.md under a new "Heroic" heading
- [x] 1.2 `patterns-varanus` 0.2.0: subpackage `heroic` with `Requires: heroic-games-launcher`, `pattern() = varanus_heroic`, category `Gaming`, order 1100, icon `applications-games`, visible (design.md D1, D2); a `varanus_heroic.txt` doc file as Brave's; a description that names `sudo zypper install heroic-games-launcher`; the `openspec/changes/add-brave` comment path becomes the archive path; `.changes` entry. Verify `tools/local-build patterns` builds both subpackages, rpmlint is clean, and `tools/check patterns/` passes
- [x] 1.3 `tests/installer/vendor-post-test.sh` gets a `heroic` mode: `patterns-varanus-heroic` installed in the target (so Heroic arrives as a dependency, as Agama installs it), then the post script runs. Verify the run passes with Heroic still installed, not in `/var/lib/zypp/AutoInstalled`, absent from `zypper packages --unneeded`, and no `patterns-varanus-*` left; the existing modes still pass

## 2. The installer

- [x] 2.1 `varanus-installer` 0.3.1: `installer/varanus.yaml` lists `varanus_heroic` under `user_patterns` with `selected: false` and a comment (decisions.md "Heroic"); the comments in `varanus.yaml`, `varanus-installer.spec` and `varanus-post.sh` that name `openspec/changes/add-brave` or `add-release-flow` point to the archive paths; `.changes` entry. Verify `tools/local-build installer` builds, rpmlint is clean, `tools/check installer/` passes, and `tools/recommends-drift` reports `review=0` (it reads this file)

- [x] 2.2 `varanus-settings` 0.9.0 (design.md D4): `settings/59-varanus-sans.conf`, a `sans-serif` prefer of Noto Sans, in `%{_datadir}/fontconfig/conf.avail/` with a `%config` link in `%{_sysconfdir}/fonts/conf.d/`, as `11-varanus-grayscale.conf`; `.changes` entry. Verify `tests/fonts/roboto-test.sh` passes (Roboto without the file, Noto Sans with it, language picks unchanged), `tools/local-build settings` builds and `tools/check settings/` passes

## 3. The release test

- [x] 3.1 `tests/release/ci-vm-test.sh` (design.md D3): for each user pattern in `installer/varanus.yaml` with `selected: false`, a `zypper --dry-run install -t pattern` in the install VM, after the real install; a NOTE that names the pattern and zypper's problem when it fails, PASS otherwise. Verify `tools/check tests/release/` is clean and a host run (`CANDIDATE` = local repo with the new `patterns-varanus`) shows a PASS for `varanus_heroic`; a forced failure (a zypper lock on `heroic-games-launcher` before the dry run, by an env switch) gives the NOTE and no FAIL
  - Deviation (2026-12-26): the host run needs candidate repos signed with the OBS key, so it runs after 5.1 with `CANDIDATE` = the `:Core`, `:Gaming`, `:Kernel` URLs. The lock's zypper behavior is checked apart in `tests/release/pattern-lock-test.sh` (5 pass: exit 4, step 5a's grep names the missing `heroic-games-launcher`, lock removed after); installer-app-selection.md "Heroic"

## 4. VM installs

- [x] 4.1 `tests/installer/agama-vm-test.sh` gets `HEROIC=off` (default) and `HEROIC=on` (the test profile adds `varanus_heroic` to `software.patterns`, as a user checks it): with `off`, `/api/system` lists `varanus_heroic` in category Gaming, not preselected, and `heroic-games-launcher` is not installed; with `on`, the spec's "Heroic checked" checks. Run with `HEROIC=off`, the stock ISO, local `varanus-installer` and `patterns-varanus` (`LOCAL_RPMS`), Secure Boot on; take a screenshot of the software step's pattern list. Verify 0 fail; record in installer-app-selection.md "Heroic"
- [x] 4.2 The same with `HEROIC=on` and `SECUREBOOT=0`, with `build-out/settings` (2.2) in `LOCAL_RPMS`. Verify 0 fail (the font checks: `sans-serif` is Noto Sans with Roboto installed), Heroic starts in the Plasma session (its window appears; a screenshot), and update both specs' "Verified by:" with the runs

## 5. Shipping

- [x] 5.1 (user OK: push to GitHub) Push; `patterns-varanus` 0.2.0, `varanus-installer` 0.3.1 and `varanus-settings` 0.9.0 build in `:Core`. Verify `osc results` shows all three succeeded, and the next `release.yml` run releases them to `:Release` with 0 fail and the `varanus_heroic` dry run PASS
  - Done 2026-12-27: pushed 5e02124 (user); `:Core` built all three. The 11:37 UTC scheduled run of 2026-12-27 never started (GitHub dropped it); run 52117345042 (dispatched, user OK): `varanus_heroic` dry run PASS (22 new packages), `fails: 0`, promoted. Published in `:Release` `x86_64_v3`: `patterns-varanus` 0.2.0-1.1, `varanus-installer` 0.3.1-1.1, `varanus-settings` 0.9.0-1.1 (also rebuilt `kernel-cachyos` 7.4.0.5-1.2, `nvidia-open-driver-G07-signed` 620.85.02-5.4, `xpadneo` 0.10.5-4.4; xone left out, failed)
- [x] 5.2 (user OK: `tools/push-images`, OBS write) Rebuild the ISO in `:Images` so it carries `varanus-installer` 0.3.1. Verify the published ISO's `varanus.yaml` lists `varanus_heroic` (`isoinfo` or a loop mount)
  - Done 2026-12-27 (user OK): `tools/push-images` committed `:Images` r6 (the repo-move contact URL and a comment), ISO Build7.1 succeeded. Its `.packages` lists `varanus-installer` 0.3.1-1.1 (from `:Core`; the build whose `varanus.yaml` lists `varanus_heroic`, task 2.1). Not done: the ISO itself not mounted, and download.opensuse.org's `:Images` folder didn't list it yet at 14:40 UTC
- [x] 5.3 Docs: docs/system-config.md "Launchers" says Heroic is an unchecked installer choice; roadmap Phase 3's Heroic item checked off with a pointer to this change; the `varanus-gaming.spec` comment about Heroic is updated with that package's next bump (roadmap note), not alone. Verify `tools/check docs/` passes
  - Done 2026-12-27: system-config.md "Launchers", roadmap Phase 3 item checked off; the `varanus-gaming.spec` comment waits for its next bump (roadmap note under Next up)

## Workflow follow-up

- Archive the change once 4.1, 4.2 and 5.1 to 5.3 are done (`/opsx:archive`).
