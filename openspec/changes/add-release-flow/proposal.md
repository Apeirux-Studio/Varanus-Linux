# Proposal: add-release-flow

## Why

Installs and updates take our packages straight from the build projects `:Core`, `:Gaming`
and `:Kernel`. Every push that builds on OBS reaches users at their next update, tested or
not. A kernel series bump, a KMP sync or a broken desktop package goes out before anything
has booted it. This is roadmap order item 3; the flow was decided 2026-12-24 (decisions.md
"Release flow").

## What Changes

- New OBS projects:
  - `:Testing`: a frozen candidate. Nothing builds there; it only receives releases.
  - `:Release`: the one repo users install from. It accepts releases from `:Testing` only
    (`OBS:LimitReleaseSourceProject`).
  - `:Core`, `:Gaming` and `:Kernel` get a manual release target into `:Testing`, and
    `:Testing` one into `:Release`.
- New workflow `.github/workflows/release.yml` (daily, and by hand):
  1. When every build in the three projects has settled and something differs from
     `:Release`, release them into `:Testing`.
  2. Run the release test on the runner.
  3. On a pass, release `:Testing` into `:Release`.
  The CI holds one OBS release token, not our password.
- New release test (`tests/release/ci-vm-test.sh`): a Tumbleweed cloud image under QEMU/KVM
  with Secure Boot on. It installs the Varanus set from `:Testing` the way the installer
  does, enrolls the MOK, boots kernel-cachyos, and checks that the KMPs load and that SDDM
  and Plasma start. Then it updates a system installed from the current `:Release` to the
  candidate. It runs on a GitHub runner and on the host.
- `varanus-repos` (`:Core`): the `varanus` service lists one repo, `varanus:release`, in
  place of `core`, `gaming` and `kernel`. Installed systems move at their next
  `zypper up`, `dup` or `ref` (docs/research/release-flow.md "Moving the service to one repo").
- Installer (`varanus-installer`, `:Core`): the image profile's `extraRepositories` become
  the one `:Release` repo. The post script also removes Agama's plain `varanus-release.repo`
  file.
- ISO (`agama-installer`, `:Images`): `:Images` builds from `:Release` instead of `:Core`, so
  the ISO carries only released packages.
- Not in this change: pushing new kernel series without review (decisions.md "kernel-cachyos
  bumps" allows it once `:Release` is gated; a later choice). Releasing the ISO itself. The
  full Agama ISO install stays a local test. `:Optimized` gets its release target when it
  exists.

## Capabilities

### New Capabilities
- `tested-releases`: what reaches users. Installs and updates take Varanus packages only from
  `:Release`. A build reaches `:Release` only after the release test passed on exactly those
  binaries. A failed or unsettled build releases nothing.

### Modified Capabilities
- `update-repos`: the service gives one Varanus repo (`:Release`) instead of three; scenarios
  that count three repos change.

## Impact

- OBS (user OK): new projects `home:johnny_swingdice:Varanus:Testing` and `:Release`
  (`obs/testing.meta.xml`, `obs/release.meta.xml`), release targets added to
  `obs/{core,gaming,kernel}.meta.xml`, and `obs/images.meta.xml` repathed. All applied with `osc meta`.
- GitHub (user OK): the secret `OBS_RELEASE_TOKEN` and the new workflow.
- Packages: `varanus-repos` (new repoindex), `varanus-installer` (profile, post script), the
  ISO rebuild.
- Tests: new `tests/release/ci-vm-test.sh`; `tests/repos/install-test.sh`,
  `tests/installer/post-repos-test.sh`, `tests/release/vm-release-check.sh` and
  `tests/installer/agama-vm-test.sh` (`MIRROR=1`, `mirror-repos.py`) count one repo.
- `tools/recommends-drift` reads the repo list from the profile: check that it follows.
- Decisions relied on: "Release flow", "Our repos on installed systems", "Planned OBS project
  layout", "Source delivery", "KMPs for kernel-cachyos".
