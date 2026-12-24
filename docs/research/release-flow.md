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

## OBS probe (2026-12-24)

Pending: `tests/obs-probe/release/run.sh` (throwaway projects
`home:johnny_swingdice:Varanus:RelProbe{,:Testing,:Release}`, package `varanus-cpu-check`).
