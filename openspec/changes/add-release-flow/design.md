# Design: add-release-flow

## Context

See proposal.md for why. The flow is settled in decisions.md "Release flow" (user's choices,
2026-12-24): a frozen `:Testing`, a package VM test on the GitHub runner, a daily cron, and
users and the installer move to `:Release` in the same change. It builds on "Our repos on
installed systems" (the `varanus` service in `varanus-repos`), "Planned OBS project layout",
"Source delivery" (scmsync from main) and "KMPs for kernel-cachyos". Evidence:
docs/research/release-flow.md.

What the design builds on in this repo:
- `:Core`, `:Gaming` and `:Kernel` build every push (scmsync, `.obs/workflows.yml`). Their
  repos are what `repos/repoindex.xml` (aliases `core`, `gaming`, `kernel`) and
  `installer/profile.json` (`extraRepositories` `varanus-core`, `-gaming`, `-kernel`) point at.
- `:Images` paths to `:Core` for `varanus-installer` (`obs/images.meta.xml`).
- `tests/lib/vm.sh`: a Tumbleweed cloud image under QEMU/KVM with OVMF (Secure Boot with
  Microsoft keys), ssh as root, and MokManager driven over the QEMU monitor.
  `tests/kernel-cachyos/vm-boot-test.sh` uses it to boot kernel-cachyos under Secure Boot and
  modprobe each KMP module ("No such device" means the signature was accepted).
- `tests/installer/look-check.sh` `look_login`: SDDM's greeter, the Varanus login theme, a
  typed password and Plasma's splash. `tests/varanus-firstboot/vm-update-test.sh`: `up` and
  `dup` with a vendor comparison.
- Daily workflows that push to main: `kernel-bump.yml` 05:17, `kmp-sync.yml` 05:47,
  `release-sync.yml` 06:17 (UTC). `xone` in `:Kernel` has failed since kernel 7.4 (roadmap:
  Factory still has 0.5.8).

OBS, GitHub and Tumbleweed behavior relied on, and where it was seen:

| Behavior | Where |
|---|---|
| `osc release` copies binaries without rebuilding. The copy in the target has the same RPM bytes and no scmsync (sources and `_scmsync.obsinfo` copied) | OBS probe step 1, 2026-12-24 (release-flow.md "OBS probe") |
| `osc rebuild` of unchanged sources ends "unchanged": build-compare keeps the old RPM, so only a source or dependency change makes new binaries | Job history of the probe package, 2026-12-24 (bcnt 2, `code="unchanged"`) |
| A new build in the build project leaves the target's RPM as released (frozen) | OBS probe step 2, 2026-12-24 |
| A release token with no package releases `:Testing` into `:Release` over `/trigger/release`, one package per call | OBS source read; probe step 3, 2026-12-24 |
| `OBS:LimitReleaseSourceProject` on the target refuses releases from other projects (HTTP 403) and allows the listed one | OBS source read; probe step 4, 2026-12-24 |
| A repository with no `<path>` is `broken` ("no build type") and never publishes | Probe, 2026-12-24 |
| `:Testing` and `:Release` repo metadata is signed with the home project's key, which `varanus-repos` pins. A path to Factory publishes only the project's own binaries | Probe step 5, 2026-12-24 |
| `https://api.opensuse.org/public/build/<prj>/_result` and `.../<repo>/<arch>/<pkg>` answer without login (build codes, repo state, binary file names). The same path without `/public` asks for a login | curl, 2026-12-24 (this design) |
| Free GitHub-hosted x64 Linux runners expose `/dev/kvm` (a udev rule makes it usable) | release-flow.md "Sources read" |
| A `varanus-repos` update from three repos to one moves the system at the next `up`, `dup` or `ref`, with no question. `dup` downgrades an unreleased newer build | release-flow.md "Moving the service to one repo" |
| Released RPMs keep their build vendor `obs://build.opensuse.org/home:johnny_swingdice` (same bytes) | Inferred from probe step 1 |

## Goals / Non-Goals

**Goals:**
- Installed systems and the installer take Varanus packages only from `:Release`.
- `:Release` holds only RPMs the release test installed, byte for byte.
- A failed test, failed build or unsettled build releases nothing and says why.
- The CI holds one release token. It can't change sources or project config.

**Non-Goals:**
- Unreviewed new kernel series (decisions.md "kernel-cachyos bumps"; a later choice).
- Releasing the ISO. `:Images` builds from `:Release`, but the ISO isn't gated by the test.
- The full Agama ISO install in CI. It stays a local test (`agama-vm-test.sh`).
- `:Optimized`. It gets a release target when it exists.
- Removing packages from `:Testing` and `:Release` automatically (D3).

## Decisions

### D1. Two projects that build nothing, and manual release targets
`obs/testing.meta.xml` and `obs/release.meta.xml`, like the probe's: `<build><disable/>`, one
repository `x86_64_v3` (arch `x86_64`), publish on. The repository paths to
`openSUSE:Factory/snapshot` only for its build type: with no path OBS marks it "broken: no
build type" and publishes nothing. With the path, both publish, signed with our key (probe, 2026-12-24). `:Testing`'s repository has a
`releasetarget` to `:Release` with `trigger="manual"`. `:Core`, `:Gaming` and `:Kernel` each get
`<releasetarget project="...:Testing" repository="x86_64_v3" trigger="manual"/>`. `:Release`
carries the attribute `OBS:LimitReleaseSourceProject` = `home:johnny_swingdice:Varanus:Testing`
(`osc meta attribute`, recorded in the meta file's comment, as attributes aren't part of
project meta). Package names are unique across the three build projects, so one flat
`:Testing` holds them all. Later CPU targets add a repository to each project, as for the
build projects.

### D2. CI auth: one generic release token, reads from the public API
The GitHub secret `OBS_RELEASE_TOKEN` is an `osc token --create --operation release` token
with no package. It runs as our user, so a leak lets anyone release any built package of ours
into any of our release targets. It can't change sources, metas or delete anything.
`:Release`'s source limit keeps it to `:Testing` there. Reads (build results, binary lists,
repo state) use `/public/` and need no secret. Every call that carries the token goes through
one tool (D3) that never prints it.
Alternatives: our password (too much power); one token per package (28 secrets to keep in
step with the package list).

### D3. `tools/obs-release`: candidate, release, compare
A Python 3 stdlib tool, the only code that talks to OBS in the workflow:
- `status`: read `_result` of `:Core`, `:Gaming`, `:Kernel`. Settled means every package's
  code is `succeeded`, `disabled` or `excluded`, and each repo's state is `published`. Any
  `scheduled`, `building`, `dispatching`, `signing`, `finished`, `blocked`, `failed`,
  `unresolvable` or `broken` makes the run end with nothing released, naming the package and
  code. The exception is the optional controller KMPs, `xpadneo` and `xone` in `:Kernel`
  (decisions.md "KMP install", "Release flow", changed 2026-12-25): any state of theirs other
  than settled leaves that package out of the candidate, named in the output, and holds
  nothing else. Otherwise, compare each package's RPM file names (`<binary filename>` without
  `.src.rpm`, `_buildenv`, logs) with the same package in `:Testing` and `:Release`. File
  names carry the release number, which grows with every build that OBS keeps, and a released
  copy keeps its names (probe step 1). The tool prints which packages differ.
- `release SRC [PKG...]`: one `POST /trigger/release?project=SRC&package=PKG` per package.
  The token comes from the environment.
- Package lists: `_result` for the build projects. `:Testing` and `:Release` build nothing,
  so `_result` lists none of their packages; `/public/source/<prj>` does, since a release
  copies the sources (curl, 2026-12-25).
- `same A B`: true when every package of A has the same RPM file names in B.
- `wait-published PRJ`: wait for the repo state `published`.
- `list PRJ`: each binary RPM's package and file name, the candidate's fingerprint for
  `promote`.
- `orphans`: packages in `:Testing` or `:Release` that no build project has. The token can't
  delete, so the run lists them in its summary and a person removes them (`osc rdelete`, user
  OK).
Alternative: shell with curl and grep, as the probe does (too fragile for XML and state
tables).

### D4. The release test, `tests/release/ci-vm-test.sh`
Runs on the host and on the runner. It is built on `tests/lib/vm.sh`, with the Secure Boot
firmware (Microsoft keys). Inputs: `CANDIDATE` and `BASE_REPO` (repo URLs, defaults `:Testing`
and `:Release`), the cloud image and OVMF files. On the runner, OVMF comes out of Tumbleweed's
`qemu-ovmf-x86_64` in an `opensuse/tumbleweed` container, the same files the host tests use.
1. Fresh install. Boot the cloud image. Add the candidate as a plain repo with the key that
   `varanus-repos` ships (from this repo, not the network). Install the installer's set the
   way the installer does: switch to `varanus-release` with `--force-resolution` (archived
   add-release-package task 2.5), then `mandatory_packages` and the default user pattern's
   packages from `installer/varanus.yaml`, with `--no-recommends`. Log the sha256 of every
   Varanus RPM installed (from the zypper cache, `keeppackages` on). Reboot, enroll the MOK
   over the monitor, and boot. Check: `uname -r` is kernel-cachyos's, `mokutil --sb-state`
   says enabled, and each `*-kmp-cachyos` module loads or fails only with "No such device".
   SDDM's greeter shows the Varanus theme, and a test user's login starts Plasma (`look_login`,
   plus `plasmashell` running as that user).
2. Update. A second VM installs the same way from `BASE_REPO`. Then its Varanus repo points
   at the candidate and `zypper -n dup` runs. Check: exit 0, no question, no installed package
   changes vendor (as `vm-update-test.sh`). With an empty `:Release` (the first release) this
   part is skipped with a NOTE.
Each check is a PASS or FAIL line. The script exits non-zero on any FAIL, and the summary names
the failed checks. Logs, screenshots and the sha256 list go to the run's artifacts.
Alternative: install with Agama in CI (rejected in the decision).

### D5. `.github/workflows/release.yml`
Daily at 11:37 UTC, after the pushing workflows and the OBS builds they start, and by hand
(`workflow_dispatch`: `bootstrap` for the first release; `test_only` with `candidate` and
`base` for the test job alone; `force_missing` to make the test fail on purpose). Top-level
`permissions: contents: read`. `concurrency: release`, `cancel-in-progress: false`, so two
runs never touch `:Testing` at once. Jobs:
1. `candidate`: `obs-release status`. When nothing differs from `:Release`, or a build isn't
   settled, it ends green with the reason in the summary. Otherwise it releases each package
   that differs from `:Testing` into `:Testing`, then runs `status` again. The run ends with
   nothing tested if a build changed meanwhile, or `same Core+Gaming+Kernel Testing` is false
   (a mixed candidate). Then `wait-published :Testing`.
2. `test` (needs `candidate`, `timeout-minutes: 180`): the udev rule for `/dev/kvm`, QEMU and
   socat from Ubuntu, `ci-vm-test.sh`. Artifacts are uploaded always.
3. `promote` (needs `test`): the test's `ci-release.out` says `fails: 0`, `list Testing` equals the `candidate` job's (no change since
   the test), and every RPM of ours the test installed is a `:Testing` file (so a stale
   mirror can't pass an older build). Then `release :Testing` for each package that differs
   from `:Release`, then `same Testing Release`. The summary lists the released NEVRAs and
   `orphans`.
An empty `:Release` releases nothing unless the run is by hand with `bootstrap`: until then
the test has no update half. After the release calls, `candidate` waits until `:Testing`
has every binary before `wait-published` (a precaution: whether OBS copies them before the
call returns is unverified).
Every step runs with `shell: bash` (`-eo pipefail`), so `ci-vm-test.sh | tee` fails with
the test (run 51847176667). Third-party actions are pinned to SHAs. The token is used only in `candidate` and `promote`.
Alternative: one job (simpler, but a test failure would hold the token's step logs together
with the VM's).

### D6. `varanus-repos` 0.2.0: one repo
`repos/repoindex.xml` lists one repo, alias `release` (zypper: `varanus:release`), at
`%{obsurl}/Release/${varanus_repo_dir}/`, with the same key and settings. `%post`'s `.rpmsave`
list adds the plain `varanus-release.repo`, which the installer writes now (D7). The comment
paths that name the archived change are fixed in the same bump (roadmap note). An installed
system moves at its next `up`, `dup` or `ref` (research, `service-move-test.sh`). The
`varanus-repos` that moves it arrives from `:Core` before it is released (Risks).

### D7. Installer and ISO
`installer/profile.json` `extraRepositories`: one entry, alias `varanus-release`, the
`:Release` URL, the same fingerprint. Post step 4c removes the plain `varanus-release.repo`
(and its `.rpmsave` and cache), as it does the three aliases now. Older aliases stay in the
removal list until the ISO built from `:Release` is published. `tests/installer/mirror-repos.py`
reads `repoindex.xml` and follows by itself. The alias map in `agama-vm-test.sh` and the checks
in `post-repos-test.sh`, `install-test.sh` and `vm-release-check.sh` change to one repo.
`tools/recommends-drift-solve` lists Core, Gaming and Kernel itself (found 2026-12-25, not from the profile as first thought); task 5.2 moves it to the profile's repo once `:Release` has a release.
`obs/images.meta.xml` paths to `:Release` instead of `:Core`. It is applied only once
`:Release` holds the new `varanus-installer`.

### D8. Roll-out order
1. Projects, targets and the attribute (user OK). The probe projects are deleted.
2. The workflow and secret (user OK). The first run by hand with `bootstrap` releases today's
   builds (still with the three-repo `varanus-repos`) after the install half of the test.
3. Push `varanus-repos` 0.2.0 and `varanus-installer`. They build in `:Core`, and the next
   run tests and releases them. This run's update half is the first real one.
4. Repath `:Images`. The ISO rebuilds from `:Release`, and the published ISO is installed
   (task 6.2).
No Varanus release has users yet, so the order guards our test VMs and the published ISO, not
existing systems.

## Risks / Trade-offs

- [One failed build blocks every release] → Chosen (decisions.md "Release flow", changed
  2026-12-25): `:Release` is never a mix. Changed again 2026-12-25: `xpadneo` and `xone` are
  exempt, since users install them by hand and the previous kernel keeps its KMP
  (docs/research/kmp.md "Kernel update with no matching KMP"). Today `xone` fails on 7.4; the
  first release no longer waits for a fixed xone.
- [Release into `:Release` isn't atomic: one call per package] → The calls run back to back,
  and OBS publishes after the copies. A refresh in between can see a mix for a few minutes.
  If a call fails, the run fails, and the next run releases what still differs. Accepted.
- [`varanus-repos` 0.2.0 reaches systems still on `:Core` before it's tested] → It only moves
  repos, and `service-move-test.sh` covers that. There are no users yet. Accepted, once.
- [GitHub runner time and flakiness: 4 vCPU, no GPU, Tumbleweed mirrors] → A 180 min job
  timeout. Plasma runs on llvmpipe, as in our VMs. Rerun by hand. A flaky run releases
  nothing, never something untested.
- [Token leak] → D2's limits. Rotate with `osc token --delete` and a new secret.
- [Packages removed from a build project stay in `:Release`] → `orphans` in the summary (D3).

## Migration Plan

D8. Rollback: point `repoindex.xml` back at the three build projects in a `varanus-repos`
bump released from `:Core`, and repath `:Images` to `:Core`. The two projects can stay.

## Open Questions

- Is `download.opensuse.org` fast enough for `:Testing` on the runner, or should the test use
  `downloadcontent.opensuse.org` (no mirror redirect)? Answered (2026-12-25, task 2.4): fast
  enough, kept. 46.6 MB/s vs 60.6 MB/s for the cloud image, one sample each; the product
  install took 312 s (release-flow.md "Release test on the GitHub runner").
- Plasma under llvmpipe on a 4 vCPU runner: login time and stability. Answered (2026-12-25,
  task 2.4): `plasmashell` 4 s after the login and the splash shows, the same as on the host.
  This was one run; flakiness is still unknown, so the daily runs will show it.
