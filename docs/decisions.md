# Decisions

## Settled

### Name: Varanus OS (2026-12-13)
The distribution is "Varanus OS". Package and project prefix stays `varanus` (e.g.
`varanus-settings`, `home:<user>:Varanus`), and so does the GitHub repo name
(`Varanus-Linux`): about 30 OBS scmsync URLs point at it.
Reason: chosen by the user.
Alternatives considered: keep "Varanus Linux" (possibly already in use for a use-based
trademark filing through public downloads; "Varanus OS" is intent-to-use until an ISO ships
under that name, roadmap "Name and trademark").
Rename timing: docs, Claude config, OBS titles and legal files (`TRADEMARKS.md`, the
`LICENSE` copyright lines; the user's OK, 2026-12-13) now; text inside packages (Summary, %description,
config comments, the installer's product name and CPU message, the ISO's kiwi file) at each
package's next version bump.
Changed 2026-12-13: was "Varanus Linux" (the name since the project began).

### License: MIT (2026-12-03)
Chosen for maximum reuse, including by openSUSE, and to match openSUSE's spec-file
fallback convention. Per-file SPDX exceptions: kernel patches/config are
`GPL-2.0-only`, artwork is `CC-BY-SA-4.0`. The name and logo are reserved in
`TRADEMARKS.md`, and forks must rebrand. GPL-3.0-or-later was the alternative considered.

### CPU target: x86-64-v3 first; v4 and znver4 later
- Name the OBS repository `x86_64_v3` from the start. Scope flags in prjconf with
  `%if "%_repository" == "x86_64_v3"` so that adding `x86_64_v4` / `znver4` later
  only means adding repositories, with no restructuring.
- The `i586` arch in the same repo keeps baseline flags, since the 32-bit gaming
  libraries can't use v3.
- v3 means Intel Haswell (2013) and newer, and AMD Excavator/Zen and newer. The ISO
  and the add-on repo must check the CPU before installing and refuse on non-v3 CPUs.
  The check: `/lib64/ld-linux-x86-64.so.2 --help` lists the supported glibc-hwcaps levels.
- When v4/znver4 arrive, add CachyOS-style automatic repo selection by CPU.

### CPU-target flags: defined once in `:Core`'s prjconf, inherited by path (2026-12-03)
`obs/core.prjconf` holds the `Optflags` for each CPU-target repository, guarded only by
`%if "%_repository" == "<target>"` and deliberately not by `%_is_this_project`. Other
subprojects (`:Gaming`, `:Optimized`, ...) inherit the flags by listing
`home:johnny_swingdice:Varanus:Core` with the same repository name in their repository
`<path>`. Their own prjconfs hold only project-specific settings.
Reason: one place to change compiler flags per target, so adding v4/znver4 means one prjconf edit.
Alternatives considered: copy the Optflags block into every subproject's prjconf
(drifts); guard with `%_is_this_project` (stops the inheritance this relies on).

### CPU check: RPM arch `x86_64_v3` (hard gate) + a marker for a readable error, `varanus-cpu-check` kept (2026-12-08)
The add-on repo half of "CPU target". Three parts:
1. **Hard gate.** Every package with code compiled for x86-64-v3 (non-noarch, x86_64, in an
   `x86_64_v3` repository) is built as RPM arch `x86_64_v3`: build target
   `x86_64_v3-linux`, `post-build-checks` left out of the build root (it deletes or rejects
   `x86_64_v3` RPMs), and the build constrained to workers with `x86-64-v3`. libzypp hides
   such packages on CPUs below v3, so they can't be installed there. i586 builds stay
   baseline. These settings live once in `obs/core.prjconf`; `:Gaming` and `:Kernel`
   inherit them through the repository path (verified on OBS 2026-12-08).
   **Exception: kernel-cachyos** is built as RPM arch `x86_64`. `obs/kernel.prjconf` sets
   `Target: x86_64-linux`. Under the v3 target, Tumbleweed's `pesign-obs-integration`
   (10.2+git20261118) signs vmlinuz without a PE signature: `pesign-repackage.spec.in`
   tests a bare `%ifarch x86_64`, so it takes the appended-signature branch. Its inner
   `rpmbuild` has no `--target`, so the repackaged RPMs come out `x86_64` anyway. The
   kernel still compiles for x86-64-v3 (its own config), keeps
   `Requires(pre): varanus-cpu-check`, and meta packages pull it with
   `Requires: (kernel-cachyos if varanus-needs-x86-64-v3-cpu)`. Lost: zypper doesn't hide
   it on older CPUs when installed by name; the `%pretrans` gate refuses it there instead.
2. **Readable error.** A tiny package `varanus-needs-x86-64-v3-cpu`, built as arch
   `x86_64_v3`, explains the requirement. Noarch meta packages (`varanus-gaming`,
   `varanus-base`, ...) `Requires: varanus-needs-x86-64-v3-cpu` and pull each v3 package
   with `Requires: (<pkg> if varanus-needs-x86-64-v3-cpu)`. On a CPU below v3 zypper then
   says `nothing provides 'varanus-needs-x86-64-v3-cpu' needed by varanus-gaming`; with
   plain `Requires` it would name the v3 package instead (zypper reports one per package).
3. **Backstop.** `varanus-cpu-check` (noarch, Lua `%pretrans`, checks
   `ld-linux-x86-64.so.2 --help` with `GLIBC_TUNABLES` cleared; allows build roots, a
   missing loader, unrecognized output and `VARANUS_SKIP_CPU_CHECK=1`) stays, and v3
   packages keep `Requires(pre): varanus-cpu-check` on x86_64. It only matters when zypp's
   arch is forced (e.g. `arch =` in zypp.conf).
Reason: the `%pretrans` gate alone is soft (packages committed earlier stay;
`ZYPP_SINGLE_RPMTRANS=1` skips it); OBS builds and publishes `x86_64_v3` RPMs from an
ordinary `x86_64` repository, and the marker keeps the error readable.
Alternatives considered: the `%pretrans` gate alone (soft); arch only (error names the
v3 package or says "No provider"); a marker with plain `Requires` (zypper names the v3
package, not the marker: tested); a v3 helper package carrying the dependencies (works,
but one more package per meta package); `Requires: namespace:modalias(cpu:...)` (never
satisfied, even on a v3 CPU: tested); no gate.
Kernel alternatives considered: carry a patched `pesign-obs-integration` in our OBS
project (rejected: a fork of the Secure Boot signing tool to maintain); keep the unsigned
`x86_64_v3` kernel (rejected: doesn't boot under Secure Boot). Revisit once upstream
`pesign-obs-integration` handles `x86_64_v3` (reported: https://github.com/openSUSE/pesign-obs-integration/issues/92).
4. **Images.** kiwi-ng installs the `x86_64_v3` packages when it runs on a v3+ CPU
   without `--target-arch`: libzypp detects the arch, as on an installed system (verified
   locally 2026-12-09). The `:Images` prjconf sets `Target: x86_64-linux`, as `:Kernel`
   does: OBS evaluates `:Core`'s prjconf with `:Core`'s own `%_repository`, so its
   `Target: x86_64_v3-linux` reaches every project that paths to it, whatever the
   repository's name. Under that target obs-build runs `kiwi system crossprepare`, which
   kiwi 10 lacks: the build fails (OBS, 2026-12-09). It also sets
   `Constraint: hardware:cpu:flag x86-64-v3`: on a worker below v3, kiwi's zypper would
   hide the v3 packages.
   Alternatives considered: the inherited `x86_64_v3` target (fails on OBS:
   `KiwiCommandNotLoaded: Command "crossprepare" not found`); kiwi `--target-arch x86_64`
   (hides the v3 packages: tested).
   Verified on OBS 2026-12-09: an image built this way holds `ananicy-cpp` and the marker
   as `x86_64_v3` RPMs. Image descriptions list `zypper` in the bootstrap packages (OBS
   only provides what the description names).
5. **Installer ISO** (2026-12-13). The live ISO itself runs on any x86_64 CPU, so
   varanus-installer checks at boot (the same loader test) and on a CPU below v3 skips
   gdm (the kiosk) and agama-autoinstall through drop-ins, leaving a message on the text
   console. Alternatives considered: the solver error Agama would show (names a marker
   package, deep in the web UI); a GRUB check (GRUB's `cpuid` can't test AVX2); a page in
   the kiosk (needs Agama UI changes).
Changed 2026-12-08: was "`%pretrans` gate now, RPM arch `x86_64_v3` probed later". The OBS
probe and the marker test settled it.
Changed 2026-12-08: kernel-cachyos excepted from the RPM arch `x86_64_v3` build (see 1.),
after its first v3 build on OBS (7.3.7.2-6.1) had no PE signature on vmlinuz.
Evidence: docs/research/cpu-check.md ("OBS and arch", "Readable error under the arch gate",
"On OBS", "Kernel signing under the x86_64_v3 target", "KIWI images from the `x86_64_v3`
repositories").

### Desktop: KDE Plasma first; COSMIC and others later
- Keep `varanus-settings` and `varanus-base` desktop-agnostic. Desktop specifics go
  in per-desktop packages: `varanus-desktop-kde` now, `varanus-desktop-cosmic` later.
  These hold the package list, default configs, and branding/theme.
- Build one ISO per desktop from a shared KIWI description, using KIWI profiles.
- Gaming tooling and settings must not assume KDE. For example, the first-boot helper
  should be a standalone app, not a KDE-only tool.

### Base: Tumbleweed (reaffirmed 2026-12-12)
Varanus stays an add-on to Tumbleweed and does not move to another base.
Reason: Tumbleweed is current, tested, and is the distro users actually run. Nobody else has
built a gaming distro on it yet, while Fedora has Nobara, Arch has CachyOS and Debian has PikaOS.
Alternatives considered (docs/research/base-candidates.md, 2026-12-11): Void, OpenMandriva
ROME, PCLinuxOS, AerynOS and MocaccinoOS. All were ruled out for lacking signed Secure Boot
and/or OBS support. Moving would lose OBS, Secure Boot and the work built on them, and
Tumbleweed's own v3 builds are only 122 hwcaps packages, so v3 doesn't depend on the base.
Not surveyed: Gentoo (official binhost with x86-64-v3, signed shim). Assessing it needs a
stage3 container test. Revisit only if a Tumbleweed blocker appears.

### Build infrastructure: public OBS (build.opensuse.org)
OBS builds, signs, and publishes all packages, repos, and the ISO. A few gaps get
small external helpers:
- **GitHub** hosts the source of truth (this repo). OBS builds straight from it via
  per-package scmsync (see "Source delivery" below).
- **GitHub Actions** handles scheduled polling of upstream (CachyOS `linux-cachyos`
  and `CachyOS/linux` releases), because OBS has no cron. It also runs the QEMU VM test that
  gates `osc release` into `:Release` (see "Release flow"; changed 2026-12-24: a package VM
  test, not the ISO).

Revisit self-hosted OBS only if we want a full Tumbleweed rebuild. That is likely
beyond public OBS fair use.

### Planned OBS project layout
```
home:<user>:Varanus           container project, metadata only
  :Kernel      kernel-cachyos + kernel modules (nvidia-open, xpadneo, xone)
  :Core        varanus-settings, varanus-base, patterns, release/branding, zypp drop-in,
               desktop add-ons (Klassy, Panel Colorizer, BeautyLine, varanus-plasma-theme)
  :Gaming      ananicy-cpp + rules, Bottles, gaming tools Tumbleweed lacks (no Proton RPM, see "Gaming package set")
  :Optimized   curated _links to openSUSE:Factory, rebuilt with v3 Optflags (shelved 2026-12-26)
  :Images      KIWI live ISO
  :Testing     frozen candidate: CI releases :Core, :Gaming, :Kernel here, then tests it
  :Release     the single published repo users add; tested builds released here
```
`:Testing` added 2026-12-24 ("Release flow").
Desktop add-ons are in `:Core` (2026-12-14) because `varanus-desktop-kde` is there and requires
them. Alternatives: a `:Desktop` subproject (one more repo on every system for four packages);
`:Gaming` (wrong layer).

### Source delivery: per-package scmsync from GitHub (2026-12-03)
Each OBS package's meta points at its directory in this repo:
`<scmsync>https://github.com/Apeirux-Studio/Varanus-Linux?subdir=<dir>#main</scmsync>`.
OBS clones and builds it directly, so there's no `osc commit` and no duplicate sources.
- `.obs/workflows.yml` (one OBS workflow token + one GitHub webhook to
  `/trigger/workflow?id=<token-id>`) tells OBS about pushes, and later runs PR test builds
  with `branch_package`, which pins the PR's commit in the branched package's scmsync
  and reports results as GitHub commit statuses.
- Prjconf and project meta stay in `obs/` and are applied with `osc meta`, not via
  whole-project scmsync (`_config`), which the OBS guide calls more limited.
- Exception: the ISO package is a `_link` pushed with osc ("ISO sources").
- Requires a public repo. build.opensuse.org workers have no network, so upstream sources
  come from a server-side `_service`: `obs_scm` in default mode (the OBS source server,
  which has network, clones the pinned tag after each sync), then buildtime `tar` +
  `recompress`. Nothing large goes into our git. `tools/local-build` runs the server-side
  steps itself (`tools/obs-server-services`). Changed 2026-12-04: was "git, LFS or
  manual-mode services"; manual mode would commit every tarball to git history.
  Verified 2026-12-04: ananicy-cpp and ananicy-rules-cachyos in `:Gaming` got their
  `_service:obs_scm:*.obscpio` from the source server right after the meta was applied, and built.
- Verified 2026-12-04: `trigger_services` on push re-syncs an scmsync package (a push
  to main produced a new OBS revision within seconds and it built). The per-package
  runservice webhook (`/trigger/webhook?id=`) fallback isn't needed.

Alternatives considered: whole-project scmsync with `_manifest` + `_config` (least
duplication, more limited); `osc commit` from `osc/` checkouts (duplicate source of truth).
Reason: keeps this repo the only source of truth with the least moving parts.
Exception (2026-12-05): kernel-cachyos fetches CachyOS's signed release tarball
server-side instead of using `obs_scm` (see "Kernel"). Its spec and config overlay still
live here.
Exception (2027-01-01): `plasmazones` fetches its release tarball and the seven archives
upstream pins through `#!RemoteAsset` (as xone), because upstream's CMake checks each
archive against its SHA-256, which an `obs_scm` tarball would not match.

### Kernel: separate `kernel-cachyos` package
It is built from CachyOS's kernel sources and config, adapted for openSUSE (SELinux,
dracut, module signing). It is not layered on SUSE's `kernel-source`. Secure Boot uses
the OBS project cert via `pesign-obs-integration`, which users enroll once through MOK.
Kernel modules (KMPs) must be built against this flavor.
- **Sources** (2026-12-05): the pre-patched, PGP-signed `CachyOS/linux` release
  tarball (`cachyos-<ver>-<rel>.tar.gz` + `.asc`), fetched server-side on OBS and verified
  against Peter Jung (FA8F4EED8E0A3C02E087A18E886DC30D41BCA90F since 2026-12-20, before that
  E8B9AA39F054E30E8290D492C3C4820857F654FE) and Eric Naim
  (E18447AC260021D31F3FF6C4C8A2A4774B8B63C4). A new upstream key is added only after a check
  that doesn't rest on CachyOS's own repo, with the user's OK; how this one was checked:
  docs/research/kernel-cachyos.md "CachyOS's new signing key". This is an exception to "Source delivery":
  `obs_scm` would clone the whole kernel history. Alternative: the kernel.org tarball plus a
  patch we derive by diffing CachyOS/linux's tag against the kernel.org tag (large, unsigned,
  and ours to carry).
- **Compiler** (2026-12-05): GCC, like CachyOS's `linux-cachyos-gcc`. Clang ThinLTO
  (CachyOS's default) comes later as a measured change. Reason: same toolchain as
  Tumbleweed's kernel and SUSE's KMP macros, shorter OBS builds, and fewer unknowns
  while booting, signing and KMPs are proven. Alternative: ThinLTO from the start
  (KMPs then need `LLVM=1`, and OBS builds get heavier).
- Changed 2026-12-05: was "upstream sources plus the CachyOS patchset". CachyOS no
  longer publishes a base patch (`kernel-patches/7.3` has only `misc/` and `sched/`); the
  patchset now ships only inside the `CachyOS/linux` tree. Evidence:
  docs/research/kernel-cachyos.md.

### kernel-cachyos MOK certificate in `/etc/uefi/certs` (2026-12-05)
`kernel-cachyos` installs the OBS project certificate as `/etc/uefi/certs/<id>.crt` (DER,
`<id>` = first 8 hex digits of its SHA1 fingerprint), an exception to "vendor files under
`/usr`", marked `# varanus-check: allow-etc` in the spec.
Reason: suse-kernel-rpm-scriptlets (`cert-pre`/`cert-post`/`cert-posttrans`) hardcode that
path for `mokutil --import`; kernel-default does the same, so both kernels share one
enrollment flow.
Alternatives considered: ship it under `/usr/share` and enroll it with our own scriptlet
(duplicates SUSE's MOK logic, and the `--certs` handling in `rpm-*` would point at a
missing file); skip MOK enrollment (Secure Boot users would enroll the cert by hand).

### kernel-cachyos lockdown: integrity under Secure Boot only, as Tumbleweed (2026-12-06)
`kernel-cachyos` carries SUSE's lockdown-in-Secure-Boot patch from `kernel-source`
(`LOCK_DOWN_IN_EFI_SECURE_BOOT`), so the kernel enters `integrity` lockdown when booted
with Secure Boot on, and none otherwise.
Reason: Secure Boot users get what kernel-default gives them (no unsigned modules,
`/dev/mem` or kexec of unsigned kernels), while users with Secure Boot off keep MSR
writes (undervolting) and hibernation; this follows "Keep Tumbleweed's safety defaults".
Alternatives considered: `LOCK_DOWN_KERNEL_FORCE_INTEGRITY` (always on, so it blocks
undervolting and hibernation even without Secure Boot); no lockdown (CachyOS's behavior,
which leaves Secure Boot protecting only the boot itself). Evidence: kernel-cachyos ran
with lockdown `none` under Secure Boot, docs/research/kernel-cachyos.md "VM boot test".

### Patterns and recommends: Recommends off, no patterns, drift tracked by a scheduled job (2026-12-03, reaffirmed 2026-12-11)
Verified in Tumbleweed containers on 2026-12-03 and 2026-12-11
(docs/research/pattern-reinstall.md, docs/research/recommends-update.md):
- A removed package comes back on every real `zypper dup` **and** `zypper up` that
  updates any installed package recommending it, whether a pattern or a plain package.
  `zypper inr` and reinstalling the recommender do the same.
- No libzypp setting stops only that (zypper hardcodes the behavior, libzypp 17.38.17).
  `solver.onlyRequires = true` prevents it, and so do a lock on the removed package or
  removing every package that recommends it.
- `zypper rm -t pattern X` removes only the pattern package. Its contents stay installed.

GeckoLinux, the precedent, used the same approach: onlyRequires plus a hand-written
313-package image list. That list was frozen at install time, its pattern packages stayed
installed, and it set `solver.cleandepsOnRemove` (docs/research/geckolinux.md). It had no
technique that avoids the gaps. Its users hit missing packages (issue #142) and painful
upgrades (#553).

Reason (2026-12-11): onlyRequires is the only way a user's removal sticks. The cost is
tracking what Tumbleweed delivers only through Recommends, so we automate that tracking
instead of finding gaps one VM run at a time.

Alternatives considered (2026-12-11):
- Recommends on, plus a zypp commit plugin that locks what the user removes. No list to
  maintain, but a larger install. A lock on something later *required* stops `zypper dup`
  with a conflict the user has to resolve. The plugin would also have to tell user
  removals apart from dup's own removals. Rejected.
- Keep `patterns-base-minimal_base`/`-base` installed, as GeckoLinux did, so their Requires
  track Tumbleweed. Rejected for now, since it conflicts with "no patterns". The drift
  job covers the same changes.
- Recommends on, plus libsolv's `disfavor`/`excludefromweak` for removed packages
  (2026-12-11, docs/research/disfavor.md). In libsolv it is the ideal: removals stick,
  new Recommends still arrive, required packages still install. libzypp doesn't expose
  either job, so it needs an upstream libzypp feature (zypper#240). Revisit if it lands.
- dnf5 as the package manager users work with (rejected 2026-12-12, docs/research/dnf-weak.md,
  docs/research/tw-dnf5.md). Tumbleweed ships dnf5 and it works there. After an onlyRequires
  install, its `exclude_from_weak_autodetect` keeps skipped and removed Recommends out, while
  new Recommends still arrive. Costs: zypper can't be removed, so both would coexist with two
  repo configs; zypp commit plugins (snapper, permissions, reboot check, btrfs defrag) don't run
  on dnf5 transactions; two kernel pruners would need reconciling; and Agama installs with
  libzypp anyway. The drift triage it would save is expected to be small, since most of the
  237 first-audit packages are probably skips.
- `solver.cleandepsOnRemove = true` (GeckoLinux). Untested. With many packages marked
  auto-installed (docs/research/unpattern.md) it could remove more than the user expects.

Decisions:
- The installed system has **no patterns**. The ISO installs explicit package lists.
  Changed 2026-12-10, two exceptions (docs/research/installer.md):
  `patterns-glibc-hwcaps-x86_64_v3` stays. zypp adds it on any x86-64-v3 CPU even with
  onlyRequires (hardware Supplements), and its only job is to bring in the v3 glibc
  libraries. The installer selects the `selinux` pattern so Agama writes `security=selinux`,
  then removes the pattern packages (see "Installer").
  Changed 2026-12-16: Varanus patterns (`patterns-varanus-*`, from `patterns/` in `:Core`)
  exist only as choices in the installer's software step. After the install the post script
  removes every one that was installed and clears the auto-installed mark on what they pulled
  in, as `varanus-unpattern` does, so the apps stay as if the user had installed them
  ("Brave install"; `add-brave` design.md D9).
- `varanus-settings` ships `/usr/etc/zypp/zypp.conf.d/50-varanus.conf` with
  `solver.onlyRequires = true`. Users override it in `/etc/zypp/zypp.conf.d/`.
  Tumbleweed's `zypp-no-recommends` (microos-tools) ships the same setting as
  `no-recommends.conf`. We keep our own file so the setting stays under our name and control.
- `varanus-base` hard-requires the essentials. We track Tumbleweed transitions
  ourselves, since patterns no longer deliver them.
- Added 2026-12-12: `varanus-base` requires each Tumbleweed `-x86-64-v3` hwcaps library
  conditionally, as `(libfoo-x86-64-v3 if libfoo)`. Tumbleweed delivers them only through
  Supplements of `<lib> = <version> & patterns-glibc-hwcaps-x86_64_v3`. Plain Supplements
  don't apply under onlyRequires (only hardware ones do), so a Varanus install gets none of
  them (docs/research/recommends-drift.md). The drift job reports new ones.
  Changed 2026-12-29: replaced by `varanus-hwcaps`, which installs them at run time
  ("Optimized library copies"). The list covered 38 of 122 and went stale
  (`libcodec2-1_2`), and a stale entry can stop `zypper dup`.
- Added 2026-12-11: a scheduled "Recommends drift" GitHub Action, built like "KMP sync". From
  Tumbleweed repo metadata, it compares what a stock Tumbleweed KDE install gets through
  Recommends with the Varanus install set (our metas' Requires plus the installer's package
  list). It reports packages that are new, renamed or dropped against a reviewed baseline
  kept in the repo. Each one gets a deliberate decision: Requires, or skip with a reason.
  The first run is the one-time full audit. Built 2026-12-11: `tools/recommends-drift`,
  baseline `docs/recommends-baseline.txt`, workflow `recommends-drift.yml` keeps one
  "Recommends drift" issue (docs/research/recommends-drift.md).
- Audit the Recommends of gaming packages and promote what they truly need
  (e.g. 32-bit Vulkan) to Requires.
- Provide a one-time "unpattern" helper for existing Tumbleweed users (see "Unpattern helper").
- No PackageKit. Discover uses the Flatpak backend only.

### Codecs and NVIDIA: first-boot opt-in
Public OBS forbids patent-encumbered and non-redistributable software, so the ISO
can't bundle them. A first-boot helper adds Packman and NVIDIA's repo.
How (2026-12-22): the helper is "First-boot helper"; codecs are "Packman codecs"; NVIDIA's
repo is "NVIDIA repo". Shipped: `openspec/changes/archive/2026-12-23-add-first-boot-helper/`.

### First-boot helper: a PyQt6 window with a pkexec root helper, opened by XDG autostart (2026-12-22)
- `varanus-firstboot` (noarch, `:Core`): a Python Qt Widgets window (PyQt6) that lists the
  offers, with a log pane. For changes it runs `pkexec /usr/libexec/varanus-firstboot/root
  <verb>` (`codecs [--mirror NAME]`, `nvidia`); the root side checks its arguments against
  fixed lists and works out the rest itself. Polkit action `org.varanus.firstboot.setup`,
  `auth_admin_keep`.
- Trigger: `/etc/xdg/autostart/varanus-firstboot.desktop` runs it with `--autostart`; it exits
  with no window when the user isn't in `wheel`, turned "Show at login" off, or nothing is
  left to set up. Also in the app menu.
- "Set up" is read from the system each time (repos, rpm keys, vendors, sysfs), no marker file.
- `varanus-desktop-kde` Requires it, not `varanus-base`.
Reason: one window that works on any freedesktop session without KDE libraries; the user chose
a window over a terminal script (2026-12-22) and PyQt6 over PySide6 after measuring them on a
Varanus KDE install: PySide6 adds 31 packages, 187 MiB (80 MiB libclang), PyQt6 14 packages,
37 MiB (docs/research/packman.md "PySide6 on a KDE install").
Alternatives considered: PySide6; C++ Qt Widgets (nothing new to install, but an arch package
and the setup logic twice); QML/Kirigami (KDE dependency); GTK4 (foreign on Plasma); a
terminal script like `varanus-secureboot`; a D-Bus system service (a daemon for a run-once
tool); a systemd user unit instead of XDG autostart (hidden from the desktops' autostart
settings). PyQt6's GPL-3.0-only license next to our MIT code: accepted by the user
(2026-12-22, task 5.1).

### Packman codecs: Essentials, an explicit switch list in one transaction (2026-12-22)
- Packman Essentials only (not full Packman), alias `packman`, priority 90, from a mirror the
  user picks (FAU first). An existing `packman` alias is the user's and is kept.
- Packman's key is pinned by fingerprint (`F887…1AFB`) and imported before the repo is added.
  `rpmkey-packman` is not installed: its copy of the key expired in 2010 and it never touches
  the rpm database. zypper's own refresh takes the key's later expiry dates from Packman's
  `repomd.xml.key`, even after the trusted copy expired (docs/research/packman.md
  "rpmkey-packman", "Key renewal").
- One `zypper install --from packman` of the installed packages matching a shipped list of
  codec name globs (FFmpeg libraries, `ffmpeg`, `libfdk-aac`, `libheif`, VLC) that Packman has,
  plus `gstreamer-plugins-{bad,ugly}-codecs`; then `mozilla-openh264` from `repo-openh264`.
  Never `zypper dup --from packman`.
Reason: the explicit list moves exactly the codec packages; `dup --from packman` (what `opi
codecs` runs) also moves non-codec packages Essentials carries; libraries and programs must
switch together; switched packages stay Packman's on `dup` and `up` (docs/research/packman.md
cases a to i, "Design D3's steps").
Alternatives considered: `zypper dup --from packman --allow-vendor-change` (as `opi`); full
Packman (more update conflicts; user, 2026-12-22); OpenH264 only; `rpmkey-packman` for key
updates.

### NVIDIA repo: Tumbleweed's openSUSE-repos-Tumbleweed-NVIDIA plus our pinned key (2026-12-22)
The root helper imports NVIDIA's key after checking it against our pin (`2FB0…FD5A`), installs
`openSUSE-repos-Tumbleweed-NVIDIA` from Tumbleweed (its posttrans adds the `NVIDIA` zypp
service), refreshes, then installs `varanus-nvidia`. Offered only for an NVIDIA display
controller with device ID `>= 0x1e00` (Turing and newer, what G07 supports per NVIDIA's
`supported-gpus.json`; docs/research/packman.md "NVIDIA GPU detection"); older GPUs get an
explanation. Unlike "Vendor repos", Varanus ships no `.repo` file for it, so the daily key
check compares only keys and signatures here.
Reason: Tumbleweed maintains the repo URL; the service's repo has no `gpgkey`, so without the
pinned key a non-interactive first refresh stops on an unknown key (docs/research/brave.md).
Alternatives considered (user, 2026-12-22): our own `.repo` file (we would maintain the URL);
no pin (a key question, and `zypper -n` fails on it).

### NVIDIA's license: shown in the helper, accepted with a checkbox (2026-12-22)
NVIDIA's G07 packages (`nvidia-video-G07`, `nvidia-gl-G07`, `nvidia-compute-G07`, ...) carry
the EULA "License For Customer Use of NVIDIA Software", and `zypper -n` won't install them
without `--auto-agree-with-licenses` (docs/research/packman.md "NVIDIA's license"). The window
shows the license text, read without root from NVIDIA's repo metadata
(`repodata/susedata.xml.gz`, 280 KB), with an "I accept NVIDIA's license" checkbox; the
NVIDIA install button stays off until it is ticked. The root helper's verb is `nvidia
--accept-license`: without the flag it changes nothing, and only with it does it pass
`--auto-agree-with-licenses`.
Reason: the user, not Varanus, accepts NVIDIA's license, and sees the text NVIDIA's repo
actually carries.
Alternatives considered (user, 2026-12-22): a link to NVIDIA's license page with the checkbox;
accepting implicitly through the offer's text.

### NVIDIA offer waits for the signing certificate under Secure Boot (2026-12-23)
With Secure Boot on, while the Varanus signing certificate isn't enrolled (flagged by
`varanus-secureboot`, or queued but not yet confirmed in MokManager), the helper doesn't
install NVIDIA's driver: the NVIDIA box says to run `sudo varanus-secureboot`, restart and
confirm the enrollment, and has no install button. The root helper's `nvidia` verb refuses in
the same state, so a direct `pkexec` call can't skip it. Once the certificate is enrolled, the
window comes back at the next login with the offer (something is still left to set up).
Secure Boot off, or the certificate enrolled: install, then ask for a restart, as before.
Reason: `nvidia-common-G07` blacklists nouveau for every kernel
(`/usr/lib/modprobe.d/50-nvidia.conf`, and its `%post` runs `pbl --add-option
rd.driver.blacklist=nouveau`), and kernel-default, the default boot kernel while the
certificate isn't enrolled ("Default boot kernel"), gets no NVIDIA module ("KMP install"). If
NVIDIA's driver were installed first, kernel-default would have no GPU driver (simpledrm
only) until enrollment. Waiting keeps nouveau/NVK working meanwhile. `sudo varanus-secureboot`
clears the flag when it queues the certificate, so the flag alone isn't enough.
How the window sees a queued certificate (2026-12-23, user): `MokNew` is root-only while it
waits and a user's `mokutil --list-new` prints nothing (docs/research/secureboot.md), so
`varanus-secureboot` writes the queued list `/run/varanus-secureboot/enroll-queued` for it.
Alternatives considered (user, 2026-12-23): install anyway and document the gap (the window
already said to enroll); undo NVIDIA's nouveau blacklist on kernel-default only (per-entry boot
options, fought by NVIDIA's `%post` on every update); a kernel-default NVIDIA module
(Tumbleweed's `-kmp-default` lags NVIDIA's userspace, 620.73.04 vs 620.85.02 on 2026-12-10,
which breaks the exact-version require; one we build needs our certificate anyway).

### Browser: Brave preinstalled from Brave's RPM repo; others offered at first boot (2026-12-12)
- Brave (`brave-browser`) is preinstalled from Brave's own repo
  (`https://brave-browser-rpm-release.s3.brave.com/x86_64/`, key `brave-core.asc`), the
  install method Brave documents for openSUSE. Tumbleweed doesn't ship it (checked
  2026-12-12). We ship only the repo definition and key, never Brave's binaries, so
  nothing non-redistributable is built or hosted on OBS. Whether the image profile or a
  `varanus-repos` package carries the repo is the same open question as for our own repos
  (roadmap Phase 5; settled 2026-12-23 for our own repos: "Our repos on installed systems").
- The first-boot helper offers Chrome, Chromium, Firefox and Vivaldi. Chromium and Firefox
  come from Tumbleweed; Chrome and Vivaldi need their vendors' repos, added only when chosen.
- Unlike Packman and NVIDIA ("Codecs and NVIDIA"), this third-party repo is on by default.
  Reason: the user's choice of default browser (2026-12-12).
- Reported by users, unverified: profile-lock errors (a stale
  `~/.config/BraveSoftware/Brave-Browser/SingletonLock`) and crashes tied to the GPU shader
  cache on Tumbleweed (workaround `--disable-gpu-shader-disk-cache`). Test before shipping.
Alternatives considered: Firefox from Tumbleweed (stock KDE's default); Brave from Flathub;
LibreWolf (not for now: no Tumbleweed package, Firefox-sized to rebuild on OBS).
Changed 2026-12-16: Brave is preselected in the installer, not preinstalled, and the user can
uncheck it; its repo is added by the post script, not the image profile or a package, so the
`varanus-repos` question no longer covers it ("Brave install", "Vendor repos").
Shipped 2026-12-17 (openspec `add-brave`): `varanus-installer` 0.2.6, `varanus-base` 0.6.5 and
`patterns-varanus` 0.1.0 in `:Core`, ISO Build15.3. The two user reports above: profile lock
not reproduced in the VM tests; the shader-cache crash needs a real GPU (task 5.3), not yet
(docs/research/brave.md "Reported Tumbleweed issues").

### Brave install: a preselected installer choice, installed by the post script after the install (2026-12-16)
Brave is a choice in Agama's software step, under Internet, checked by default. The choice is
a Varanus marker pattern, `varanus_brave` (`patterns-varanus-brave` from `patterns/` in
`:Core`), listed in the product file's `user_patterns` with `selected: true`. The marker
requires Brave's own dependencies that come from Tumbleweed (today `ca-certificates`,
`liberation-fonts`, `wget`, `xdg-utils`; `tools/vendor-keys-check` names a new one), never
`brave-browser` itself, so Agama's solve installs them with the system. Brave's repo is in neither the image profile nor the product file, so Agama
never loads it. When the marker was installed, the post script (`chroot: false`, in the live
system) imports Brave's keys from the ISO into the target, copies Brave's own
`brave-browser.repo` there, and runs `zypper --root /mnt -n --no-recommends install
brave-browser`. Unchecked, it adds no Brave repo or key. Either way it then removes the marker
("Patterns and recommends"). How the repo and keys are handled: "Vendor repos".
No Varanus meta-package requires Brave. This applies to any default app from a third-party
repo. Default apps from Tumbleweed or our own repos (Klassy, VLC) stay Requires of the desktop
meta-package ("Desktop look", "Desktop Recommends"). Opt-in metas installed together with their
vendor's repo, such as `varanus-nvidia` ("KMP install"), may still require that repo's packages.
Reason (user, 2026-12-16): Varanus pushes no browser on anyone, and no vendor's server may stop
Varanus from installing.
Changed 2026-12-26 (user's choice; openspec `retry-vendor-install` design.md D3): the marker
gained `Requires:` for Brave's Tumbleweed dependencies. Before, the post script's install fetched
them itself, so a Tumbleweed repo that failed to refresh at that moment (a mirror without the new
snapshot's files) cost the user Brave, as it did twice in add-heroic's VM runs. Now Agama's own
solve brings them, and the post script needs only Brave's repo. They stay auto-installed: Brave
requires them, and they become unneeded if the user removes Brave. `tools/vendor-keys-check`
(daily) fails when the newest `brave-browser` requires a Tumbleweed package the marker lacks;
the fix is a `patterns-varanus` bump. Alternatives considered: the post script retry alone (it
can't help while no mirror in MirrorCache's list has the file); reusing the target's old
metadata with `--no-refresh` (the `openSUSE:*` repos hold none at that point: verified in the VM, 2026-12-26); fetching the repo
from openSUSE's origin server (puts installs on that server). Task 3.5 found that Agama can't start an install while any extra repo
is unreadable, even one nothing is picked from (docs/research/installer-app-selection.md).
Alternatives considered: Brave's repo in the image profile with the marker requiring
`brave-browser` (the solver handles Brave and shows progress, but Brave's server would gate
every install); `brave-browser` in the product's `mandatory_packages` (built first as
`varanus-installer` 0.2.6; the user can't say no); `Requires: brave-browser` in
`varanus-desktop-kde` (the meta would need Brave's repo to install at all, and removing Brave
would take the meta); a package that ships the `.repo` file (it can't exist before the
install's own solve; the `varanus-repos` question in "Browser", since settled for our own
repos only); a first-boot picker only
(no browser at first login); the marker in a pattern repo on the ISO only, so installed systems
never list it (user, 2026-12-16: keep it in `:Core`; its description says how to install Brave).
Costs accepted: Brave's 120 MB download shows no progress bar, and Agama's required-space
figure leaves Brave out (about 480 MB).
Changed 2026-12-16: first recorded as "the product's package list and the image profile, not a
Requires" (Brave mandatory, its repo an Agama repo). Replaced by the above after the user made
Brave optional and task 3.5 found the blocking repo.
Plan and evidence: `openspec/changes/archive/2026-12-17-add-brave/design.md` D1, D9, D10; docs/research/brave.md.

### Vendor repos: added after the install only when picked, keys on the ISO pinned by fingerprint (2026-12-16)
A third-party repo for a default app the installer offers (Brave now; LibreWolf planned in
`add-app-selection`) is a folder in `installer/vendor-repos/<alias>/`, shipped by
`varanus-installer` (on the ISO only) under `/usr/share/varanus-installer/vendor-repos/`:
- the vendor's own `.repo` file, byte for byte, which the post script adds to the target
  with `zypper addrepo -f` (autorefresh on, as the vendor's own `zypper addrepo <URL>`);
- `keys/`, one key file per key, named by fingerprint, and `fingerprints`, the pin. The
  package's `%check` fails unless they match. The post script imports the keys into the
  target's rpm database before it adds the repo, so the first refresh trusts the vendor's
  signature with no question and no key from the network. After that, the vendor's own
  packages (`brave-keyring`) keep the keys current;
- `pattern`, the marker pattern that picks it, and `packages`, what to install.
The keys never go to `/usr/lib/rpm/gnupg/keys/`: the live system never trusts them, and an
installed system gets them only when the user picked the vendor's app.
A failure (server down, a key Varanus doesn't pin, a broken download, a solver problem) never
blocks the install: the post script tries up to 3 times, about a minute apart, removing the
target's cached Tumbleweed mirror lists before each retry so MirrorCache hands out a fresh list
(added 2026-12-26, openspec `retry-vendor-install` D2); after the last try it logs the failure,
keeps the repo and keys on the target (the user picked the app), and shows an Agama notice in the background that names the command to install
it after the restart.
A daily GitHub workflow (`vendor-keys.yml`, `tools/vendor-keys-check`; weekly until 2026-12-26,
made daily by the user's choice so a Brave dependency drift is caught sooner) fails, and keeps one
"Vendor keys" issue open, when a repo is signed by a key we don't ship, the vendor publishes a
key we don't ship, a shipped key expires within 90 days, or the vendor's `.repo` file differs
from our copy. The fix is a new key file and pin, a `varanus-installer` bump and an ISO rebuild.
Changed 2027-01-01 (user's choice): a vendor key whose vendor hasn't renewed it yet is a warning
until 30 days before it expires: the issue stays open and names it, the run stays green. It
fails once the vendor's copy has a later expiry, or from 30 days before. Our own OBS key still
fails at 90 days. Reason: from 2026-12-31 Packman's key (expires 2027-03-31) kept the run red
every day over something only Packman can fix. Alternatives: shrink the window to 30 days for
every key (our OBS key needs more lead time), or leave the run red.
Adding a vendor is a folder, its URLs in the tool, and the drift tool's allow-list.
Reason: a pinned key from the ISO is checked against something not served by the vendor's
own server, and a check that runs without an ISO rebuild catches rotations before old ISOs
break.
Alternatives considered: `zypper --gpg-auto-import-keys` (trusts whatever key the server
sends); fetching the key at install time (no pin, key and packages from the same server);
`allowUnsigned` (no signature check); the keys in `/usr/lib/rpm/gnupg/keys/` for Agama (needed
only while Agama loaded the repo); no rotation check, or a check only on each ISO build (OBS
doesn't rebuild the ISO by itself); a first-boot service that retries a failed vendor install
(a unit to maintain for a rare case); log only (the user may never learn why the app is missing).
Plan: `openspec/changes/archive/2026-12-17-add-brave/design.md` D2, D3, D8, D10.

### GLib app index: varanus-base requires desktop-file-utils where GLib is installed (2026-12-16)
`varanus-base` gets `Requires: (desktop-file-utils if libgio-2_0-0)`, next to
`(gsettings-backend-dconf if libgio-2_0-0)`. Its file trigger keeps
`/usr/share/applications/mimeinfo.cache` current.
Reason: with Recommends off it was missing (only the GNOME, MATE and Xfce patterns recommend
it), so there was no `mimeinfo.cache`, and GLib (`gio open`, GTK apps) opened no link or file.
Seen in the look VM 2026-12-16 (`tests/brave/links-in-vm.sh`, docs/research/brave.md). It is in
`varanus-base` because the gap is desktop-agnostic. The drift tool can't report it, since
nothing Varanus installs recommends it, so a base install test checks the cache.
Alternatives considered: a vendor `mimeapps.list` naming Brave (fixes only links, GLib still
lists no apps by file type); `update-desktop-database` in a Varanus scriptlet (duplicates the
trigger `desktop-file-utils` already ships).

### Fonts: every major script on every install, grayscale antialiasing (2026-12-17)
Whatever the install language, Varanus installs Noto Sans for the major living scripts: the
four regional CJK fonts (`google-noto-sans-jp`, `-kr`, `-sc`, `-tc-fonts`), Arabic, Hebrew,
Armenian, Georgian, Devanagari, Bengali, Gurmukhi, Gujarati, Oriya, Tamil, Telugu, Kannada,
Malayalam, Sinhala, Thai, Lao, Khmer, Myanmar, Ethiopic, and the two Noto symbol fonts (about
270 MiB). Text is antialiased in grayscale, not Tumbleweed's RGB subpixel default; a user's own
choice in the desktop's font settings still wins. Fonts and rendering are desktop-agnostic:
`varanus-base` requires the fonts as `(FONT if fontconfig)`, as "GLib app index" does, and
`varanus-settings` ships the grayscale fontconfig file. The exact list is fixed in an
OpenSpec change. Chosen by the user.
Added 2026-12-26 (user's choice): generic `sans-serif` is Noto Sans whatever apps are installed.
Tumbleweed's `fonts-config` lists Roboto first, so the default turned Roboto once an app brought
it (Heroic's Electron); `varanus-settings` ships `59-varanus-sans.conf` (openspec `add-heroic`
D4). Alternative: Tumbleweed's order, as stock (the default font then follows the app choice).
Reason: an English install, Varanus or stock Tumbleweed, shows boxes for any other script
(Brave on example.org, game names, store pages and chat); Tumbleweed adds fonts only for the
install language. RGB subpixel text has colored fringes on OLED, BGR and rotated screens,
common on gaming monitors; CachyOS and Arch use grayscale.
Alternatives considered: one pan-CJK font plus Arabic (about 37 MiB; Chinese text in Japanese
glyph forms or the reverse); fonts by install language only, as stock (English installs keep
the boxes); Tumbleweed's RGB subpixel default; both in `varanus-desktop-kde`, as
system-config.md planned (a COSMIC package would repeat them).
Evidence: docs/research/fonts.md (`tests/fonts/locale-test.sh`, `render-defaults.sh`,
`roboto-test.sh`, CachyOS host comparison).

### Keep Tumbleweed's safety defaults
SELinux, firewalld, Btrfs + snapper, and CPU mitigations stay on. Add zstd Btrfs
compression. Skip TLP, which conflicts with power-profiles-daemon.

### Split-lock slowdown off: `kernel.split_lock_mitigate = 0` (2026-12-03)
`varanus-settings` sets it to 0. The kernel default (1) deliberately slows a process that
performs split locks so it can't degrade other processes. Some Windows games under Proton
trigger this and stutter badly. With 0 the kernel still logs a warning. This is
performance isolation between local processes, not a data-leak mitigation, and it is not
part of `mitigations=`, so the "keep CPU mitigations" rule above still holds.
Reason: removes game stutter at the cost of local-only performance isolation; CachyOS ships the same.
Alternatives considered: keep the kernel default; defer until benchmarked.

### sched-ext: Tumbleweed's `scx.service` with `scx_flash`, enabled by preset (2026-12-04)
`varanus-base` requires Tumbleweed's `scx` package. `varanus-settings` ships a systemd
preset that enables `scx.service`, which Tumbleweed leaves disabled. The scheduler is
`scx`'s own default in `/etc/default/scx` (`scx_flash`). Users change it there or with
`scxcli`/`scxtui`, or disable the service to return to the kernel's own scheduler
(BORE on kernel-cachyos, EEVDF on kernel-default). We don't rebuild `scx`.
Reason: no package to maintain, and it doesn't fight the scx-owned `/etc/default/scx`.
`scx_flash` targets low-latency desktop use. Findings: `docs/research/sched-ext.md`.
Alternatives considered: `scx_loader` (unauthenticated system D-Bus service flagged by
the SUSE Security Team in Nov 2025; Tumbleweed doesn't ship it); `scx_lavd` default
(needs a patched `scx` `_link` in `:Gaming`, or an `SCX_SCHEDULER_OVERRIDE` drop-in that
silently overrides `/etc/default/scx`). Revisit `scx_lavd` once we can benchmark.

### ananicy-cpp rules in `/etc/ananicy.d` as `%config(noreplace)` (2026-12-04)
`ananicy-rules-cachyos` installs into `/etc/ananicy.d`, an exception to "vendor files
under `/usr`". ananicy-cpp 1.2.0 reads only that directory (hardcoded; one env var swaps
it for another single directory, with no `/usr` + `/etc` merging). Edited files survive
updates, and the new version lands as `.rpmnew`. Specs mark such exceptions with
`# varanus-check: allow-etc <reason>`.
Reason: upstream docs and admin edits work as expected; same as Arch and CachyOS.
Alternatives considered: `/usr/share/ananicy.d` + `ANANICY_CPP_CONFDIR` drop-in (edits in
`/etc/ananicy.d` would silently do nothing); patch ananicy-cpp for `/usr` + `/etc` merging
(cleanest, but a C++ patch to carry until upstream takes it).

### Gaming meta-package: `varanus-gaming` in `:Gaming` (2026-12-04)
`varanus-gaming` (noarch, `gaming/`) requires the packages we build in `:Gaming`
(ananicy-cpp, ananicy-rules-cachyos, Bottles) plus `varanus-base`. Changed 2026-12-05: it
also requires the gaming apps that come from Tumbleweed (see "Gaming package set").
`varanus-base` in `:Core` keeps the essentials that come from Tumbleweed and never
requires a `:Gaming` package. Services from `:Gaming` are still enabled by
`varanus-settings`' `80-varanus.preset` plus a `%triggerin` per package (as for scx),
since rpm may install the service before the preset file.
Reason: `:Core` stays buildable and installable without `:Gaming`, matching the OBS layout.
Alternatives considered: `varanus-base` requires ananicy-cpp (`:Core` would depend on
`:Gaming` at install time); move ananicy into `:Core` (changes the layout); ISO package
list only (nothing pulls it back if removed, no pointer for existing Tumbleweed users).

### Gaming package set: Tumbleweed first, Bottles ours, no Proton RPM (2026-12-05)
Audited against Tumbleweed on 2026-12-05. `varanus-gaming` requires the gaming apps
Tumbleweed already ships (Steam, Lutris, wine-staging, …) as well as what we build;
`varanus-base` stays essentials-only. Steam and wine-mono come from Tumbleweed's Non-OSS
repo, so Varanus images enable it.
- **Proton:** no Proton RPM. Steam's own Proton covers the default case, and
  `varanus-gaming` requires Tumbleweed's ProtonPlus so users can add GE-Proton or
  proton-cachyos themselves.
- **Swaps:** ProtonPlus replaces ProtonUp-Qt, and LACT replaces CoreCtrl. Both are current
  in Tumbleweed, so there is nothing to package.
- **Outdated tools:** use Tumbleweed's gamescope (3.16.31; upstream 3.17.1) and
  protontricks (1.15.0; upstream 1.15.2). Revisit when the gap matters.
- **Bottles:** not in Tumbleweed. We carry our own copy in `bottles/`, imported from
  `games:tools/Bottles` (every dependency is in Tumbleweed), and deliver it to `:Gaming`
  via scmsync like our other packages.
- **Controller rules** (added 2026-12-05): `varanus-gaming` requires Tumbleweed's
  steam-devices (it only Supplements steam, which onlyRequires ignores) and our
  `game-devices-udev/`, which covers 21 more devices. Our copy drops upstream's Stadia
  firmware-flashing rules, which give the session user every NXP and ARM mbed USB device.
  The Stadia controller rules stay. Alternatives: steam-devices alone; gdu with
  `-Dgoogle=false` (would also drop the Stadia controller). See
  docs/research/game-devices-udev.md.
Reason: least packaging work for a small team, and nothing on public OBS that may bundle
patent-encumbered codecs.
Alternatives considered: build Proton from source (needs Valve's Steam Runtime SDK
container, impractical on OBS); repackage GE-Proton/proton-cachyos release binaries (they
may bundle gstreamer/ffmpeg codecs; unverified); package ProtonUp-Qt and CoreCtrl; carry
newer gamescope/protontricks in `:Gaming`; Bottles from Flathub only, via an OBS `_link`
to games:tools (not in git, lags upstream), or as an `_aggregate` of games:tools binaries
(binaries we didn't build or review).

### kernel-cachyos scheduler: BORE, as linux-cachyos-bore (2026-12-07)
`kernel-cachyos` adds CachyOS's BORE patch (`kernel-patches/<major>/sched/0001-bore-cachy.patch`,
as `0008-sched-bore-cachy.patch`) and sets `SCHED_BORE=y`. The rest matches
linux-cachyos-bore, whose config is identical to linux-cachyos's. `kernel.sched_bore=0`
turns BORE off at runtime.
Reason: BORE favors short-burst interactive tasks (games, compositor) over background load,
and it is the fair-class scheduler whenever sched-ext isn't running (early boot, `scx.service`
stopped or failed, see "sched-ext").
Bumps: the patch isn't in the `CachyOS/linux` tarball, so the bump Action must also fetch it
and verify it against linux-cachyos-bore's `b2sums` (`.SRCINFO`), still mechanical.
Alternatives considered: EEVDF (linux-cachyos's default; one patch less to carry).
Evidence: docs/research/kernel-cachyos.md "Spec findings".

### kernel-cachyos MOK enrollment: the installer, plus a helper for later (2026-12-07)
The installer queues the OBS cert with `mokutil --import` while the user is present,
using the password they just set, and explains the MokManager screen they will see on the
next boot. After install, a `varanus-secureboot` helper (run with sudo) asks for a
one-time password and queues the cert. A login notification, from a systemd user unit
sending a freedesktop notification (desktop-agnostic), tells the user to run it when
Secure Boot is on and the cert isn't enrolled. A root service checks at boot (before login)
and from an RPM file trigger when certs change, reading the root-only
`/sys/firmware/efi/mok-variables`, and sets a flag in `/run` that the user unit watches
(2026-12-07, `varanus-secureboot` in `:Core`, required by `varanus-base`;
docs/research/secureboot.md). SUSE's `cert-script` stays as it is: when
root has a password, `--root-pw` still enrolls the cert, as for kernel-default.
Reason: SUSE's `--root-pw` enrollment fails silently when root is locked (common with
sudo-only setups), and the cert must be enrolled again when it is renewed (the OBS project
cert expires 2029-02-10) and on systems not installed with our installer; this covers all three.
The installer half is the Agama post script (see "Installer"; verified in a VM with
Secure Boot on, 2026-12-10). Secure Boot stays optional: the post script queues the cert
only when Secure Boot is on (changed 2026-12-13, varanus-installer 0.2.2). With it off,
shim still showed MokManager for 10 s at the first boot and dropped the request
(docs/research/installer.md "Secure Boot off"); turning Secure Boot on later brings
the helper's login notification. The explanation is an Agama question that varanus-post asks in the
background (a dialog in the installer, with OK; 2026-12-13, varanus-installer 0.2.3,
docs/research/installer.md "MokManager notice").
Alternatives considered: require a root password (installer sets one; breaks silently if
root is locked later, and at cert renewal); our own scriptlet that queues the cert with the
first `wheel` user's password hash via `--hash-file` (automatic, but ambiguous with several
admins, overrides SUSE's scriptlet, and MokManager support for Tumbleweed's hash format is
unverified). Evidence: docs/research/kernel-cachyos.md "VM boot test".

### Default boot kernel: kernel-cachyos, then the user's last pick, kernel-default until the cert is enrolled (2026-12-07)
kernel-cachyos is the initial default. When the user boots a different kernel from the boot
menu, that kernel's flavor becomes the default until they pick another. The default
entry is always the newest kernel of the preferred flavor. Safety net: while Secure Boot is
on and the kernel-cachyos cert isn't enrolled, the default is the newest kernel-default
instead, without changing the preference, and kernel-cachyos returns once the cert is enrolled.
A root unit in `varanus-secureboot` (it already knows the cert state) applies this at boot and
after kernel installs and removals, with `update-bootloader --default` (pbl: `grub2-set-default`
for GRUB, sdbootutil for grub2-bls and systemd-boot). It detects a manual pick by comparing the
running kernel with the entry it last set as default. Needs `GRUB_DEFAULT=saved`, which the
Varanus image sets (stock Tumbleweed has `0`, where `grub2-set-default` has no effect).
On GRUB the unit passes the id path (`<submenu id>><entry id>`, read from `grub.cfg`; the entry id
alone in the flat menu, see "GRUB menu"), not the
title path: grub2-check-default knows only titles and rewrites a stale saved title to the newest
kernel of any flavor, but leaves id paths alone; titles also carry the distro name. The unit
is started from `%transfiletriggerin`/`%transfiletriggerpostun` on `/usr/lib/modules`, which run
after the kernel's own `grub.cfg` refresh and after `%posttrans`.
Reason: Tumbleweed's default is whichever kernel sorts highest by version, so it flips to
kernel-default whenever kernel-default's version is higher, and an unenrolled kernel-cachyos
under Secure Boot stops at "bad shim loader signature", then a GRUB menu with no countdown.
Known gap: a MOK list wiped by firmware isn't noticed until the user boots kernel-default by
hand once.
Alternatives considered: GRUB `fallback` (takes only top-level entry numbers, and kernel-default
sits in the Advanced submenu; it needs a generated top-level entry at a computed index, classic
GRUB only); fallback plus steering; GRUB's `GRUB_SAVEDEFAULT` (saves a versioned entry, so
updates would never become the default); keep Tumbleweed's version sort.
Verified 2026-12-07: `update-bootloader --default` with `GRUB_DEFAULT=saved` (VM, id and
title paths) and the trigger order (container, zypper).
Snapshot boots (2026-12-08): the unit does nothing when `/` isn't the btrfs default
subvolume (a read-only snapshot booted from GRUB's snapshot menu runs whatever kernel that
snapshot's frozen grubenv names), and a kernel booted after the root subvolume changed
(`snapper rollback`) isn't a pick: the default is set again from the preference.
systemd-boot and grub2-bls (2026-12-08, `varanus-secureboot` 0.3.0): the same rules, with
the entries and the default read through sdbootutil; Tumbleweed sets the newest kernel there
too (`sdbootutil set-default-snapshot`). Secure Boot verified there too (2026-12-08): an
unenrolled kernel-cachyos fails on both, and grub2-bls then waits for a key, as classic GRUB
does. Evidence: docs/research/boot-default.md.

### GRUB menu: flat list, recovery entries kept (2026-12-07)
The Varanus image sets `GRUB_DISABLE_SUBMENU=y` next to `GRUB_DEFAULT=saved` in
`/etc/default/grub`: every kernel (both flavors, every installed version) is a top-level
entry followed by its recovery entry, and GRUB highlights the saved kernel. `varanus-secureboot`
0.2.1 saves the entry id in this layout, and still the id path in Tumbleweed's submenu layout
(systems not installed from the image). Tumbleweed's grub2 reads only `/etc/default/grub` (no
drop-in directory), so this is an image setting, not a package one.
Reason: with a saved submenu path GRUB highlights "Advanced options", not the kernel; a flat
list shows the flavor choice from "Default boot kernel" directly and takes one keypress to switch.
Recovery entries stay as a failsafe (stock: `single`, without `GRUB_CMDLINE_LINUX_DEFAULT`).
Alternatives considered: flat with `GRUB_DISABLE_RECOVERY=true` (shortest menu, loses the
failsafe); keep Tumbleweed's submenu (no change, misleading highlight).
Verified 2026-12-07: `tests/boot-default/vm-unit-test.sh` with `LAYOUT=flat` and
`LAYOUT=submenu` (VM, Secure Boot on), 0 failures each; the flat menu screenshot highlights
the saved kernel. Evidence: docs/research/boot-default.md "Flat menu".
Changed 2026-12-21: recovery entries add `nomodeset`: `GRUB_CMDLINE_LINUX_RECOVERY="single
nomodeset"` (stock: `single`, docs/research/boot-default.md). Reason: a broken GPU driver
must not black-screen the repair path; a plain framebuffer is enough for repair. Chosen by the
user. Alternative considered: stock `single` only (the user edits the entry with `e`).
Also changed 2026-12-21: there is no image for the installed system (Agama installs from the
repos, "Installer"), so the installer's post script writes these settings into the target's
`/etc/default/grub` and rebuilds `grub.cfg`. Agama already writes `GRUB_DEFAULT=saved`
(docs/research/installer.md); `GRUB_DISABLE_SUBMENU` was unset, and ISO Build6.1's installed
system highlighted "Advanced options" (2026-12-20).
Verified 2026-12-21 (VM installs with Secure Boot on and off, varanus-installer 0.2.8,
and from ISO Build6.2): flat menu, default kernel highlighted, recovery entries boot with `single
nomodeset`. Root is locked by default, so a recovery entry gives no root shell: Enter goes on
to the login screen, still without the GPU driver. Evidence: docs/research/boot-default.md
"Flat menu on installed systems".

### Firmware: varanus-base Requires the desktop firmware set and CPU microcode (2026-12-07)
`varanus-base` (0.4.0) Requires every `kernel-firmware-*` subpackage except
server/datacenter NIC firmware (bnx2, chelsio, dpaa2, liquidio, mellanox, nfp, prestera,
qlogic), plus `sof-firmware`, `ucode-amd` and `ucode-intel`. That is about 690 MiB installed.
The image, installs and Tumbleweed systems moved to Varanus all get the same set. When Tumbleweed
adds or renames a subpackage, the list is updated; `tests/varanus-base/install-test.sh` fails
on any subpackage that is neither required nor excluded.
Reason: with onlyRequires, a kernel install brings CPU microcode but no device firmware (the
kernel only Recommends `kernel-firmware`, and the subpackages' hardware Supplements fire only
on `zypper inr`), so amdgpu, Intel/NVIDIA GPUs, Wi-Fi and Bluetooth have none. Requiring
the set also covers a GPU or Wi-Fi card swapped in after install.
Alternatives considered: everything, like stock Tumbleweed (`kernel-firmware-all`, about
940 MiB with SOF and microcode; no list to keep); hardware-matched only (the image ships all,
installed systems keep matched firmware via a `zypper inr` unit; smallest, but swapped-in
hardware has none until it runs).
Verified 2026-12-07: container experiment, docs/research/firmware.md.

### GPU drivers: varanus-base Requires the Vulkan and VA-API drivers, NVK included (2026-12-09)
`varanus-base` (0.5.0) Requires `libvulkan_radeon`, `libvulkan_intel`, `libvulkan_nouveau`
(NVK), `Mesa-vulkan-anti-lag`, `Mesa-libva` and `intel-media-driver`, about 121 MiB installed.
`varanus-gaming` (0.4.0) adds `libvulkan_nouveau-32bit` and `Mesa-vulkan-anti-lag-32bit`;
steam and wine-staging-32bit already pull the 32-bit radeon and intel drivers once the
64-bit ones are installed.
Reason: with onlyRequires, the hardware Vulkan driver arrives only in the transaction that
installs kernel-default on matching hardware, and the VA-API drivers never do. A KIWI image
or a swapped-in GPU would get lavapipe (CPU Vulkan) only.
Alternatives considered: Vulkan only, VA-API later (no hardware video decode/encode for
Remote Play or browsers); radeon and intel only, like stock Tumbleweed (NVIDIA users without
the proprietary driver would get lavapipe); an image-only package list (systems moved from
Tumbleweed and swapped-in GPUs stay without).
Verified 2026-12-09: container experiment, docs/research/gpu-drivers.md. The rest of the
gaming Recommends audit: docs/research/gaming-recommends.md.

### Unpattern helper: `varanus-unpattern` package, flags cleared in `AutoInstalled` (2026-12-09)
A noarch package in `:Core` ships the `varanus-unpattern` command. Existing Tumbleweed users
run it once with sudo. It shows the plan by default and acts only with `--apply`. It Requires
`varanus-settings`, so `solver.onlyRequires` is in effect. `varanus-base` doesn't require it,
because fresh Varanus installs have no patterns.
With `--apply` it:
1. Removes every installed `patterns-*` package except Varanus's own (`patterns-varanus*`)
   and, since 0.2.0 (2026-12-10), the glibc hwcaps trigger (`patterns-glibc-hwcaps-*`, see
   "Patterns and recommends").
   It runs a dry run first and stops, listing the packages, if anything else would go.
2. Takes the packages that became `zypper packages --unneeded` (comparing the lists from
   before and after) out of `/var/lib/zypp/AutoInstalled`, so they count as user-installed.
   It repeats this until the list matches the one from before, because clearing flags can
   make more packages unneeded. It keeps a backup and refuses while zypper holds its lock.

Reason: removing a pattern leaves its contents installed but marks them unneeded, base tools
included, so `zypper packages --unneeded` or YaST would offer to remove most of the system.
Verified 2026-12-09: docs/research/unpattern.md.
Alternatives considered: `zypper in -f` to clear the flag (supported, but reinstalls every
affected package, likely 1000+ on a KDE desktop); ship the command in `varanus-settings` (it
would sit unused on every fresh install); a script in the repo only (no package, nothing
updates it).

### Writeback: lower dirty ratios, caps for slow disks, as CachyOS (2026-12-09)
`varanus-settings` 0.6.0 sets `vm.dirty_ratio = 10` and `vm.dirty_background_ratio = 3`
(kernel defaults 20 and 10). `61-varanus-writeback.rules` caps each slow disk's dirty data
with `bdi/strict_limit` and `bdi/max_bytes`: 16 MiB for USB disks, and 256 MiB for other
removable disks, HDDs and SD/eMMC. Internal SSDs and NVMe are not capped.
The values come from CachyOS-Settings (2026-11-09); the files are our own (theirs are GPL-3.0).
Reason: with the defaults a 32 GB machine buffers about 6 GB, so copies to a USB stick
"finish" early and unmount or suspend then stall for minutes.
Alternatives considered: only the per-disk caps (no change for internal drives); keep the
kernel defaults; fixed `dirty_bytes` values (don't scale with RAM; CachyOS used them
before November 2026).
Verified 2026-12-09: VM test, docs/research/writeback.md.

### kernel-cachyos bumps: daily Action, push within a series, PR across series (2026-12-09)
`.github/workflows/kernel-bump.yml` runs `tools/kernel-bump` daily. It follows the newest
`linux-cachyos-bore` commit in CachyOS/linux-cachyos: the `CachyOS/linux` tag (asset digests
from the release API), `config` and the BORE patch, both checked against `.SRCINFO`'s b2sums.
The BORE patch is pinned to the newest `kernel-patches` commit with a matching b2sum.
`tests/kernel-cachyos/prep-check.sh` then runs `%prep` in a Tumbleweed container.
- Same series (7.3.x), check passed, `PKGBUILD` unchanged apart from versions and checksums:
  commit to main, so OBS builds it right away.
- New series, failed check, a new upstream source, or other `PKGBUILD` changes (its
  `prepare()` may need mirroring): a pull request for review.

Reason: the user wants fully automatic bumps wherever they are tested and proven. Within a
series, `%prep` covers what usually breaks (patch context, config overlay). A new series
can break our SUSE patches at compile time, which only a full build shows. Once Phase 5
gates `:Release` on a VM boot test, new series can be pushed automatically too.
`:Release` is gated now (2026-12-26, openspec change add-release-flow): a bump that fails to
build or boot holds the release and never reaches users. `kernel-bump.yml` still opens a PR
for a new series; pushing those automatically too is open, for the user to decide.
Alternatives considered: always a PR (kernel updates wait on the user); always push (a
broken new series would only show up as a failed OBS build).

### kernel-cachyos version: the kernel version alone, as kernel-default (2026-12-25)
`Version:` is `%{kver}` (7.4.1), not `%{kver}.%{cachy_rel}` (7.4.0.1). The CachyOS tag's
release (`cachy_rel`) stays in the spec's `cachy_tag` and the `.changes` entry, not in the
version. The uname (`<kver>-<checkin>-cachyos`) doesn't change. A CachyOS re-tag of the same
kernel version still updates: OBS's checkin counter in `Release:` grows with each commit.
The switch comes with the next kernel version (7.4.1 or later): `7.4.0` sorts below the
current `7.4.0.1`, so changing it within 7.4.0 would be a downgrade.
Reason: purge-kernels never removed an old kernel-cachyos while one was running. libzypp
turns the uname `7.4.0-1-cachyos` into the edition `7.4.0-1` and compares it with each
package's edition minus the build counter (`7.4.0.1-1`), so it never found the running kernel
and kept every kernel-cachyos (docs/research/kmp.md "Kernel update with no matching KMP").
Plan and checks: its own OpenSpec change (user's choice).
Alternatives considered: keep the version and put `cachy_rel` in the uname
(`7.4.0.1-1-cachyos` through `LOCALVERSION`): no wait, but an unusual uname that KMP names and
SUSE's kernelrelease scripts would have to accept; record the bug and fix it later.

### KMPs for kernel-cachyos: KMP-only copies of Factory's specs, tracking Factory's versions (2026-12-09)
Tumbleweed ships xpadneo, xone and nvidia-open-driver-G07-signed, building only
`-kmp-default` and `-kmp-longterm`. We carry our own copy of each Factory spec in git
(scmsync to `:Kernel`), changed to build only `<name>-kmp-cachyos`:
`BuildRequires: kernel-cachyos-devel`, `%kernel_module_package cachyos`, no `%files` for
the main package, and `# needssslcertforbuild` so the modules are signed with the project
cert that kernel-cachyos trusts (Factory's xone spec doesn't sign).
- **Userspace stays Tumbleweed's:** xpadneo, xone and xone-dongle-firmware from Tumbleweed;
  NVIDIA userspace from NVIDIA's repo (first-boot opt-in, "Codecs and NVIDIA"). None of our
  package names overlap Tumbleweed's. The open GPU kernel modules are MIT/GPL-2.0 and in
  Tumbleweed's OSS repo, so building them on public OBS is fine.
- **Versions track Factory exactly:** the userspace packages require `<name>-kmp = <version>`,
  which our KMP provides only while the versions match. A lagging KMP would make zypper pick
  `-kmp-default` instead. A daily Action syncs Version, sources and patches from Factory.
  Refined 2026-12-10: it syncs to the newest Factory revision whose userspace is already
  published (Tumbleweed's xpadneo/xone, NVIDIA's nvidia-common-G07), since our KMPs also
  require the userspace at their version; Factory leads Tumbleweed by days. Version-only
  syncs go to main; spec or modified-file changes come as a pull request
  (`.github/workflows/kmp-sync.yml`, `tools/kmp-sync`).
- **Sources:** the same upstream tarball as Factory, through `#!RemoteAsset` with its
  sha256 (as kernel-cachyos), so a sync is a version and digest change. A second exception
  to "Source delivery".
- **NVIDIA:** G07, non-CUDA variant only. G06 (held at 580) and the CUDA flavor are left out.
- **Our own patches** (2026-12-21): only for a serious bug that Factory hasn't fixed, dropped
  once Factory or upstream has. So far one: `fix-dma-mapping-freeze.patch` in
  nvidia-open-driver-G07-signed (620.85.02 freezes the desktop in some Proton games,
  NVIDIA/open-gpu-kernel-modules#1540; CachyOS carries the same patch). While a package has
  such a patch, `tools/kmp-sync` opens a pull request for a new version instead of pushing it.
  Alternative: wait for Factory (nothing to maintain, but a gaming distro ships the freeze).
  A build failure against a newer kernel-cachyos is not patched (user, 2026-12-22): xone
  0.5.8 doesn't build on 7.4 (`snd_card_free_on_error()` removed; fixed upstream in
  dlundqvist/xone 4ec0b748, no release yet), so 7.4 has no xone module until a release
  reaches Factory. Alternative: carry 4ec0b748 (applies to 0.5.8 with no fuzz).
  Since 2026-12-25 such a failure also holds every release ("Release flow"), except for
  xpadneo and xone (changed the same day, "KMP install").
- Which package requires the KMPs: see "KMP install" (2026-12-10).

Reason: least packaging work, no vendor or repo-priority questions, and module versions that
always match the userspace Tumbleweed and NVIDIA ship.
Alternatives considered: full copies that also build the userspace packages (overlap
Tumbleweed's names, and Varanus has no vendor or priority policy); an OBS `_link` to
openSUSE:Factory (not in git, and the flavor change needs a patch anyway); G06 as well;
the CUDA variant.

### KMP install: controller KMPs installed by hand; NVIDIA via a `varanus-nvidia` meta (2026-12-10, changed 2026-12-25)
- **xpadneo, xone:** `varanus-gaming` gets `Requires: (xpadneo-kmp-cachyos if kernel-cachyos)`
  and the same for xone. The KMPs pull their userspace at the same version. Tested
  2026-12-10 (docs/research/kmp.md): the KMPs come along whichever of kernel-cachyos and the
  meta is installed first, and nothing is pulled without kernel-cachyos. A plain require
  on the userspace isn't enough: Tumbleweed's xpadneo requires an unversioned `xpadneo-kmp`,
  which `-kmp-default` (and so kernel-default) can satisfy.
- **NVIDIA:** a new noarch `varanus-nvidia` meta in `:Kernel` requires `nvidia-video-G07`,
  `nvidia-compute-G07` (NVENC, NVDEC, CUDA), `nvidia-compute-utils-G07` (nvidia-smi),
  `nvidia-open-driver-G07-signed-kmp-meta` (all from NVIDIA's repo), `switcheroo-control`
  (hybrid-GPU laptops) and `(nvidia-open-driver-G07-signed-kmp-cachyos if kernel-cachyos)`.
  The compute packages and switcheroo-control were added on 2026-12-10, once the install
  test showed nothing else pulls them with Recommends off (docs/research/kmp.md). The first-boot helper
  ("Codecs and NVIDIA") adds NVIDIA's repo and installs it; users can also install it by hand.
  On stock Tumbleweed the -kmp-meta's own require picks `-kmp-default` instead.
- kernel-default, the fallback while the cert isn't enrolled, gets none of these KMPs: wired
  pads use the in-kernel xpad driver, and NVIDIA GPUs use nouveau/NVK (varanus-base).
  Changed 2026-12-23: that holds only until NVIDIA's driver is installed (`nvidia-common-G07`
  blacklists nouveau for every kernel), so the helper installs it only once the certificate
  is enrolled ("NVIDIA offer waits for the signing certificate under Secure Boot").
- Changed 2026-12-25 (user's choice): `varanus-gaming` no longer requires
  `xpadneo-kmp-cachyos` or `xone-kmp-cachyos`. Users who want them install them by hand
  (`zypper in xone-kmp-cachyos`, docs/user/xbox-controllers.md and `varanus-gaming`'s
  description, 0.6.0); nothing installs them by default. Reason: a
  missing controller module doesn't break the system. It only means no module on the newest
  kernel, and the previous kernel (multiversion) keeps its own; the require instead blocked
  fresh installs, and with "Release flow" every release, when xone 0.5.8 failed on 7.4.
  Wired pads still work through the in-kernel xpad driver. Tested 2026-12-25
  (docs/research/kmp.md "Kernel update with no matching KMP"): `zypper dup` to a kernel with
  no xone build exits 0 with no question and keeps the old KMPs and their module files
  (OBS keeps the failed package's last build published); purge-kernels removes old kernels
  with their KMPs but never the last one with an xone KMP, since that would take the
  userspace `xone`. Unverified: the module loading after a boot into the previous kernel.
  Alternatives considered: the installer installs them when available (Agama
  `optional_packages`); that plus a first-boot helper offer; xone only (xpadneo kept).
  NVIDIA stays as above: `nvidia-common-G07` blacklists nouveau, so a missing NVIDIA module
  leaves no working display.
- Open: the window after NVIDIA's repo publishes a new version and before our KMP syncs
  (up to a day plus the OBS build), when `nvidia-common-G07` requires a KMP version we don't
  have yet.
Reason: Varanus systems get the drivers by default, without forcing kernel-cachyos on
Tumbleweed users who install `varanus-gaming` through `patterns-varanus`, and NVIDIA's list
lives in a package that is versioned in git and install-testable.
Alternatives considered: plain Requires in varanus-gaming (forces kernel-cachyos on pattern
users); varanus-base (`:Core` would depend on `:Kernel`); the first-boot helper's own NVIDIA
package list (only the helper path tested, list outside packaging).

### Installer: stock Agama with a Varanus product file, image profile and post script (2026-12-10)
The ISO runs the unmodified Agama installer and adds three files of ours:
- A product file in `/usr/share/agama/products.d/`: `mandatory_patterns: [selinux]` and no
  other patterns, an explicit `mandatory_packages` list (varanus-base, the kernels,
  NetworkManager, openSUSE-repos-Tumbleweed, ...), classic GRUB, Tumbleweed's btrfs
  snapshot layout.
- An image profile Agama loads before the user arrives: `software.onlyRequired`, the
  Varanus repos with the OBS signing key fingerprint, `/` with `compress=zstd:1` (Agama
  ignores a product's `mount_options`), the post script.
- A post script: adds the first user to `gamemode` and `lact`, queues the kernel-cachyos
  MOK cert with the password the user just set (`agama config show` has it), and removes
  the selinux pattern packages.
Packaged as `varanus-installer` (`installer/`, 2026-12-12: `varanus.yaml`, `profile.json`,
`varanus-post.sh`, and a unit that loads the profile at boot); runs 1 to 10 of
`agama-vm-test.sh` used them as prototypes in `tests/installer/`.
Agama turns SELinux on only when the `selinux` pattern is selected, so the product selects
it and the post script removes the two pattern packages (their contents are varanus-base
Requires). Agama doesn't copy installation repos to the target, hence
openSUSE-repos-Tumbleweed.
Changed 2026-12-16: the product file also offers Varanus marker patterns in `user_patterns`
(Brave, preselected), and the post script installs a picked vendor app and removes the markers
("Brave install", "Vendor repos").
Reason: Agama already does what Tumbleweed's install needs (snapper root-on-snapshot,
SELinux, shim/GRUB, Secure Boot) and the VM test passes every installer requirement with
stock Agama (docs/research/installer.md, run 7, 2026-12-10).
Alternatives considered: Calamares (ships no openSUSE configuration, its zypp backend fails
on current zypper, no snapper, SELinux or MOK handling: all of it would be ours to write and
maintain); a patched Agama (a fork to maintain, with nothing it needs to change yet).

### ISO type: installer-only first, forked from the Agama ISO's KIWI description (2026-12-12)
The first Varanus ISO boots straight into the installer, as the stock Agama ISO does: a
kiosk browser shows Agama's web UI, with no live desktop to try. Its KIWI description is a
fork of `systemsmanagement:Agama:Release/agama-installer` (sources in Agama's `live/`
directory on GitHub), with our product file, image profile and post script added ("Installer").
Per-desktop KIWI profiles ("Desktop") pick which desktop the product file installs.
A live KDE Plasma ISO may follow later as another image.
Reason: the shortest way to a bootable, testable Varanus ISO, and the VM test already boots
this kind of ISO. Chosen by the user.
Alternatives considered: a live KDE ISO first, forked from `openSUSE:Factory:Live/livecd-openSUSE`
(lets users test their GPU before installing, ~3 GB; that image still uses YaST's
`live-net-installer`, and nobody upstream ships Agama in a live desktop yet: its Leap 16 list
says "TODO: Try Agama?", read 2026-12-12); both at once (the most work up front). Either way
Agama installs from the repos rather than copying the image.

### ISO sources: an OBS `_link` to Factory's `agama-installer`, our kiwi file overriding theirs (2026-12-12)
The `:Images` ISO package is a `_link` to `openSUSE:Factory/agama-installer`. It carries its
own `agama-installer.kiwi` (x86_64 only, our profiles and packages, no openSUSE branding),
which replaces Factory's file, plus an archive of our own files. `config.sh`,
`fix_bootconfig` and the `live-root` overlay come from Factory, so they always match
Tumbleweed's Agama packages. `config-cdroot.tar.xz` is ours (since 2026-12-20, below). scmsync can't merge a `_link` (obs-reference.md "SCM bridge"),
so this package is the exception to "Source delivery": its files live in `images/` and a
tools script pushes them with osc, as for the `obs/` metas. Our kiwi file is derived from
Agama's and carries `SPDX-License-Identifier: GPL-2.0-only`.
Verified 2026-12-12: `home:technicomp:benchtop:installer` links to Factory's
`agama-installer` with its own `_multibuild`; the expanded file is theirs, not Factory's, and
`agama-installer:TCBL` builds.
Reason: the least upstream code in our repo, and Agama's image scripts track Tumbleweed by
themselves. Chosen by the user.
Alternatives considered: a vendored fork of Agama's `live/` (~100 GPL-2.0 files) built via
scmsync (re-synced by hand each Agama release, and a newer Tumbleweed Agama could break it
silently); a `_link` that patches Factory's kiwi file instead of replacing it (breaks whenever
upstream edits the lines it touches).
Changed 2026-12-20 (add-iso-branding, design.md D1 and D2): the `_link` also replaces Factory's
`config-cdroot.tar.xz`. Its source is `images/config-cdroot/`: Factory's
`fix_bootconfig.x86_64` with `theme="varanus"` as its code change (Factory's picks `SLE`
or `openSUSE`), and Factory's `.signature` byte for byte. `tools/push-images` packs it, and it
stops the push when Factory's copy no longer matches the one recorded in
`images/config-cdroot/UPSTREAM`, so changes are carried over by hand. Reason: the ISO's boot
menu needs our theme's name, and only that script sets it. Chosen by the user. Alternatives
considered: committing the archive (a binary in git); a wrapper hook that patches the
generated `grub.cfg` (we'd own a copy of `fix_bootconfig` instead, and where KIWI runs the hook
from isn't known); our theme under the folder name `openSUSE`.
Changed 2026-12-20 (add-iso-branding task 3.2): a second code change, `quiet` before
`splash=silent` on the "Install" entry's kernel line. Factory's has `splash=silent` only, so
1-2 s of kernel and systemd text showed before the splash. Failsafe, Check Medium and Rescue
keep their text; text mode (`t`) gets `quiet` too, since it only changes GRUB's terminal and
turns Plymouth off. Reason: the spec's "no boot text" on the default entry. Chosen by the user
("Fix both"). Alternative considered: a `quiet` variable that text mode clears (more lines
that differ from Factory's).

### Installer post script: named by file:// URL in the image profile; inst.auto profiles repeat it (2026-12-13)
varanus-installer's `profile.json` names the post script as
`{"name": "varanus-post", "chroot": false, "url": "file:///usr/libexec/varanus-installer/varanus-post.sh"}`;
load-profile loads the file as is (0.2.0; 0.1.0 inlined the script with jq). A user's
unattended profile (`inst.auto=` or an OEMDRV disk) loads after ours. If it sets any
`scripts`, it must carry that same entry, and if it sets `software.extraRepositories`, it
must repeat our three repos. Users get this in the install docs once they exist.
Reason: a later profile with a `scripts` key replaces the whole `scripts` object, so an
unattended install would skip varanus-post (no MOK cert, no default boot kernel, no
gamemode/lact groups; docs/research/installer.md "A user's profile replaces our scripts").
With the URL form, keeping it takes one short entry. Chosen by the user.
Alternatives considered: document only, with users inlining the script (long, and out of
date with each package update); wrap agama-autoinstall so ours is merged back in (catches
careless profiles, but ties us to Agama's unit and loader internals).

### OpenSpec: specs hold shipped behavior, changes for behavior changes (2026-12-13)
OpenSpec (CLI 1.14.0, schema `spec-driven`) is layered on the existing docs:
- `openspec/specs/`: behavior Varanus ships and has verified, as SHALL requirements with
  WHEN/THEN scenarios. Each requirement cites the research note or test that proves it.
- `decisions.md` stays the "why". A change's `design.md` links to the entries it relies on
  and doesn't restate them; a new choice made during a change still goes here via /decide.
- `system-config.md` stays the plan for what isn't built yet. An item moves into a spec
  when it ships and is verified.
- `roadmap.md` links active changes (`openspec/changes/<name>/`) and doesn't copy their tasks.
- A change (proposal, delta specs, design, tasks) is used for work that adds or alters
  user-visible system behavior: a package feature, an installer step, a default. Fixes that
  restore spec'd behavior, version bumps, docs and tooling go in directly.
Reason: specs give each shipped behavior a checkable contract, without moving the plan or
the reasoning out of the documents that already hold them. Chosen by the user.
Alternatives considered: specs replace system-config.md (mixes the plan with verified
behavior); changes only, minimal specs (no contract for later changes to check against);
a change for every multi-step task (overhead for tooling and refactors).

### Desktop Recommends: varanus-desktop-kde requires what stock Tumbleweed KDE gets (2026-12-13)
For the GTK, WebKitGTK and gsettings Recommends that the gaming audit left to the desktop
package, varanus-desktop-kde matches stock Tumbleweed KDE: it Requires gvfs (with the
gvfs-backends and gvfs-fuse stock pulls), adwaita-fonts, cantarell-fonts,
xdg-desktop-portal-gtk, gstreamer-plugins-good and gstreamer-plugins-good-gtk, and udisks2
directly (Plasma's device handling needs it; today it only comes through varanus-base's
fwupd). Still left out, as triaged 2026-12-12 in `docs/recommends-baseline.txt`:
notification-daemon (Plasma has its own), the gtk3 immodules (per language), the gvfs AFC and
Samba backends. Also required, beyond stock KDE (which installs neither): gstreamer-plugins-bad
and geoclue2 (both Tumbleweed Oss; required, not built by us). The exact list is fixed in the
varanus-desktop-kde OpenSpec change.
Reason: the fewest surprises for GTK apps on Plasma (Lutris, Bottles, Steam's dialogs);
chosen by the user, who also asked for gstreamer-plugins-bad and geoclue2.
Alternatives considered: only what fills a known gap (gvfs, adwaita-fonts, udisks2, fwupd);
only Plasma's own needs (udisks2, fwupd), GTK apps without gvfs.
Evidence: `tools/tw-pkg plan fwupd plasma6-desktop plasma6-workspace dolphin discover6
sddm-qt6 flatpak` (Requires only vs stock, Tumbleweed 2026-12-13) and
`tools/recommends-drift` (snapshot 20261210): gstreamer-plugins-good comes only from
`patterns-kde-kde_multimedia`; docs/research/gaming-recommends.md.
Added 2026-12-14, chosen by the user: VLC (with its Phonon backend) as the media player and
plasma6-nm-openvpn. Stock KDE gets both only from patterns, so the Recommends audit couldn't
list them. Not OpenConnect or PPTP. Alternatives considered: Haruna (pulls a second ffmpeg),
mpv (almost no interface), no player (docs/research/desktop-kde.md).

### Graphical package manager: Myrlyn, not YaST (2026-12-14)
varanus-desktop-kde requires `myrlyn`. Discover handles only Flatpaks and firmware (no PackageKit),
so this is the graphical tool for RPM packages, repos and distribution upgrades. Chosen by the user.
Reason: one 1.6 MB Qt 6 package, actively released, against 112 packages (170 MB, Qt 5, KF5 and
Ruby) for YaST's software module. It gets root through its own `sudo -A` wrapper and password
prompt, and varanus-base requires sudo.
Alternatives considered: YaST's software module (also lets the user add other YaST modules, which
Varanus leaves out anyway); no graphical tool, only `zypper`.
Evidence: docs/research/desktop-kde.md (comparison and dry-run installs, 2026-12-14).

### Location service off by default: geoclue2 installed, every source disabled by a drop-in (2026-12-13)
geoclue2 is installed ("Desktop Recommends"), but it gives no location until the user turns it on.
`varanus-settings` ships a geoclue drop-in that sets `enable=false` for the `ip`, `wifi`,
`3g`, `cdma`, `modem-gps` and `network-nmea` sources. Tumbleweed's geoclue2 2.8.2 has all of
them on and is D-Bus activated (read from the RPM, 2026-12-13). geoclue reads drop-ins
only from `/etc/geoclue/conf.d/`, in name order, so ours is
`/etc/geoclue/conf.d/20-varanus-location.conf`. A user's file that sorts after it
(`90-location.conf`) turns sources back on (docs/research/geoclue.md, 2026-12-13).
It lives in `varanus-settings`, not in a desktop package, so every edition gets it ("Desktop").
Reason: no location lookups (and no requests to a network location service) unless
the user asks for them. Chosen by the user.
Alternatives considered: stock behavior, sources on (what Tumbleweed does); mask
`geoclue.service` (apps that ask wait for a D-Bus timeout, and turning it on takes root
and `systemctl unmask` instead of a config file); the drop-in in `varanus-desktop-kde`
(each future edition would need a copy); geoclue2 left out (the user asked for it).

### KWallet off by default: a vendor kwalletrc in varanus-desktop-kde-settings (2026-12-14)
KWallet is off until a user turns it on. `varanus-desktop-kde-settings`, a subpackage that
`varanus-desktop-kde` requires, ships `/etc/xdg/kwalletrc` with `Enabled=false` under
`[Wallet]`. A user's `~/.config/kwalletrc` wins. The KWallet packages stay installed, so
turning it on needs no install, and pam_kwallet can unlock the wallet at login then.
Evidence: docs/research/kwallet.md. Chosen by the user.
Consequence: nothing provides the Secret Service (`org.freedesktop.secrets`), so apps that
store passwords there can't. Some fall back to their own, weaker storage, others ask each time.
Revisited 2026-12-31: kept off (user's choice) after `gh` saved its token in plain text on the
user's machine. Brave and Electron apps fall back to a fixed-key store. docs/user/passwords-and-kwallet.md
lists what has no Secret Service and how a user turns the wallet on.
Alternatives considered: KWallet on and unlocked by the login password (stock Tumbleweed KDE,
and the plan until now); the packages left out (Plasma needs the libraries, and turning it on
would take an install); the file in `varanus-desktop-kde` (removing Kate would remove it) or in
`varanus-settings` (desktop-agnostic, see "Desktop").

### Desktop look: Klassy, Varanus palette, Sweet Ambar Blue panel theme, Panel Colorizer pills (2026-12-14)
The KDE edition's look, as one `Varanus` global theme that applies the parts below. Chosen by
the user, 2026-12-14. Research and unverified items: docs/research/desktop-look.md. It gets
its own OpenSpec change after `add-desktop-kde`.
- App style and window decoration: Klassy (no Kvantum, no Darkly). Title-bar buttons are not
  Sweet's colored dots.
- Colors: the Varanus palette (navy, teal, amber), not Sweet's blue.
- Panel and widget theme: Sweet Ambar Blue Plasma theme, recolored and credited.
- Top bar: floating pills with Panel Colorizer (OBS build with its C++ plugin; the floating
  dialogs options stay off). Bottom dock: a plain Plasma panel.
- What is in the bars (user, 2026-12-14): launcher left, clock center, a CPU/GPU/memory pill next
  to the tray on the right, no virtual desktop switcher. The dock dodges windows and pins Brave,
  Steam, Lutris, Discord, Konsole, Dolphin; an app not installed at the first login gets no pin.
- Icons: BeautyLine, shipped unmodified under its own name.
- Blur: KWin's own. Better Blur DX is out of the defaults (game performance reports, exact-KWin
  version pin); it may return as an optional package. Material You colors: maybe an opt-in later.
- Packaging: our own pinned packages for Klassy, Panel Colorizer, BeautyLine and the Sweet
  theme, not users adding other people's OBS repos.
- Tried in a VM on Plasma 6.8.4 (2026-12-14): Klassy 6.7.3 works as released, so no `6.8temp`
  commit. The default theme is named by a vendor file, `/usr/etc/xdg/kdeglobals`; Plasma reads it,
  so nothing goes in `/etc/xdg`. Users who never picked a global theme get the new colors, style
  and icons at their next login and keep their panels.
- Desktop and terminal (user, 2026-12-15): a plain desktop with no icons
  (`org.kde.desktopcontainment`, not the folder view), and Konsole with a Varanus profile and
  color scheme as its default.
Alternatives considered: Kvantum with Sweet's artwork (see-through windows, but a second theme
engine to recolor and keep in step); Darkly; Sweet's own colors.
Changed 2026-12-15 (user): Klassy stays installed and the default, but a user who removes it
keeps the rest of the look (colors, icons, panel theme, bars, Konsole scheme); only the app style
and title bars fall back to Breeze. So the look subpackage no longer requires Klassy; the
`varanus-desktop-kde` metapackage does, like a default app. Before, removing any part removed the
whole look. Plasma falls back by itself: tried in a VM on Plasma 6.8.4 with only the klassy RPM
removed (KWin logs "Could not locate decoration plugin" and uses Breeze). Panel Colorizer,
BeautyLine and the panel theme stay required by the look.

### Baloo default: file names only, game folders excluded, a vendor baloofilerc (2026-12-18)
Plasma's file search (Baloo) stays installed and on, but by default it indexes file names only
and never the folders games are installed in. `varanus-desktop-kde-settings` ships
`/usr/etc/xdg/baloofilerc` with `only basic indexing=true` and `exclude folders` listing
`~/Games` (Lutris and Heroic) and the hidden Steam, Lutris, Bottles, Heroic and Wine folders,
native and Flatpak. The hidden ones are skipped by stock Baloo; listing them keeps them out if
the user turns on hidden folders. A user's `~/.config/baloofilerc` wins (System Settings >
File Search). Evidence: docs/research/baloo.md; details in the `add-baloo-default` change.
If the VM shows `baloo_file` doesn't read `/usr/etc/xdg` in the session, the file moves to
`/etc/xdg` as `%config(noreplace)`, as `kwalletrc`.
Reason: installing or updating a game doesn't set off indexing I/O while the user plays, and
search by name keeps working. Chosen by the user (2026-12-12; the full folder list 2026-12-18).
Alternatives considered: stock Baloo (content indexing, `~/Games` indexed); only `~/Games`
excluded (the one folder indexed today; rejected for the hidden-folder case); Baloo off or
removed (Dolphin and the launcher lose search by name, and turning it on would take an
install); the file in `varanus-settings` (Baloo is KDE's, "Desktop"); a first-login script
writing the user's file (a frozen copy per user that later fixes don't reach).

### Branding art: ship the AI-generated art, rebuilt in layers for 4K, `CC-BY-SA-4.0` (2026-12-18)
The branding packages (login screen, splash, wallpaper, GRUB theme, icons) use the Varanus art
the project owner made with an AI image generator (`docs/branding/concept-2026-12.png`,
`splash-2026-12.webp`; origin in `docs/branding/README.md`). The files there stay reference only:
shipped assets are cut from them and rebuilt in layers so they stay sharp up to 4K and fit any
aspect ratio:
- wordmark ("VARANUS", "OS", side rules), tagline and hexagon pattern redrawn as clean SVG
  geometry (the tagline in an OFL font, converted to outlines);
- the lizard head upscaled with an AI upscaler (Real-ESRGAN, BSD-3-Clause) and cleaned by hand,
  still a raster;
- the swoosh background as its own upscaled layer that covers any screen, the logo centered on top;
- a simplified mark for 16 to 48 px (menu icon, tray, favicon), drawn separately from the gray
  one-color variant.
License: `CC-BY-SA-4.0` like all artwork ("License"), covering whatever copyright exists in the
work. AI-generated parts, and redraws made by Claude, may have none; the name and logo are
protected by trademark (`TRADEMARKS.md`), not by the license.
Reason: chosen by the user (2026-12-18), so branding ships without waiting for a human redraw.
Alternatives considered: placeholder art (navy, palette, name in an OFL font) until a person
redraws the logo; waiting for a human or commissioned redraw (the only way to a clear
copyright); the AI images shipped as they are (soft edges at 4K, 16:9 only); `CC0-1.0` for the
AI art (most honest about no claim, but changes "License" and mixes labels with later
human-made art).

### Branding packages: Tumbleweed's `*-branding-*` model, Plymouth on by default (2026-12-18)
A new source package `varanus-branding` (`branding/`, noarch, `:Core`) builds desktop-agnostic
subpackages: `plymouth-branding-varanus` (provides `plymouth-branding`, the `varanus` theme),
`grub2-branding-varanus` (theme in `/usr/share/grub2/themes/varanus/`), `varanus-wallpapers`
and `varanus-logos`. `varanus-base` Requires `plymouth`, `plymouth-dracut`,
`plymouth-branding-varanus` and `(grub2-branding-varanus if grub2-common)` (was `if grub2`
until 2026-12-18: no installed package provides `grub2`, which on x86_64 is BIOS GRUB), so every
install boots with the Varanus splash. The GRUB package sets `GRUB_THEME` in `/etc/default/grub` from `%post`, as
Tumbleweed's `grub2-branding-openSUSE` does, but only when the line is missing, commented out,
already ours, or names `grub2-branding-openSUSE`'s own theme (added 2026-12-19, user: that
package wrote it, and ours replaces it): an admin's own theme stays. Both boot packages also
obsolete Tumbleweed's (`plymouth-branding-openSUSE`, `-upstream`, `grub2-branding-openSUSE`;
added 2026-12-19, user): the provide-and-conflict pair alone makes zypper ask which to keep,
which stops an unattended update. KDE-only pieces (login theme, Plasma splash, wallpaper
default, launcher mark, About page) go in `varanus-desktop-kde` ("Desktop").
Details: `openspec/changes/archive/2026-12-20-add-branding/design.md` D1, D3, D4.
Reason: Tumbleweed's own packages pick a provider of `plymouth-branding` and read
`GRUB_THEME`, so following its model makes ours the one installed, reaches existing installs
through `zypper dup`, and lets COSMIC reuse the boot pieces.
Alternatives considered: the files inside `varanus-base` and `varanus-desktop-kde` (no
`plymouth-branding` provider, so the solver picks openSUSE's); `GRUB_THEME` set only by the
installer's post script (existing installs never get it); always overwriting `GRUB_THEME` as
openSUSE does; no Plymouth (text boot, as today).

### Release package: `varanus-release` replaces `openSUSE-release`, as Aeon-release does (2026-12-23)
A new `varanus-release` package (`:Core`) takes the place of Tumbleweed's `openSUSE-release`,
built the way Tumbleweed's own Aeon-release is (`openSUSE:Factory/000release-packages`):
- its own `/usr/lib/os-release` (`NAME="Varanus OS"`, `ID="varanus"`, `ID_LIKE` keeping
  `opensuse-tumbleweed`, `opensuse` and `suse`) with the `/etc/os-release` symlink, so GRUB
  titles, `hostnamectl` and the About page say Varanus OS;
- its own `/etc/products.d/` file and `product(Varanus)`, plus what Tumbleweed packages need
  from a release package: `distribution-release`, `suse-release`, `product-update() = dup`;
- Tumbleweed's `weakremover()` list (about 67,000, how `zypper dup` drops removed packages) by
  `%include` of Factory's `weakremovers.inc`, kept current by a daily sync (see "Release
  package's dropped-package list", 2026-12-23).
A name other than "openSUSE" also moves new bootloader installs to `/EFI/varanus` and stops
shim-install refreshing an existing fallback `EFI/boot/bootx64.efi`: Varanus needs its own fix
for the fallback (see "EFI fallback refresh", 2026-12-23). Details and evidence:
docs/research/release-package.md.
Reason: the user's choice (2026-12-23): fully ours, and the same model Tumbleweed uses for its
own derivatives.
Alternatives considered: a `_link` to `000release-packages` with a patch for the os-release
text (a five-product multibuild to trim; staging-bot changes the spec about twice a day);
keeping `openSUSE-release` and changing only visible names (GeckoLinux; tools still report
openSUSE Tumbleweed); keeping it and rewriting `/etc/os-release` from a file trigger (Lyra OS;
`rpm -V` flags it, two sources of truth).

### Release package's dropped-package list: daily sync from Factory, committed to main (2026-12-23)
`release/weakremovers.inc` is generated: Factory's `000release-packages/weakremovers.inc`
plus the `weakremover()` lines written into Factory's `openSUSE-release.spec`, so the list
equals Tumbleweed's own. `tools/release-sync` reads both anonymously from OBS's public API.
On a change it sets `Version` to the date and adds a `.changes` entry.
`.github/workflows/release-sync.yml` runs it daily and commits `release/` to main, as
`kmp-sync.yml` does for data-only syncs; the push rebuilds `varanus-release` on OBS. The tool
refuses any line that isn't a comment or `Provides: weakremover(...)`, and a list that shrank
by more than 10%. Either case fails the run instead of committing.
Reason: dropped packages reach Varanus within a day or two of Tumbleweed with no daily click,
and the list is pasted into a spec, so it is checked line by line.
Alternatives considered: an OBS `_service` with `download_url` (not rerun daily under
`scmsync`, not in git); reading the published `openSUSE-release` RPM's provides (needs rpm
tooling and a 60 MB download in the Action); a pull request each day (a click for data only).
Design: openspec/changes/archive/2026-12-24-add-release-package/design.md D4.

### EFI fallback refresh: a transaction file trigger in `varanus-release` (2026-12-23)
Under the name `varanus`, shim-install and update-bootloader no longer refresh an existing
`EFI/boot/bootx64.efi`. `varanus-release` ships `/usr/libexec/varanus-release/efi-fallback`
and runs it from `%transfiletriggerin -- /usr/share/efi/x86_64`, after the whole transaction
(shim's `%posttrans` reinit included). When the ESP holds `EFI/varanus/shim.efi` and the
fallback is openSUSE's shim (CA string `openSUSE Secure Boot CA1`, shim-install's own test)
but differs, it copies our shim, `fallback.efi` and `MokManager.efi` into `EFI/boot/`. A
missing fallback is left to shim-install; any other fallback (Windows, another distribution)
is left alone. It logs each step and never fails the transaction.
Reason: keeps the firmware fallback as current as Tumbleweed's own name does, with Secure
Boot on and off; it lives in the package whose name change causes the need, on every system.
Alternatives considered: keep "openSUSE" as `NAME`'s first word (fails the Varanus name);
set `GRUB_DISTRIBUTOR` (changes the titles too); patch or divert `shim-install` (Tumbleweed's
file); `shim-install --removable` on each update (overwrites another system's fallback).
Design: openspec/changes/archive/2026-12-24-add-release-package/design.md D5.

### Our repos on installed systems: a `varanus-repos` package with a zypp repo service (2026-12-23)
A separate `varanus-repos` package ships our OBS repos as a zypp repo service, the way
`openSUSE-repos-Tumbleweed` ships Tumbleweed's (`/usr/share/zypp/local/service/`,
`/etc/zypp/services.d/`). A package update can then change the repo URLs on installed systems,
for example to `:Release`. The image profile's `extraRepositories` stay, for the install
itself; the post script removes the plain repo files Agama writes from them into the target.
Reason: the user's choice (2026-12-23). Agama's copies point at `:Core`, `:Gaming` and `:Kernel`
directly and no package owns them (docs/research/release-package.md).
Alternatives considered: the service inside `varanus-release` (one package fewer, but the
release package would carry repo config too); keeping Agama's plain files and moving them with
a one-off migration script when `:Release` comes.
Two of its files are in `/etc` (`# varanus-check: allow-etc`): `/etc/zypp/vars.d/varanus_repo_dir`
and the `%ghost` `/etc/zypp/services.d/varanus.service`. libzypp reads repo variables and
services only there; it doesn't read `/usr/etc/zypp/vars.d/` (2026-12-23,
docs/research/release-package.md "varanus-repos"). Its key reaches the rpm database through
`openSUSE-build-key`'s importer, since no scriptlet can import while rpm holds its lock
(user's choice, 2026-12-23; design D6). Refined 2026-12-24: `%post` also starts the importer's
service once, because its timer counts from the service's last run and never fired otherwise
(VM, task 6.1).

### Mirror choice: libzypp's defaults, no speed minimum, no IPv4 forcing (2026-12-26)
Varanus ships no zypp setting for mirrors or download speed: no `download.min_download_speed`
drop-in, no IPv4 preference, no mirror-ranking tool. Tumbleweed's repos stay on
`cdn.opensuse.org` (from `openSUSE-repos-Tumbleweed`), ours on `download.opensuse.org`.
Reason: a speed minimum only moves zypper among the few nearby mirrors MirrorCache lists,
and when every mirror is below it, an update fails instead of finishing slowly; our repos
have no second mirror at all. A full stall is already cut after 180 s
(docs/research/mirrors.md "A minimum speed drop-in", "cdn.opensuse.org"). User's choice.
Alternatives considered: a low minimum (about 20 KB/s over 60 s) in `varanus-base`; forcing
IPv4 (only the environment variable `ZYPP_MEDIA_CURL_IPRESOLVE` can, and it breaks IPv6-only
networks); `mirrorsorcerer` or `rankmirror-ng` (they rewrite `/etc/zypp/repos.d/` and
`zypp.conf`); pointing our repos at `cdn.opensuse.org` (only metadata is cached there).

### Release flow: CI releases into a frozen `:Testing`, tests it in a VM, then releases it into `:Release` (2026-12-24)
A GitHub Actions workflow (daily cron, and by hand) does the release:
- When every build in `:Core`, `:Gaming` and `:Kernel` has settled and something differs from
  `:Release`, it runs `osc release` (release targets with `trigger="manual"`) into `:Testing`.
  Nothing builds in `:Testing`, so its repo stays as released.
- A package VM test on the GitHub runner (KVM; Tumbleweed cloud image, Secure Boot on) installs
  the Varanus set from `:Testing` as Agama would, enrolls the MOK, boots kernel-cachyos, and
  checks that the KMPs load and that SDDM and Plasma start. It also updates a system installed
  from the current `:Release` to the candidate.
- If the test passes, `:Testing` is released into `:Release`. The CI uses OBS release tokens
  (GitHub secrets), not our password. The full Agama ISO install stays a local test.
- In the same change, installed systems move to the single `:Release` repo through the
  `varanus-repos` service, the image profile's install repos become `:Release`, and `:Images`
  builds from `:Release` instead of `:Core`.
Reason: users get only tested builds, and what ships is exactly what was tested, because
`osc release` copies whatever is built at that moment (user's choices, 2026-12-24).
Alternatives considered: releasing straight from the build projects behind a checksum check
(a rebuild can still land between the check and the release); the full Agama ISO install in CI
(needs a candidate ISO, takes up to 2 h, and its screen checks are fragile on shared runners);
running after every push (more runs and more waiting on OBS); switching users over in a
later change.
Verified 2026-12-24 (docs/research/release-flow.md "OBS probe"): a project can be both a
release target and a release source (`:Testing`); a released copy has the same RPM bytes and
stays as released after a new build; a token with no package releases over `/trigger/release`;
`OBS:LimitReleaseSourceProject` refuses other sources. `:Testing` and `:Release` need a
`<path>` (with builds disabled), or OBS marks them "no build type" and never publishes; with
one, both are signed with our home project's key, the one `varanus-repos` pins. Free
GitHub-hosted Linux runners expose `/dev/kvm` (the job must make it usable by the runner user
with a udev rule).
Changed 2026-12-25: a failed or unsettled build in `:Core`, `:Gaming` or `:Kernel` holds the
whole release, so `:Release` is never a mix of new and held builds (user's choice). With
"KMPs for kernel-cachyos" (failures on a newer kernel aren't patched) that means a KMP that
fails on a new kernel series holds every package, the kernel included, until a fixed release
reaches Factory. Alternatives considered: a failed package keeps its last released build
(needs a rule that holds the kernel back with its KMPs); a list of packages that may fail.
Changed again 2026-12-25 (user's choice, with "KMP install"): a failed or unsettled
`xpadneo` or `xone` build in `:Kernel` doesn't hold the release; their last released build
stays in `:Release`. The release test installs those KMPs only when the candidate has a build
that fits its kernel, and otherwise gives a NOTE, not a FAIL. Every other package, NVIDIA's KMP
included, still holds the release. Reason: neither is required any more, so a gap breaks no
install or update.

### Heroic: an unchecked choice in the installer, from Tumbleweed (2026-12-26)
Heroic (Tumbleweed's `heroic-games-launcher`) is a choice in Agama's software step, unchecked
by default: a pattern `varanus_heroic` (`patterns-varanus-heroic` in `:Core`) that requires
`heroic-games-launcher`. The post script keeps Heroic as installed by the user and removes the
pattern, as for every Varanus pattern ("Brave install", "Patterns and recommends").
`varanus-gaming` doesn't require it. On an installed system: `sudo zypper install
heroic-games-launcher`.
Reason: user's choice (2026-12-26): Heroic is optional, and about 600 MiB installed. Tumbleweed's
2.22.4 resolves again (`tools/tw-pkg plan`, 2026-12-26; it failed on `libwoff2dec.so.1.0.2` on
2026-12-05).
Alternatives considered: checked by default, as Brave; an offer in the first-boot helper (a
new root verb, only where `varanus-desktop-kde` pulls the helper in); a Requires of
`varanus-gaming` (not optional); a user doc only.

### `:Optimized`: shelved, no rebuilds for now; flags stay as `obs/core.prjconf` has them (2026-12-26)
No `:Optimized` project and no Factory rebuilds for now. If it comes back, it is a curated
list, not a full rebuild, and the CPU-target flags stay Tumbleweed's plus `-march`
("CPU-target flags"); CachyOS's `-O3 -fno-plt` is not adopted. Revisit it only
for a package whose benchmark gains clearly past noise (about 5% or more), or when the
`x86_64_v4`/`znver4` targets come.
Reason: Mesa, the best candidate, gains 1 to 2% on RADV shader compiles with CachyOS's flags
and nothing with `-march=x86-64-v3` alone, while our build lagging Factory's breaks fresh
installs and silently holds Factory updates (exact-version 32-bit pins, arch stickiness),
and a `_link` under `:Core`'s target builds Mesa with no Vulkan drivers
(docs/research/optimized.md). User's choice.
Alternatives considered: rebuild Mesa and its 32-bit side as RPM arch `x86_64` with `-O3
-fno-plt` (a rebuild on every Factory bump and untested zypper behaviour for 1.7%); probe
another candidate first (Wine, gamescope, zstd; gains expected to be as small); a full
rebuild (the lag problem for every package).

### Optimized library copies: `varanus-hwcaps` installs them at run time, run by `varanus-update` (2026-12-29)
- `varanus-hwcaps` (Python, reading zypp's cache with libsolv's `python3-solv`, so it
  needs no zypp lock) finds, for each glibc-hwcaps level the CPU
  supports (`ld.so --help`, "supported"), the `<pkg>-x86-64-vN` copies in enabled repos
  whose `<pkg>` is installed and that aren't installed yet. It finds them by name and
  confirms each by its Supplements on `patterns-glibc-hwcaps-x86_64_vN`. With no argument
  it lists them; `install` installs them in one zypper transaction. It works for any
  level and any repo, so v4 copies (ours or Tumbleweed's) need no change.
- `varanus-update`, like Garuda's `garuda-update`: refresh, `zypper dup`, then
  `varanus-hwcaps install`. The place for other update chores later.
- A zypp commit plugin only reminds: after a transaction it writes to the terminal how
  many copies are missing and the command (a plugin's stderr only reaches zypper's log;
  docs/research/hwcaps.md "Reminder"). It can't install them, since zypper holds its lock.
- The installer post script runs `varanus-hwcaps install` once.
- `varanus-base` drops its 38 conditional hwcaps Requires; the drift job stops reporting
  hwcaps copies.
- Package layout and names are settled in the OpenSpec change.
Reason: no zypp or libsolv setting applies Supplements without Recommends, and when the
tool falls behind only a speedup is missing, while a stale Requires can block `zypper dup`
for every user at once (docs/research/hwcaps.md). User's choice.
Alternatives considered: bot-generated conditional Requires for all 122 (works with every
frontend, but lags Tumbleweed by a release cycle and can stop `dup` when Tumbleweed drops a
copy but keeps its library); Recommends back on (gives up onlyRequires); `zypper inr` (34
unrelated Recommends, no v3 copies); a service that installs in the background after each
transaction (fully automatic, but zypper changing the system unasked is surprising;
deferred until the reminder proves too easy to ignore).

### Host package queries: read-only `zypper` and `rpm` on the host; changes still in `tools/tw` (2026-12-30)
The host runs Varanus since 2026-12-28, so Claude may query it with `zypper` (search, info,
what-provides, repos, packages, list-updates and the other list commands, without sudo) and
`rpm` (`-q`, `-V`, `--checksig`). Anything that changes a system (install, remove, refresh,
`--dry-run` installs, key imports, `rpmdb` rebuilds) still runs in `tools/tw` or a throwaway
container, or is the user's to run. Builds (`osc`, `obs-build`, `rpmbuild`, `rpmlint`, `kiwi`)
stay in `tools/tw`. `.claude/hooks/guard_bash.py` enforces it. The host is one user's system
(our repos, Packman, local changes), so what stock Tumbleweed ships is still checked with
`tools/tw-pkg`, and Tumbleweed behavior with /experiment.
Reason: answering "what does this machine have?" (bump e, `rpm -q kernel-cachyos`) needs the
host's own package database; a query can't change it. User's choice (roadmap bump a).
Alternatives considered: keep the full block (every question about the host goes through the
user); allow all `zypper` and `rpm` on the host (a Claude call could change the user's daily
system).

### Time zone: Varanus Setup asks at the first login when the installer's default was kept (2026-12-30)
Agama never guesses the time zone: it uses a hardcoded `Europe/Berlin` unless the user opens
"Language and region" (docs/research/installer.md "Time zone"). When the user didn't pick one
in the installer, Varanus Setup (the first-boot helper) shows a time zone offer at the first
login: a picker with the current zone, Keep, and a Detect button that looks the zone up from the
IP address only when clicked. A zone picked in the installer is never asked about again.
How the installer records the case, the lookup service and the root verb are settled in the
OpenSpec change. Settled there (2026-12-30): the installer's post script writes a marker,
`/var/lib/varanus-firstboot/timezone-default`, holding the zone it left, and Detect asks
`download.opensuse.org/rest/myip` (MirrorCache) for the country only (add-timezone-offer D1, D5).
Reason: the zone is right for users outside Germany, with no network location lookup nobody asked
for ("Location service off by default"). User's choice (roadmap bump d).
Alternatives considered: a GeoIP lookup at the ISO's boot that preselects the zone in Agama
(Anaconda and Ubuntu do; right with no click, but an unasked location lookup); UTC as the
installer default plus the same offer (no silently wrong foreign zone, but UTC until answered);
a note in the install guide only (the bug stays).

## Open
- None (2026-12-26).
