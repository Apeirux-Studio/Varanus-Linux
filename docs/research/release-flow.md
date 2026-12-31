# Release flow: OBS release targets, GitHub runners, the repo move (2026-12-24)

Question: can the flow in docs/decisions.md "Release flow" work as decided? CI releases
`:Core`, `:Gaming` and `:Kernel` into a frozen `:Testing`, tests it in a VM on a GitHub runner,
then releases `:Testing` into `:Release`. Installed systems then move to the one `:Release`
repo through the `varanus-repos` service.

## Sources read (2026-12-24)

Read: OBS source on GitHub, openSUSE/open-build-service `master` on 2026-12-24
(`src/api/app/models/token/release.rb`, `controllers/trigger_controller.rb`,
`models/package.rb`, `models/project.rb`, `helpers/maintenance_helper.rb`), osc's
`release` and `token` help in the tools container, and GitHub's runner documentation.

| Finding | Where |
|---------|-------|
| `osc release` needs release targets with `trigger="manual"` and copies sources and binaries without rebuilding | `osc release --help` |
| Token operations: `runservice`, `branch`, `release`, `rebuild`, `workflow` | `osc token --help` |
| A release token releases one package per call: `call` returns at once without a package | `token/release.rb` (`return unless options[:package]`) |
| A token with no package is accepted when the call names `project` (and `package`); it runs as the token's owner and may write wherever that user may | `trigger_controller.rb` `validate_parameters_by_token`, `run_as` |
| Without explicit targets, the call releases into every `trigger="manual"` target of the package's project | `token/release.rb` `release_manually_triggered_targets` |
| The released package keeps its name, unless the target is a maintenance incident or a `maintenance_release` project (then a suffix is added) | `package.rb` `release_target_name` |
| A target project with the attribute `OBS:LimitReleaseSourceProject` refuses releases from projects not listed in it | `maintenance_helper.rb` `release_package` |
| The target's scheduler is suspended during the copy | same (`suspend_scheduler`) |
| Free GitHub-hosted x64 Linux runners expose `/dev/kvm` (root:kvm 0660; a udev rule makes it usable by the runner user). Public repos get 4 vCPU and 16 GB | GitHub runner docs; android-emulator-runner docs (the udev rule) |

What this means (inferred, checked by the OBS probe below):
- CI needs one secret: a release token with no package. It calls
  `POST /trigger/release?project=<prj>&package=<pkg>` once per package.
- A leaked token can release any built package of ours into any of our projects that has a
  release target. It can't change sources. `OBS:LimitReleaseSourceProject` on `:Release`
  narrows what can land there to `:Testing`.

## Moving the service to one repo (2026-12-24)

Run: `docker run --rm -v "$PWD/tests/repos:/t:ro" opensuse/tumbleweed bash /t/service-move-test.sh`
(offline after its first install; local repos signed with a throwaway key stand in for OBS).
Three repos `core`, `gaming` and `kernel`, then an index with only `release`, as a
`varanus-repos` update would ship it. `base-a` 2 is installed from `core`, while `release`
has `base-a` 1 (a build newer than the last release); `game-g` and `kern-k` are the same RPMs
in both.

| Case | Result |
|------|--------|
| Plain `zypper -n up` after the index change | exit 0, no question. "Refreshing service 'varanus'": the three repos and their `.repo` files gone, `varanus:release` added |
| `up`: the newer build | kept (`base-a-2`); nothing reinstalled |
| `zypper -n dup` | exit 0, downgrades `base-a` to the released 1; `game-g`, `kern-k` not reinstalled |
| `zypper -n ref` alone after the change | exit 0, same repo move |

So an update of `varanus-repos` moves every installed system to `:Release` at its next
`zypper up`, `dup` or `ref`. A package built after the last release goes back to the released
build at the next `dup`, and stays at the newer build under `up`.

## varanus-repos 0.2.0 install test (2026-12-25)

Run: the commands in the header of `tests/repos/install-test.sh` (after `tools/local-build
repos`; 0.1.1 is built from `git archive dbf17d2 repos`). 65 pass, 0 fail, 40 s.
Rerun 2026-12-25 after the first release (main at b1bd48d): 67 pass, 0 fail, no NOTE: the key
and refresh cases use `:Release` itself, and the move case's `zypper -n ref` of `varanus:release`
runs: exit 0, no key question.

| Case | Result |
|------|--------|
| Plain `varanus-release`, `-core`, `-gaming`, `-kernel` files, then install 0.2.0 | all four moved to `.rpmsave`; one repo, `varanus:release`, URL `.../Varanus:/Release/x86_64_v3/`, `${varanus_repo_dir}` kept in the file, gpgkey the packaged file |
| Key not in the rpm database | refresh fails with the key question; after the importer, refresh exit 0, no question, `(r ) Yes` |
| Another key's signature | refresh fails, the key isn't imported |
| `varanus_repo_dir` = `x86_64_v4` | the repo points at `x86_64_v4` |
| User disables `varanus:release`, update moves its URL and adds `extra` | moved, still disabled; `extra` enabled |
| 0.1.1 (three repos), then a plain `zypper -n up` with 0.2.0 available | exit 0, no key question; the three repos and their files gone, `varanus:release` listed once, enabled |

`:Release` has no `repodata/repomd.xml` (404) while it has no packages: OBS publishes no
metadata for an empty repo. zypper then fails to build that repo's cache, even under
`--no-refresh` (exit 106, "Repository type can't be determined"). So until the first release
the test refreshes `:Core` instead (same `gpgkey` line, same signing key: "OBS probe"), writes
the plain `varanus-release.repo` disabled, and skips the refresh after the move, each with a
NOTE. Rerun it after the first release (task 3.4) for the real refreshes. The same 404 means
0.2.0 must not reach a system before `:Release` has a release (design D8 keeps that order).

## OBS probe (2026-12-24)

Run: `tests/obs-probe/release/run.sh` (repo root; OBS writes, user OK), then
`PART=signing tests/obs-probe/release/run.sh` for step 5 alone. Throwaway projects
`home:johnny_swingdice:Varanus:RelProbe{,:Testing,:Release}`, package `varanus-cpu-check`
(scmsync `cpu-check/` on main), release targets as decided: build project to `:Testing` to
`:Release`, all `trigger="manual"`. Output: `build-out/obs-probe-release.out`.

| Step | Result |
|------|--------|
| 1. `osc release` build project to `:Testing` | PASS. `:Testing`'s RPM has the build's sha256 and file name (`-0.1.0-1.1`). The copy has no scmsync; its sources are copied with `_scmsync.obsinfo` |
| `osc rebuild` with unchanged sources | The job ran (bcnt 2) and ended `code="unchanged"`: build-compare kept the first RPM. A rebuild alone makes no new binaries |
| 2. Frozen: a new build in the build project (scmsync to 9bee060, whose LICENSE differs) | PASS. New RPM `-0.1.0-2.1`, other sha256; `:Testing` still has the first build's bytes |
| 3. Generic release token (`osc token --create --operation release`, no package), `POST /trigger/release?project=:Testing&package=varanus-cpu-check` | PASS. `code="ok"`; `:Release` has the first build's sha256 and file name. The same call with no package also answers `ok` |
| 4. `OBS:LimitReleaseSourceProject` = `:Testing` on `:Release` | PASS. A release from the build project into `:Release`: HTTP 403 "Source project is not listed in OBS:LimitReleaseSourceProject attribute"; `:Release` unchanged. A release from `:Testing` is still allowed |
| Repos with no `<path>` (`<build><disable/>`, arch only) | Not published: `_result` code and state `broken`, "no build type". `repodata/` is 404 on download.opensuse.org and downloadcontent.opensuse.org |
| 5. Signing, after adding `<path project="openSUSE:Factory" repository="snapshot"/>` to both (builds still disabled; `PART=signing`) | PASS. Both repos `published`, the package `disabled`. `:Testing`'s and `:Release`'s repomd.xml signed by `92F2ED99017F0948`, the same key as `:Core`'s. Each published repo lists only the released build (`-0.1.0-1.1` noarch and src), nothing from the path |
| RPM signature after two releases | Key ID `92f2ed99017f0948`, the same key as `:Core`'s repomd (same bytes as the build) |
| The token at exit | Deleted by the script's EXIT trap: `osc token` lists only the GitHub workflow token |

Also seen (curl, 2026-12-24): `https://api.opensuse.org/public/build/<prj>/_result` and
`.../public/build/<prj>/<repo>/<arch>/<pkg>` answer without login (package codes, repo state,
binary file names); `/build/<prj>/_result` without `/public` answers 401. So a CI can check
build state and compare binaries with no secret.

Cleanup (`PART=cleanup`, user OK, 2026-12-25): the three projects deleted
(`/public/build/...RelProbe/_result` answers 404); no release token left.

## Package lists of the release targets (2026-12-25)
Seen with curl against the empty `:Testing` (created that day) and against `:Core`. A project
with `<build><disable/>` answers `/public/build/<prj>/_result` with its repository state only:
no `<status>` per package, so `_result` can't list released packages there. The anonymous
`/public/source/<prj>` lists a project's packages (200, no login), and a release copies the
sources (probe step 1), so `tools/obs-release` reads `:Testing` and `:Release` packages from
there. Inferred for a target that holds packages; the probe's `osc results` of `:Testing`
(build-out/obs-probe-release/testing-results.txt) was empty too, while `osc ls` listed the package.
Repro: `curl -s https://api.opensuse.org/public/build/home:johnny_swingdice:Varanus:Testing/_result`
and `.../public/source/home:johnny_swingdice:Varanus:Testing`.

## Release test on the host (2026-12-25)
Run: `SERVE=build-out/vm/varanus-mirror tests/release/ci-vm-test.sh > build-out/vm/ci-release.out 2>&1`
(repo root, host QEMU/KVM, Secure Boot on). Candidate and base: the mirror's three signed repos
(`tests/installer/mirror-repos.py`, OBS state of 2026-12-20/24), served on 10.0.2.2:8091, since
`:Testing` and `:Release` hold no packages yet. Forced failure:
`W=build-out/vm/ci-release-force FORCE_MISSING=xone-kmp-cachyos SERVE=... tests/release/ci-vm-test.sh`.

The cloud image differs from an installer's empty root. Each difference the runs found, and
what the test now does about it, as the installer or its post script would:

| Seen | Cause | The test |
|------|-------|----------|
| `kernel-default-base` conflicts with `kernel-default` | in the cloud image only | removes it in the install transaction (`!kernel-default-base`) |
| openSUSE branding not replaced | vendor stickiness against the image's installed packages | `--allow-vendor-change` on the install only; the update half has no such flag |
| `pattern:selinux` and `pattern:varanus_brave` "not installed" | the test's `rpm -q --whatprovides 'pattern() = x'`: rpm can't match a versioned capability | lists `pattern()` providers and matches the value, as the post script's `pattern_pkg` |
| `rpm -e patterns-base-selinux patterns-base-minimal_base` refused | the image's `patterns-base-base` requires `pattern() = minimal_base` | removes `patterns-base-base` too when present (post step 4 otherwise) |
| default target `multi-user.target` | the image's `/etc/systemd/system/default.target` → `multi-user.target` | removes the link; the vendor's `graphical.target` applies |
| default boot kernel-default 7.3.10 (sorts highest), not kernel-cachyos 7.3.8 | the image keeps `GRUB_DEFAULT=0`; `varanus-secureboot default` then changes nothing. Agama writes `GRUB_DEFAULT=saved` (installer.md) | sets `GRUB_DEFAULT=saved`, `update-bootloader --refresh`, then `varanus-secureboot default` (post step 5) |
| boot after enrollment still kernel-default | as designed (decisions.md "Default boot kernel"): the cert is only queued at install | boots twice: MOK enrollment on kernel-default, then kernel-cachyos by default |

Results:

| Run | Fails | Notes |
|-----|-------|-------|
| 3 | 5 | patterns check, default target, default boot (table above), so no greeter |
| 4 | 3 | pattern removal, `GRUB_DEFAULT`, so kernel-default at boot 3. Desktop checks pass on kernel-default |
| 5 | 0 (54 PASS) | install half and update half; times below |
| 6 (final script) | 0 (54 PASS) | same checks as run 5; 35.5 min in all (09:19 to 09:54), both VMs stopped at the end. Install half: `dup` 133 s, install 946 s; update half: `dup` 80 s, install 725 s |
| forced (`FORCE_MISSING=xone-kmp-cachyos`) | 1, exit 1 | `zypper install` FAIL: "varanus-gaming-0.5.0-3.1.noarch requires '(xone-kmp-cachyos if kernel-cachyos)', but this requirement cannot be provided"; the summary names it |

Run 5, install half: cloud image `dup` 154 s (302 upgrades); product install 1185 s (1721 new
packages); 28 installed packages have our vendor, each a file from the candidate repos
(sha256 list in `$W/sha256.txt`). Boot 2: MokManager enrolls the OBS cert, kernel-default
runs, Secure Boot on. Boot 3: kernel-cachyos 7.3.8-1-cachyos by default, system `running`;
`xone-kmp-cachyos` (9 modules) and `xpadneo-kmp-cachyos` (`hid-xpadneo`) load with their
signatures accepted (taint `O`, no `E`). SDDM's greeter has the Varanus theme, Plasma's splash
shows after the test user's login, `plasmashell` runs as that user.
Run 5, update half (a second VM, installed the same way from the base repos, `dup` 173 s,
install 1174 s): the candidate replaces the base repos; `zypper -n dup` exits 0 ("Nothing to
do": base and candidate are the same mirror), no question, no installed package changes
vendor, our 28 packages are the candidate's files. With different base and candidate the
update does real work only after the first release (task 3.4).
Not covered here: the Brave pattern's post step (Brave's repo and app, a vendor's package).

## Release test on the GitHub runner (2026-12-25)
Run: `gh workflow run release.yml --ref main -f test_only=true` (task 2.4), run 51836546598,
runner image `ubuntu-26.04` (20261214.36.1). Candidate: the OBS build repos `:Core`, `:Gaming`,
`:Kernel` (`x86_64_v3`); base: the empty `:Release`. Secure Boot on; the VM has 4 vCPUs, 6 GB
(`tests/lib/vm.sh`), Plasma on llvmpipe. Results from the `release-test` artifact
(`ci-release.out`, `download-speed.txt`).

| Check | Result |
|---|---|
| Fails | 0 (30 PASS), exit 0; `candidate` and `promote` skipped, as `test_only` wants |
| Time | `test` job 9 min 17 s (19:28:49 to 19:38:06 UTC); the script 8 min 24 s. Host run 6: 35.5 min with both halves |
| Install half | cloud image `dup` 3 s (nothing to do); product install 312 s, 1714 new packages (host run 6: 946 s) |
| Download speed, cloud image (318 308 864 bytes), one sample each | `download.opensuse.org` 6.8 s, 46.6 MB/s; `downloadcontent.opensuse.org` 5.3 s, 60.6 MB/s |
| Boots | boot 2 MOK enrollment on kernel-default 7.3.10; boot 3 kernel-cachyos `7.4.0-2-cachyos` by default, system `running` |
| KMPs | xone NOTE (only `0.5.8_k7.3.10_1-2.10`, not installed); xpadneo installed by hand, `hid-xpadneo` loads, signature accepted (taint `O`), kernel unchanged |
| Desktop | SDDM with the Varanus theme, Plasma's splash (6 frames), `plasmashell` 4 s after the login |
| Update half | NOTE "the base repos have no metadata (nothing released yet): update half skipped": the fix after run 7 works |

`download.opensuse.org` is fast enough: the test keeps it. Both hosts were within 1.3 times
of each other in this one sample. Plasma on llvmpipe on the runner came up as fast as on the
host (4 s vs 5 s). This was one run, so nothing here is known about flakiness yet. The faster
install (312 s vs 946 s) is probably the runner's download speed; that is inferred, not measured
on the host.

## First release, bootstrap (2026-12-25)
Run: `gh workflow run release.yml --ref main -f bootstrap=true` (task 3.4, D8 step 2), run
51838579718, 17 min in all (19:46:02 to 20:03:05 UTC), every job success.

| Job | Result |
|---|---|
| candidate (3 min 24 s) | `status`: `left Kernel xone failed`, 26 packages `testing`/`release`. Released the 26 into `:Testing`; `same Core Gaming Kernel Testing` empty, then `wait-published Testing`. `candidate.txt`: 46 binary RPMs of 26 packages |
| test (9 min 17 s) | 0 fail; 27 installed packages with our vendor, each a file of `:Testing`. xone: "has: none" (not in `:Testing`), not installed. Update half skipped (`:Release` empty) |
| promote (2 min 34 s) | `:Testing` unchanged since candidate, the test's RPMs all in it; released into `:Release`, `same Testing Release` empty |

Check after the run (scratchpad script, stdlib): `:Testing` and `:Release` publish the same 72
RPMs (binary and src) with the same checksums in `primary.xml`. The 27 RPMs the test installed,
downloaded from `:Release` (`download.opensuse.org`), pass `sha256sum -c` against the test's
`sha256.txt` (27 OK). `:Release` now has a signed `repomd.xml` (`repomd.xml.asc` HTTP 200).
OBS's `primary.xml` checksums are sha512, not sha256: compare by downloading, or with sha512.

Nothing new (run 51844963026, `gh workflow run release.yml --ref main`, 20:40 UTC): candidate
success with `::warning::Left out: Kernel/xone (failed)` and `::notice::Nothing new: :Release has
every build.`; test and promote skipped; nothing released.

Unsettled builds (run 51846512443, dispatched about 1 min after the push of 74b48f1, which
changed `varanus-repos` and `varanus-installer`): candidate success, its `status` lists
`unsettled Core - published dirty`, `unsettled Core klassy blocked`, `unsettled Core
plasma-panel-colorizer blocked`, `unsettled Gaming - published dirty`, `unsettled Gaming Bottles
blocked`, `left Kernel xone failed`, then `::notice::Nothing released: a build is not settled
(above).`; test and promote skipped. OBS also queued packages we didn't change (`klassy`,
`plasma-panel-colorizer`, `Bottles`); why (our change or a Factory one) is not checked.

Forced test failure (run 51847176667, `-f force_missing=varanus-base`, 20:59 to 21:05 UTC):
candidate released `varanus-installer` 0.3.0 and `varanus-repos` 0.2.0 into `:Testing`; the
test VM's `zypper install` FAILed (varanus-base locked), `fails: 1`. But the `test` job passed
and `promote` ran: GitHub's default shell is `bash -e` with no pipefail, so
`ci-vm-test.sh | tee` returned `tee`'s 0. Promote then failed by chance (exit 2: `awk` found no
`ours.txt`, which the test writes only after the install). `:Release` unchanged (`list Release`
before and after equal, 46 RPMs). A failure after the install would have released an untested
candidate. Fix: `defaults: run: shell: bash` (`-eo pipefail`), promote also requires
`fails: 0` in the test's `ci-release.out`, and the install FAIL line now names the package
(`providing varanus-base…`, `remove lock … varanus-base…`).

Rerun with the fix (run 51848901117, 875fdf0, same input, 21:14 to 21:18 UTC): candidate success
(nothing new for `:Testing`), `test` failure: `FAIL zypper install: … providing
varanus-base.noarch = 0.9.0-3.1; Solution 2: remove lock to allow installation of
varanus-base-0.9.0-3.1.noarch…`, `fails: 1`, exit 1; `promote` skipped; `list Release` equal to
the bootstrap state.

## Second release, the first with an update half (2026-12-25)
Run: `gh workflow run release.yml --ref main` (run 51849525613, 21:19 to 21:41 UTC, 22 min;
test job 18 min, script 16 min 51 s). Candidate: `varanus-repos` 0.2.0-1.1 and
`varanus-installer` 0.3.0-1.1 (already in `:Testing` from run 51847176667), the rest as
released. Base: `:Release` with the bootstrap release.

| Check | Result |
|---|---|
| Fails | 0 (47 PASS); candidate, test, promote success |
| Install half | product install 374 s (1714 new); xone NOTE, xpadneo loads; desktop as before |
| Update half | second VM installed from `:Release` (354 s); the test then swaps its repo `base-1` (`:Release`) for `candidate-1` (`:Testing`); `zypper -n dup` exit 0, "1 package to upgrade": `varanus-repos` 0.1.1-3.1 to 0.2.0-1.1; no question, no vendor change, our 26 packages are the candidate's files |
| After promote | `:Release` has `varanus-repos-0.2.0-1.1` and `varanus-installer-0.3.0-1.1`; `status` exit 0, only `left Kernel xone failed` |

The update half's repos are the test's own (`zypper ar`), not the ones the `varanus-repos`
service writes, so this run checks the package update, not the service's move from three
repos to one. That move is `tests/repos/install-test.sh` (67 pass after the first release).

Checks after the run (task 6.1): the 27 RPMs the test installed, downloaded from `:Release`,
pass `sha256sum -c` against the run's `sha256.txt` (27 OK, `varanus-repos-0.2.0-1.1` among
them). `tests/repos/install-test.sh` with the released RPMs in place of a local build
(`varanus-repos-0.2.0-1.1.noarch.rpm` and its `.src.rpm` from `:Release` mounted at `/rpms`,
the header's command otherwise): 67 pass, 0 fail, no NOTE; the move case installs 0.1.1, then
`zypper -n up` (exit 0, no key question) takes 0.2.0-1.1, the three repos and their files are
gone, `varanus:release` is listed once, enabled, and refreshes (exit 0, no key question).

## Agama install from the one repo (2026-12-25)
Run (task 4.3): `tests/installer/mirror-repos.py` (default project from `repos/repoindex.xml`:
`Release`; 44 s, 268 MB, signed metadata copied), then
`MIRROR=1 tests/installer/agama-vm-test.sh > build-out/vm/agama-release-43.out 2>&1`: stock
Agama ISO, local `varanus-installer` 0.3.0-0, Secure Boot on, 34 min (22:24 to 22:58 UTC).
0 fail (220 PASS), the VM powered off.

| Check | Result |
|---|---|
| Profile | 1 repo (`mirror-varanus-release`), no Brave repo, onlyRequired; install 10 min, rc 0 |
| Post script | `plain varanus repo files removed: 0; service repos: 1`; the service's `varanus:release` disabled in the target by the test's mirror post script |
| Installed system | only `mirror-varanus-release` enabled, before and after `zypper refresh`; the service's repo present, disabled, never refreshed |
| `vm-release-check.sh` (`release_check`) | `zypper ls` the `varanus` service; `zypper lr` `release` once, its only repo; no plain varanus-release/core/gaming/kernel repo file; the key removed, `varanus-repos` 0.2.0 reinstalled with `rpm -U --force`, the import timer puts the key back, `zypper -n refresh -f` (6 repos) exit 0, no key question |
| Boots | kernel-default 7.3.10 first (MOK), then kernel-cachyos; GRUB theme, splash and desktop checks pass |

## Agama install from OBS (2026-12-25)
Run (task 5.2): `tests/installer/agama-vm-test.sh` with no `MIRROR`: stock Agama ISO, local
`varanus-installer` 0.3.0-0, Secure Boot on, packages from download.opensuse.org and
`:Release`. Install 21 min, rc 0; 0 fail (212 PASS), the VM powered off.

| Check | Result |
|---|---|
| Profile | 1 repo (`varanus-release`, the profile's extraRepository), no Brave repo, onlyRequired |
| Post script | Agama wrote `varanus-release.repo`; post removed it (`plain varanus repo files removed: 1; service repos: 1`), so the service's `varanus:release` is the only one left |
| Installed system | `zypper lr -E -u`: one enabled Varanus repo, `varanus:release` at `:Release`; `zypper -n refresh varanus:release` exit 0; our 25 installed packages are all in it |
| `vm-release-check.sh` | as in the mirror run (service, one repo, key re-import, refresh of 6 repos exit 0) |
| Boots | kernel-default 7.3.10 first (MOK), then kernel-cachyos 7.4.0-2; desktop, fonts, Brave, Baloo, USB checks pass |

The informational line `varanus repos in the target` read 2 (`zypper lr -u | grep -ci varanus`,
enabled or not); the strict check on enabled repos read exactly one. The second line was not
looked at before the VM was removed (unverified: a disabled entry or a wrapped row).

## ISO from :Release (2026-12-26)
Task 5.3: `obs/images.meta.xml` paths `:Release` (then Factory snapshot) instead of `:Core`;
applied with `osc meta prj -F`, read back equal. OBS rebuilt `agama-installer:Varanus_KDE` by
itself (Build6.6, succeeded). Its `_buildenv` takes 3 packages from `:Release`
(`varanus-installer` 0.3.0-1.1, `grub2-branding-varanus`, `plymouth-branding-varanus`), 1248
from `openSUSE:Tumbleweed` (Factory's snapshot repo), none from `:Core`. The ISO's `.packages`
file still names `:Core` in each package's disturl: a released binary keeps the disturl of the
project it was built in, so read the source repo from `_buildenv`, not from `.packages`.

A release alone doesn't always rebuild the ISO (2026-12-27): release run 52138632886 put
`varanus-installer` 0.3.2 in `:Release` at 16:54 UTC, and 15 minutes later
`agama-installer:Varanus_KDE` was still Build7.1, `succeeded`, not marked dirty. `osc rebuild
home:johnny_swingdice:Varanus:Images agama-installer:Varanus_KDE x86_64_v3 x86_64` built
Build7.2 (about 25 min, then published under `x86_64_v3/iso/`). The build history does show one
rebuild with unchanged sources (0.1.0-6.6 to 6.7, 2026-12-27 07:00 UTC), whose trigger wasn't
checked. Why OBS skipped this one isn't known. After a release that changes an ISO package,
check `osc buildhist` and trigger a rebuild if needed. Again on 2026-12-28: release run
52328851032 promoted varanus-installer 0.3.3 at about 16:08 UTC; at 16:15 the ISO was still
Build7.2, not dirty; `osc rebuild` built Build7.3 (published 17:04 UTC). Again on 2026-12-29:
release run 52588801350 promoted varanus-installer 0.4.0 at 19:06 UTC; at 19:24 the ISO was still
Build7.4, not dirty; `osc rebuild` built Build7.5 (published about 19:45 UTC). Again on 2026-12-30:
release run 52860646970 promoted varanus-installer 0.5.0 at 23:39 UTC; at 23:42 the ISO was still
Build7.5; `osc rebuild` built Build7.6 (23:57 UTC).

OBS down (2026-12-29): release run 52586575153 started during an OBS maintenance window
(api.opensuse.org answered HTTP 503 from about 18:32 to 18:38 UTC). `tools/obs-release status`
retried 4 times over 30 s, then exited 1, and the candidate job failed with nothing released
and no summary line. The candidate step now writes obs-release's error to the run summary and
still fails (checked with a stub that exits 1 the same way; not yet seen in a real run).
Re-dispatched after OBS came back: run 52588801350 released as usual.

## Published ISO install (2026-12-26)
Task 6.2. ISO `varanus-installer.x86_64-0.1.0-Varanus_KDE-Build6.6.iso` (the first from
`:Release`), downloaded from download.opensuse.org to `build-out/vm/varanus-iso/6.6/`, sha256 OK.
`[SECUREBOOT=0] ISO=build-out/vm/varanus-iso/6.6/varanus-installer*.iso tests/installer/agama-vm-test.sh`,
no `MIRROR`, no local RPMs: every package from download.opensuse.org and `:Release`.

| Run | Install | Result |
|---|---|---|
| Secure Boot on | 24 min, rc 0 | 0 fail (219 PASS): ISO boot menu and label; one enabled Varanus repo, `varanus:release` at `:Release`, refresh exit 0, our 25 installed packages all in it; `vm-release-check.sh`; MOK, kernel-default then kernel-cachyos 7.4.0-2; desktop |
| Secure Boot off | 24 min, rc 0 | 0 fail (163 PASS): the same repo checks; kernel-cachyos first boot; desktop |

An unreleased `:Core` build: `varanus-base` 0.9.1 (commit a974da1, a spec comment only) built in
`:Core` while `:Release` still had 0.9.0-3.1. On the kept Secure Boot disk,
`MIRROR=0 NEWER_IN_CORE=varanus-base tests/release/vm-release-check.sh`: 0 fail. `zypper -n lu`
lists no `varanus-base` update; with `:Core` as a temporary repo (`zypper -p <url> lu`, the
control) it lists `0.9.0-3.1 -> 0.9.1-1.1`.

## Optional controller KMPs in the release test (2026-12-25)
Run 7 of `tests/release/ci-vm-test.sh` on the OBS build repos, host, Secure Boot on (task 8.4):
`W=build-out/vm/ci-release-84 CANDIDATE="$obs/Core/x86_64_v3/ $obs/Gaming/x86_64_v3/ $obs/Kernel/x86_64_v3/" tests/release/ci-vm-test.sh`
(`obs=https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:`).

| Check | Result |
|---|---|
| `varanus-gaming` 0.6.0-1.1, kernel-cachyos 7.4.0.1-2.1 (uname `7.4.0-2-cachyos`) | installed, 27 packages with our vendor, sha256 list written |
| xone (`:Kernel` failed on 7.4; candidate has only `0.5.8_k7.3.10_1-2.10`) | NOTE, not installed |
| xpadneo `0.10.5_k7.4.0_2-4.1` | `zypper install` exit 0, kernel unchanged; `hid-xpadneo` loads, signature accepted (taint `O`) |
| Desktop | plasmashell 5 s after the login |
| Update half, `BASE_REPO` = empty `:Release` | FAIL: no `repomd.xml` (HTTP 404), `zypper ref` fails |

The KMP suffix `_k<kver>_<n>` and the uname `<kver>-<n>-cachyos` both take `<n>` from the
kernel's checkin count (`source_rel` in `kernel-cachyos.spec`), so the test matches them.
Fix after run 7: the update half first checks each base repo's `repomd.xml` from the host; with
none, a NOTE and no second VM. Not rerun yet (task 2.4 runs it on the runner).
`tools/obs-release status` the same day: `left Kernel xone failed`, nothing else unsettled.

## Third release, the first with a new kernel (2026-12-26)

Run 51982493863 (dispatched by hand after the klassy fix, desktop-look.md "klassy build
race"; candidate: kernel-cachyos `7.4.0.5-1.1`, `varanus-base` 0.9.1, klassy and others):
install half PASS; update half 1 FAIL, nothing released. `zypper dup` from `:Release`
installed `kernel-cachyos-7.4.0.5-1.1` as a NEW package next to `7.4.0.1-2.1` (kernels are
multiversion; purge-kernels removes old ones later), and the check "our packages are the
candidate's files" counted the old kernel as stale. Fix in `tests/release/ci-vm-test.sh`: a
package providing `multiversion(kernel)` may keep old builds when the candidate's build of
the same name is installed too (NOTE line); anything else not from the candidate still FAILs.
Checked offline on the run's artifact files: the old kernel is `kept`; with no multiversion
list, or without the candidate's kernel installed, it is `stale`.

Known gap, released as is (user's choice, 2026-12-26): `7.4.0.5-1.1` has uname
`7.4.0-1-cachyos`, below the released `7.4.0.1-2.1` (`7.4.0-2-cachyos`). `varanus-secureboot`
sets the default to the newest uname (`sort -V`), so updated systems keep booting
`7.4.0-2-cachyos` until 7.4.1 arrives in the new `Version:` form (openspec/changes/
fix-kernel-version, kmp.md "kernel-cachyos version fix"). Fresh installs boot `7.4.0-1-cachyos`.
Rejected: two no-op kernel commits to reach checkin 3 (uname `7.4.0-3-cachyos`; two kernel
and KMP rebuilds), and ordering kernels by RPM version in `varanus-secureboot` (matters only
until 7.4.1). The update half can't see this: it boots kernel-default (cert not enrolled).
