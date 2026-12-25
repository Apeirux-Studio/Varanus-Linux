# Tasks

## 1. Facts and OBS projects

- [x] 1.1 Probe step 2 makes a real new build: `osc rebuild` ended "unchanged" (build-compare kept the RPM, job history 2026-12-24), so `tests/obs-probe/release/run.sh` changes the package's scmsync to commit 9bee060 instead. Record that and the anonymous `/public/` reads (design.md table) in docs/research/release-flow.md. Verify `tools/check tests/obs-probe/ docs/` passes
- [x] 1.2 (user OK) Run the probe: step 1 (the copy has the same bytes), 2 (frozen after a new build), 3 (a generic token releases `:Testing` into `:Release`, and a call with no package), 4 (`OBS:LimitReleaseSourceProject` refuses a direct release and allows `:Testing`), 5 (`:Testing` and `:Release` repomd signed with `:Core`'s key, RPMs keep their signature). Record it in release-flow.md "OBS probe". Then (user OK) `PART=cleanup` and `tools/tw osc token` shows no release token. Verify 0 failures; update the specs' "Verified by:" for signing and the byte-for-byte copy. Result (2026-12-24/25): steps 1 to 4 pass; step 5 failed first: repos with no `<path>` are "broken: no build type" and never publish. With a path to `openSUSE:Factory/snapshot` (D1), step 5 passes (`PART=signing`). Projects deleted, no token left
- [x] 1.3 /decide: update "Release flow"'s Unverified line with 1.2's results and record the user's answer to design.md's first Open Question (a failed build holds every release, or not). Adjust spec `tested-releases` if it changes. Verify `tools/check docs/ openspec/` passes. Result (2026-12-25): a failed or unsettled build holds every release (user's choice); the spec already says so, no change
- [ ] 1.4 (user OK) `obs/testing.meta.xml`, `obs/release.meta.xml` (D1), release targets in `obs/{core,gaming,kernel}.meta.xml`; apply with `osc meta prj`, set the attribute on `:Release`. Verify `osc meta prj` matches each file, `osc results` shows no build in `:Testing` or `:Release`, and `osc meta attribute` shows the limit

## 2. The release test

- [ ] 2.1 New `tests/release/ci-vm-test.sh` (D4), install half, on the host with Secure Boot on: the candidate repo with the pinned key, the switch to `varanus-release`, the installer's package list from `installer/varanus.yaml`, sha256 list of the Varanus RPMs, MOK enrollment, kernel-cachyos running, Secure Boot enabled, each KMP module loads or gives "No such device". Before `:Testing` exists, `CANDIDATE` is a plain repo made from `:Core`, `:Gaming`, `:Kernel` binaries. Verify 0 fail and `tools/check tests/release/` is clean
- [ ] 2.2 Add the desktop checks: SDDM's greeter with the Varanus theme, a test user's login, Plasma's splash and `plasmashell` running (`look_login`). Verify 0 fail on the host
- [ ] 2.3 Add the update half: a second VM from `BASE_REPO`, then `zypper -n dup` with the candidate as the Varanus repo; exit 0, no question, no vendor change; with an empty `BASE_REPO`, a NOTE and no FAIL. Before `:Release` has packages, `BASE_REPO` is the frozen `build-out/vm/varanus-mirror/`. Verify 0 fail, and a forced failure (a candidate missing one KMP) gives a FAIL that names it
- [ ] 2.4 (user OK: push to GitHub) Run the test on a GitHub runner: a `test` job that `workflow_dispatch` can run alone, OVMF from Tumbleweed's `qemu-ovmf-x86_64`, the `/dev/kvm` udev rule. Verify it passes, record its time, download speed (`download.opensuse.org` vs `downloadcontent.opensuse.org`) and Plasma login time in release-flow.md; answer design.md's last two Open Questions

## 3. The release workflow

- [ ] 3.1 New `tools/obs-release` (D3): `status`, `release`, `same`, `wait-published`, `orphans`; the token only from the environment, never printed. Verify `tools/check tools/` is clean
- [ ] 3.2 New `tests/release/obs-release-test.sh` with recorded `/public/` XML (a stub server or `--api` to a local dir): settled and differs, one package scheduled, one failed (named), nothing new, a mixed candidate, an orphan; the token string never in output or logs. Verify the test passes
- [ ] 3.3 `.github/workflows/release.yml` (D5): cron 11:37 UTC, `workflow_dispatch` with `bootstrap`, `concurrency: release`, jobs `candidate`, `test`, `promote`, minimal permissions, pinned actions, artifacts. Verify actionlint via `tools/check .github/` passes
- [ ] 3.4 (user OK: secret `OBS_RELEASE_TOKEN`, push, OBS writes) First run by hand with `bootstrap` (D8 step 2). Verify: `:Testing` and `:Release` hold the build projects' RPMs with the same sha256 as the test's list; then a run with nothing new ends with nothing released; a run while a build is scheduled or failed ends with nothing released and names it; a run with a forced test failure releases nothing and fails naming the check. Record the runs in release-flow.md

## 4. The varanus-repos package

- [ ] 4.1 `varanus-repos` 0.2.0 (D6): `repos/repoindex.xml` one repo `release` at `:Release`; `%post` `.rpmsave` list adds `varanus-release.repo`; comment paths to the archived change fixed; `.changes`. Verify `tools/local-build repos` builds, rpmlint is clean, `tools/check repos/` passes
- [ ] 4.2 `tests/repos/install-test.sh`: one repo `varanus:release`; a plain `varanus-release.repo` becomes `.rpmsave`; the update from 0.1.1 (three repos) to 0.2.0 moves the system at the next `zypper up` with no question; a user-disabled repo stays disabled; the variable moves the repo. Verify the test passes
- [ ] 4.3 One repo in the other tests: `tests/installer/post-repos-test.sh`, `tests/release/vm-release-check.sh`, the alias map in `tests/installer/agama-vm-test.sh` (`MIRROR=1`), `tests/installer/mirror-repos.py` (reads repoindex). Verify `post-repos-test.sh` and `mirror-repos.py` pass, and grep finds no `varanus:core`, `varanus:gaming`, `varanus:kernel` except in the migration code and tests

## 5. Installer and ISO

- [ ] 5.1 `varanus-installer` bump (D7): `installer/profile.json` one `varanus-release` repo at `:Release`; post step 4c also removes the plain `varanus-release.repo`; `.changes`. Verify `tools/local-build installer` builds and `tests/installer/install-test.sh` passes
- [ ] 5.2 Installer profile check: `tools/recommends-drift` uses the profile's one repo (review=0 with local builds); a VM install (`agama-vm-test.sh`, stock ISO, local `varanus-installer`, `:Release` reachable after 3.4), Secure Boot on: `zypper lr -u` lists one Varanus repo at `:Release`, every installed Varanus package came from it (`zypper se -i -s`). Verify 0 fail
- [ ] 5.3 (user OK) `obs/images.meta.xml` paths to `:Release` instead of `:Core`, applied after `:Release` has the new `varanus-installer` (D8 step 4). Verify `:Images` rebuilds the ISO and its package list has `varanus-installer` from `:Release`

## 6. Published checks

- [ ] 6.1 (user OK: push 4.1, 5.1) OBS builds them in `:Core`; the next workflow run tests and releases them (D8 step 3), with the update half from the bootstrap release. Verify the run passes, `:Release` sha256 equal the test's list, and a `varanus-repos` 0.1.1 system moves to `varanus:release` at its next `zypper up`
- [ ] 6.2 Published ISO install (`agama-vm-test.sh`, the ISO from 5.3, no local RPMs), Secure Boot on and off: all `vm-release-check.sh` checks with one repo at `:Release`; with a `:Core` build newer than `:Release` (a bump pushed and not yet released), `zypper up` doesn't offer it. Verify 0 fail; update the specs' "Verified by:"

## 7. Docs

- [ ] 7.1 docs/research/release-flow.md: results of 1.2, 2.1 to 2.4, 3.4, 6.1, 6.2 (dated, commands, tables); README layout rows for `tools/obs-release`, `release.yml`, `obs/testing.meta.xml`, `obs/release.meta.xml`; the /osc skill notes the release targets and token. Verify `tools/check docs/ README.md .claude/` passes
- [ ] 7.2 docs/roadmap.md: tick order item 3's release flow; Next up moves on. docs/decisions.md "kernel-cachyos bumps": `:Release` is gated now. docs/system-config.md: tick shipped items. Verify `tools/check docs/` passes

## Workflow follow-up

- Archive after 6.2 with the user's OK; sync the delta specs `tested-releases` (new), `update-repos`.
- Orphans in `:Testing`/`:Release` are removed by hand (user OK) when a run lists them.
