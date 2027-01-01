# Roadmap

Check items off as they're completed. `/handoff` updates this file at the end of each session.

## Next up
> In progress (2026-12-28): the user's machine runs Varanus now. `git`, `gh`, `docker`,
> `docker-buildx`, `ShellCheck` installed by the user (setup done, below). First check
> `tools/tw` and `tools/check` run on this host. The user's home restore is complete (2026-12-31):
> no Garuda/CachyOS desktop config left, only app data (Brave site settings, LibreWolf flag, Falkon
> profile named `garuda`); backups in `~/garuda-config-backup/`. Bumps found on the first day, not yet fixed or
> verified, in order:
> a. Done 2026-12-30 (user: yes): read-only `zypper`/`rpm` queries allowed on the host, changes still
>    in `tools/tw` (decisions.md "Host package queries"; `guard_bash.py`, CLAUDE.md).
> b. v3 hwcaps copies: shipped and archived 2026-12-29 (`openspec/changes/archive/2026-12-29-add-hwcaps-tool/`,
>    new specs `optimized-libraries`, `system-update`). Release run 52588801350 (user OK; 0 fail) put `varanus-base` 0.10.0,
>    `varanus-installer` 0.4.0, `varanus-update` 0.1.0 in `:Release` (52586575153 before it hit
>    OBS maintenance, released nothing). OBS didn't rebuild the ISO; `osc rebuild` built Build7.5;
>    VM test on it, Secure Boot on: 252 pass, 0 fail, 39 copies. User's machine: `varanus-hwcaps`
>    says nothing is missing, no copy left "unneeded". Results in research/hwcaps.md.
>    Never feed `yes` to `script`: it buffers unread input (2026-12-29 it filled 31 GiB RAM).
> k. SELinux on this host (repo disk `unlabeled_t`, bind mounts unreadable, `tools/check` false
>    greens): fixed 2026-12-29 with `--security-opt label=disable` in `tools/tw` and the
>    /experiment and /osc `docker run` lines (user's choice over relabeling). `tools/recommends-drift`
>    too (2026-12-29), and every `docker run` in `tests/*/` (858d0d2, 2026-12-29). `tools/check` now
>    catches a shellcheck error; the `bash -c "$(cat ...)"` and tar-on-stdin workarounds in
>    tests still work but are no longer needed.
> c. Codecs helper died on zypper's problem (exit 5) 2026-12-28: Packman's `libavcodec62` pm.6 needed
>    `libcodec2.so.1.2` after Tumbleweed moved to `libcodec2-1_3`. Cleared by Packman's pm.7 (D3 passes
>    2026-12-30, packman.md). Packman's own mirror list has no North American mirror (same five).
>    Done 2026-12-30: `varanus-firstboot` 0.1.4 exits 10 naming the library, removes the repo it
>    added; release run 52764395776 (user OK; 0 fail) put it in `:Release` (not on the ISO).
>    Archived (`openspec/changes/archive/2026-12-30-explain-codecs-solver-failure/`).
> d. Time zone: done 2026-12-30 (decisions.md "Time zone"). Varanus Setup offers the zone at the
>    first login when the installer's default was kept. Release run 52860646970 (user OK; 0 fail) put
>    `varanus-installer` 0.5.0 and `varanus-firstboot` 0.2.0 in `:Release`; `osc rebuild` built ISO
>    Build7.6; VM test on it, Secure Boot on: 262 pass, 0 fail (installer.md "Time zone").
>    The user's machine was installed before 0.5.0, so it has no marker and gets no offer: if its
>    zone is wrong, `sudo timedatectl set-timezone <Zone>` fixes it.
> e. Done 2026-12-30: the host runs `kernel-cachyos-7.4.0.5-1.2`, the build in `:Release`
>    (`rpm -q`, `zypper se -s`); `uname` says `7.4.0-1-cachyos` (`fix-kernel-version`).
> f. Window Buttons and Window Title: dropped 2026-12-31 (user's choice), change archived unfinished
>    (`openspec/changes/archive/2026-12-31-add-window-applets/`, 7/14, no spec synced). VM run found
>    Window Buttons stuck on Breeze (wrong kwinrc group; desktop-look.md "Window Buttons and Window
>    Title"). Package dirs kept, shelved: not on OBS, meta 0.6.0 doesn't require them.
> g. Restoring a home from another distro leaves its desktop config: Garuda's plasmarc theme
>    killed the Varanus splash, a store wallpaper plugin left a black desktop, `environment.d`
>    set `BROWSER`, `EDITOR`, `TERM=xterm`. Decided 2026-12-31 (user): nothing for now, a known
>    issue; revisit if other users report it (options then: a docs/user page or a Varanus Setup check).
> h. No clipboard CLI: done 2026-12-30. `varanus-desktop-kde` 0.6.0 (Requires `wl-clipboard`) built
>    in `:Core`, release run 52740755098 (user OK; 0 fail) put it in `:Release`; VM test on ISO Build7.5
>    (no rebuild: not on the ISO), Secure Boot on: 259 pass, 0 fail, round-trip on both boots.
>    Archived (`openspec/changes/archive/2026-12-30-add-clipboard-cli/`).
> i. `kf.iconthemes: Icon theme "AdwaitaLegacy" not found` (2026-12-29, user: complete the
>    chain): `beautyline-icon-theme` now requires `adwaita-icon-theme-legacy`, built and
>    tested locally (desktop-look.md "BeautyLine's fallback chain"). Done 2026-12-29: 3.0.5-139.1
>    built in `:Core`, release run 52618303539 (user OK; 0 fail) put it in `:Release`. Not on the
>    ISO (`images/agama-installer.kiwi`), so no ISO rebuild.
>    Also seen with it: xdg-open prints `remaining: 0`, a debug echo upstream fixed 2026-03-26
>    (xdg-utils 07d6d685); Tumbleweed's snapshot is 20251025, devel `X11:common:Factory`, no
>    request open. User's call: ask the maintainers (draft offered), or wait.
> j. `gh auth login` saved its token in plain text: no Secret Service on the session. Decided
>    2026-12-31 (user): KWallet stays off, documented in docs/user/passwords-and-kwallet.md
>    (decisions.md "KWallet off by default", Revisited). The user turns it on for themselves.
> l. Every kernel-cachyos install on a sudo-only system (root locked) prints `Failed to get root
>    password hash`, `Failed to import /etc/uefi/certs/75B9F6A1.crt`, `%post ... scriptlet failed,
>    exit status 255` (seen on the user's machine 2027-01-01, `zypper dup` to 7.4.0.5-1.3; Secure
>    Boot off there, kernel installed, zypper exit 107, which our tools accept). Known and kept by
>    decisions.md "kernel-cachyos MOK enrollment" (SUSE's cert-script unchanged; kernel-cachyos.md
>    "--root-pw"). User's call later: skip the `--root-pw` import when root is locked (leave it to
>    `varanus-secureboot`) so the warning goes, or keep it. Verify in a VM before changing.
> Vendor keys issue #9: Packman's key expires 2027-03-31 and Packman's copy still has that date.
>   Decided 2027-01-01 (user): a vendor key not yet renewed is a WARN until 30 days before expiry
>   (`tools/vendor-keys-check --fail-days`, exit 3; the workflow keeps #9 open, run green; test
>   25 pass; decisions.md "Vendor repos", Changed 2027-01-01). Runs red again from 2027-03-01, or
>   when Packman renews it (then: refresh the key file, bump `varanus-firstboot`).
> add-timezone-offer shipped and archived 2026-12-31 (spec `system-time-zone`; bump d above).
> No VM is running.
> Next actions (2027-01-01): 1. Check the first Vendor keys run after 14141d4 is green and #9 names
> the Packman warning (`gh run list --workflow vendor-keys.yml`; next scheduled ~14:00 UTC
> 2027-01-02; a dispatch needs the user's OK). The 2027-01-01 13:58 run was red but ran on
> 54d56fd, before the fix; locally `tools/vendor-keys-check` exits 3 (one WARN, Packman).
> 2. Tiling bake-off: stage 1 for A without PlasmaZones and for C done 2027-01-01, 0 failures
> each (tiling-desktop.md "Stage 1 results"). `plasmazones/` 3.7.0 packaged and built locally
> 2027-01-01 (0 rpmlint errors; RPM in `build-out/plasmazones/`), never installed or run, not on
> OBS. Next: (a) add it to `tests/tiling/vm-bakeoff.sh` A (`gput` the local RPM,
> `zypper in --allow-unsigned-rpm`; `plasmazones.service` wanted by
> `kwin-noctalia-session.target`) and run A in full, with gamescope nested in Plasma too; ask
> before starting it if the user is using the machine. (b) Then `obs/packages/plasmazones.meta.xml`
> (subproject not decided: ask the user). Stage 2 is the user's.
> 3. (user action) `sudo zypper dup` for `varanus-firstboot` 0.1.4.
> Waiting: `openspec/changes/fix-kernel-version/`
> (4/8): group 4 waits for CachyOS 7.4.1. Checked 2026-12-31 ~14:00 UTC:
> newest tag still `cachyos-7.4.0-5`, no bump PR open, daily runs green. Upstream now sets pkgrel
> one above the tag release (`_tagrel=5`, `pkgrel=6`, linux-cachyos b98f8d1b), so
> `tools/kernel-bump` gives `review=tag release 5 differs from pkgrel 6`. Harmless while
> `changed=0`, but while the offset lasts every same-series bump opens a PR instead of going to
> `main`. Decide after 7.4.1 whether to accept pkgrel = tag release + 1.
> Firstboot 0.1.4 needs an update on the user's machine (host has 0.1.3; `:Release` has 0.1.4).
> Before a release run, check `tools/obs-release status` (the 2026-12-29 21:32 run
> missed desktop-kde 0.6.0, not yet built then).
> Drift: baseline entry re-pointed to `python313-backports.zstd` (7a2ec1b, 2026-12-29; review 0, stale 0).
> `tests/varanus-desktop-kde/install-test.sh` was broken by `varanus-base` 0.10.0 (needs
> `varanus-release`); fixed in b3495ff. Other install tests that install `varanus-base` may be too.
> Setup done 2026-12-29: host tools in README.md "Host tools" (QEMU, xorriso, mtools installed by
> the user; VM tests run here); osc logged in on this host; `openspec` 2.5.0 in `~/.local`; `tools/tw` and `tools/check` run here.
> `tests/varanus-settings/verify.sh` reads `/proc/sys` (no `/usr/sbin` on a user's PATH); all pass.
> Setup done 2026-12-28: docker group and service, `gh` logged in; Garuda reset ran (58 items in
> `~/garuda-config-backup/.config`). Varanus splash shows after the reset (user, 2026-12-31).
> Fixed in the user's home only: `.bashrc` Garuda line, Konsole profile, wallpaper, plasmarc
> theme, `environment.d` (backups `*.garuda-bak`).
> Next (2026-12-28, in the eighty-ninth session): 1. Tiling bake-off stage 1 (docs/research/tiling-desktop.md "Stage 1 results"): B passes
> (4debcf9); A without PlasmaZones and C pass (2027-01-01, above). Stage 3
> runs on the user's machine after the switch.
> 2. `openspec/changes/fix-kernel-version/`: 4/8, group 4 waits for CachyOS 7.4.1 (still
> `cachyos-7.4.0-5` at 2026-12-28 11:30 UTC; no bump PR open). A 7.4.0 re-tag before 7.4.1
> collides again (kmp.md "kernel-cachyos version fix").
> Daily-driver switch (user action, unblocked: the disk notice is in ISO Build7.3): the user's private checklist
> `daily-driver-checklist.local.md` (gitignored, `/*.local.md`): backup, disks, installer,
> checks, recovery for their machine.
> Package comments still name `openspec/changes/add-hwcaps-tool` (now under `archive/`): `update/`
> (`varanus-update`, `varanus-hwcaps`, `varanus-hwcaps-reminder`, `varanus_hwcaps.py`), `installer/varanus-post.sh`.
> Package comments still name `openspec/changes/retry-vendor-install` (now under `archive/`):
> `patterns/patterns-varanus.spec`, `patterns-varanus-rpmlintrc` (installer fixed in 0.3.3). Fix each with that package's next bump, not alone.
> After a release that changes an ISO package, check the ISO rebuilt (`osc buildhist`); OBS
> didn't by itself on 2026-12-27 or 2026-12-28 (release-flow.md "ISO from :Release").
> Scheduled Actions run late or not at all: on 2026-12-28 none of the 05:17 to 06:17 UTC runs
> had started by 11:30 UTC (2026-12-27: 6 h late, release 11:37 dropped). Dispatch with the
> user's OK when a run is due.
> No VM is running.
> Done 2026-12-28 (eighty-ninth session): installer-disk-notice shipped and archived
> (`openspec/changes/archive/2026-12-28-installer-disk-notice/`, new spec `installer-storage`):
> release run 52328851032 (dispatched, user OK; 0 fail) put varanus-installer 0.3.3 and xone
> 0.6.1 (KMP sync bot) in `:Release`; OBS didn't rebuild the ISO again, `osc rebuild` built
> Build7.3; `DISKS=several` on Build7.3: 257 pass, 0 fail, notice titled "Check the disk
> Varanus erases" (installer.md "Several disks"). Private checklist updated (no unplugging
> step). No VM is running.
> Done 2026-12-28 (eighty-eighth session): installer-disk-notice tasks 1.1 to 3.3 (c419286,
> 3a92538): `installer/disk-notice`, started by load-profile; `agama-vm-test.sh DISKS=several`
> (260 pass, 1 fail, a test bug fixed after) and the default run (0 fail), stock Agama ISO;
> `disk-choice-exp.sh MEDIUM=usb` (installer.md "Several disks", API fields).
> Done 2026-12-28 (eighty-seventh session): waiting items checked (no CachyOS 7.4.1; release
> 17:29 UTC 2026-12-27 "Nothing new"; ISO Build7.2 current; `:Core`/`:Gaming` clean). Published
> ISO Build7.2 full install, Secure Boot on: 249 pass, 0 fail (NOTE: xdg-desktop-portal-kde core
> dump after a logout). Multi-disk experiment (above). Daily-driver checklist written.
> No VM is running.
> Decided 2026-12-26: `:Optimized` shelved, no Factory rebuilds (decisions.md "`:Optimized`";
> user's choice). Kernel boot gap released as is (user's choice): updated systems keep booting
> `7.4.0-2-cachyos` until 7.4.1 (release-flow.md "Third release"). decisions.md "Open" is empty.
> Done 2026-12-27 (eighty-fifth session): tiling desktop research (user's idea, after
> KineticWE): docs/research/tiling-desktop.md with the projects, a source survey of gaming
> protocols (`tests/tiling/source-survey.sh`: only KWin and Hyprland have fifo and
> commit-timing; niri and cosmic-comp lack tearing and HDR), candidates A to C, stages 1 to 3
> and a decision rule (no KWin fork). Not decided; nothing run in a VM. No VM is running.
> Done 2026-12-27 (eighty-fourth session): stale checkboxes ticked (CPU check, Recommends
> drift, KIWI ISO). `agama-vm-test.sh` runs `tests/varanus-settings/verify.sh` at each boot
> (243 pass, 0 fail; `verify.sh` USB-line bug fixed; zram.md "On an installed system"; pushed
> d53cc56 by the user). Encrypted boot look closed: `ENCRYPT=1` run 252 pass, 0 fail;
> `tests/branding/vm-enc-prompt.sh` shows the EFI `grub.cfg` can't draw our background
> (`grub.efi` lacks `gfxterm_background`) and shim/grub2 updates rewrite it; user kept today's
> prompt (branding.md "Themed disk password prompt"). No VM is running.
> Done 2026-12-27 (eighty-third session): retry-vendor-install 3.2 to 5.2, archived
> (`openspec/changes/archive/2026-12-27-retry-vendor-install/`, spec `vendor-repos` synced):
> 4.1 VM runs 226 and 230 pass, 0 fail (`TW_MIRROR=https://ftp.fau.de/opensuse`; a mid-sync
> mirror refused the first try); pushed 5e02124..a80fa56 (user OK); release run 52138632886
> (dispatched, 0 fail) put `varanus-installer` 0.3.2 and `patterns-varanus` 0.2.1 in
> `:Release`; ISO Build7.2 (`osc rebuild`) carries the retry. add-heroic archived
> (`openspec/changes/archive/2026-12-27-add-heroic/`). No VM is running.
> Done 2026-12-27 (eighty-second session): add-heroic 5.1 (run 52117345042 dispatched, user OK:
> 0 fail, `varanus_heroic` dry run PASS; `:Release` has `patterns-varanus` 0.2.0,
> `varanus-installer` 0.3.1, `varanus-settings` 0.9.0), 5.2 (`:Images` r6, ISO Build7.1, user
> OK), 5.3. retry-vendor-install 2.2 (`patterns-varanus` 0.2.1, step 6c skips vendor markers,
> `tools/vendor-keys-check` dependency check; vendor-keys-test 24 pass) and 3.1
> (`vendor-post-test.sh` modes `twfail`, `twfail-unreachable`, `shortfault`: 76 pass, 0 fail;
> mirror list finding in installer-app-selection.md "Mirror list after a failed refresh").
> No VM is running.
> Done 2026-12-27 (eighty-first session): add-heroic 2.2, 3.1, 4.2: 4.2's Roboto fail traced to
> `fonts-config`'s `60-family-prefer.conf` (Roboto first); `varanus-settings` 0.9.0 pins Noto
> Sans (design.md D4, user's choice; `tests/fonts/roboto-test.sh`); 4.2 third run 173 pass, 0
> fail; pushed 5e02124 (user), `:Core` built all three; 3.1 host run 48 pass, 0 fail.
> `vendor-keys.yml` daily (user's choice). retry-vendor-install 2.1. No VM is running.
> Done 2026-12-26 (eightieth session): add-heroic 4.1 (0 fail); retry-vendor-install 1.1 to 1.3
> (`tests/installer/vendor-fallback-exp.sh`: zypper drops a repo whose refresh fails, no
> fallback to its cache; libzypp walks MirrorCache's list within a run; 42c67fb), D3 decided.
> No VM is running.
> Done 2026-12-26 (seventy-ninth session): klassy build race fixed
> (`klassy-styleconfig-build-order.patch`, deterministic test in desktop-look.md; 0173a5e);
> release test's update check accepts old multiversion kernels (885850e); release run
> 51986231665 released 13 packages to `:Release` (kernel-cachyos 7.4.0.5-1.1, `varanus-base`
> 0.9.1, klassy 6.7.3-115.1; xone left out). add-heroic 1.1 to 1.3, 2.1 (`patterns-varanus`
> 0.2.0, `varanus-installer` 0.3.1, `vendor-post-test.sh` heroic mode: 49 pass, 0 fail).
> `installer/` comments now name the archive paths; `repos/varanus-repos.spec` still names
> `openspec/changes/add-release-flow` (fix with its next bump). No VM is running.
> Done 2026-12-26 (seventy-eighth session): fix-kernel-version groups 1 to 3 (`tools/kernel-bump`
> `Version:` switch with a review reason, `tests/kernel-cachyos/purge-test.sh` 0 fail; pushed
> ae7e520, no OBS rebuild). Found the klassy race holding the release (item 1). No VM is running.
> Done 2026-12-26 (seventy-seventh session): `vendor-test.sh` cases F to H; Mesa built four
> ways (`tests/optimized/mesa-build.sh`), drm-shim (`mesa-shim.sh`), fossilize benchmark of
> three Steam caches (`mesa-bench-all.sh`; user's OK to read the caches, copied to the
> scratchpad only). No VM is running.
> Package comments still name `openspec/changes/add-release-flow`: `repos/varanus-repos.spec`
> (`installer/` fixed in add-heroic 2.1); fix it with that package's next bump, not alone.
> Same for `gaming/varanus-gaming.spec`'s Heroic comment ("left out while ... can't be
> installed"): Heroic is now an installer choice (add-heroic 5.3); fix it with the next bump.
> Done 2026-12-26 (seventy-sixth session): roadmap item 6, mirror speed: nothing to ship
> (user's choice; decisions.md "Mirror choice", docs/research/mirrors.md "A minimum speed
> drop-in", "cdn.opensuse.org"; tests `tests/mirrors/slow-mirror-test.sh`). `:Optimized`
> zypper test (`tests/optimized/vendor-test.sh`): a fresh install takes our `x86_64_v3` build;
> once installed it stays even when Factory's is newer, so a Factory package needing the new
> version fails until ours catches up. No VM is running.
> Done 2026-12-26 (seventy-fifth session): `recommends-drift.yml` `shell: bash` (user OK), run
> 51940834571 green, closed issue #5. 5.2 (Agama from OBS, 212 PASS), 5.3 (`:Images` paths
> `:Release`, user OK; ISO Build6.6), 6.2 (published ISO, Secure Boot on 219 / off 163 PASS;
> `varanus-base` 0.9.1 in `:Core` only isn't offered: `vm-release-check.sh` `NEWER_IN_CORE`),
> 7.1, 7.2. GitHub refused PR creation by Actions after the repo move: the user enabled
> "Allow GitHub Actions to create and approve pull requests"; kernel-bump PR #7 (7.4.0-5)
> reviewed and merged (user OK). No VM is running.
> New bug (8.1, 2026-12-25): purge-kernels never removes a kernel-cachyos while one runs
> (Version `7.4.0.1` vs uname `7.4.0-1`; docs/research/kmp.md "Kernel update with no matching
> KMP"). Fix (user's choice): decisions.md "kernel-cachyos version" (`Version: %{kver}`) in its
> own OpenSpec change, to propose (spec, `kernel-cachyos.spec`, `tools/kernel-bump`, a purge
> test); it must land with the next kernel version (7.4.1 or later), not within 7.4.0.
> Done 2026-12-25 (seventy-fourth session): 2.4 (runner test, run 51836546598: 0 fail, 9 min;
> download.opensuse.org 46.6 MB/s, kept), 3.4 (secret `OBS_RELEASE_TOKEN` set by the user;
> bootstrap run 51838579718 released 26 packages; nothing-new, unsettled and forced-failure runs
> pass), 4.3 (`MIRROR=1` Agama run, 220 PASS), 6.1 (run 51849525613 released `varanus-repos`
> 0.2.0 and `varanus-installer` 0.3.0 with the first update half; 0.1.1 systems move at
> `zypper up`). Branch `one-release-repo` merged (b1bd48d) and pushed. Bug found and fixed:
> `release.yml` steps had no pipefail, so a failed test passed and `promote` ran (stopped by
> chance); now `shell: bash` and promote checks `fails: 0` (rule in github-actions.md). A push
> touching no package still makes `:Core`/`:Gaming` dirty for a minute or two. All in
> docs/research/release-flow.md. No VM is running.
> Done 2026-12-25 (seventy-third session): 8.3 `varanus-gaming` 0.6.0 (no controller KMP
> requires; built on OBS), 8.4 (`obs-release` `left` lines; `ci-vm-test.sh` installs a KMP only
> with a build for its kernel: run 7 on the OBS repos, install half 0 fail, xone NOTE, xpadneo
> loads; update-half FAIL on the empty `:Release` fixed after), 8.5 docs/user/xbox-controllers.md.
> OBS webhook: every push after the repo move got 403 "token not enabled": GitHub refused OBS's
> status report (old owner's SCM token), so OBS disabled the token. Fixed with a new SCM token
> for the org repo (the /osc skill has the steps). No VM is running.
> Done 2026-12-25 (seventy-second session): 8.1 (`tests/kmp/kernel-update-test.sh`: old KMPs kept
> on a kernel update with no xone build; purge-kernels keeps the last kernel with an xone KMP;
> OBS keeps a failed package's last build published), 8.2 (delta spec, design.md).
> Repo moved (2026-12-25): GitHub `Apeirux-Studio/Varanus-Linux` (user transferred it from
> `Nwyfre`). All references, OBS project and package metas (scmsync) updated and applied (user
> OK); 15 packages got a `.changes` entry for `URL:`. `images/agama-installer.kiwi` changed
> too: it reaches OBS only with the next `tools/push-images`. The builds after the move fetched
> from the new URL (`_scmsync.obsinfo`, 2026-12-25).
> Done 2026-12-25 (seventy-first session): 2.1 to 2.3. `tests/release/ci-vm-test.sh` run 6:
> 0 fail (54 PASS, 35.5 min), install half (Secure Boot, MOK, kernel-cachyos, KMPs, SDDM
> theme, Plasma) and update half (second VM, `dup` to the candidate). The test now does what
> the installer does where the cloud image differs (release-flow.md "Release test on the
> host"). `FORCE_MISSING=xone-kmp-cachyos` FAILs naming it. Workflow: `test_only`,
> `candidate`, `base` dispatch inputs; download-speed step; summary; the install VM's disk is
> removed before the update VM (runner disk).
> Done 2026-12-25 (seventieth session): 1.4 (user OK): `:Testing` and `:Release` created
> (`obs/testing.meta.xml`, `obs/release.meta.xml`), release targets on `:Core`, `:Gaming`,
> `:Kernel`, `OBS:LimitReleaseSourceProject` on `:Release`; live metas equal the files, both
> repos `published`, no rebuild. 3.1 `tools/obs-release` (+ `list`), 3.2
> `tests/release/obs-release-test.sh` with stub `obs-stub.py` (19 pass), 3.3
> `.github/workflows/release.yml` (actionlint clean, not pushed or run). design.md D3/D5 now
> include `list`, the promote checks and the `bootstrap` guard. `/public/source/<prj>` lists
> `:Testing`/`:Release` packages, `_result` doesn't (release-flow.md). The /osc skill has the
> attribute command.
> Done 2026-12-25 (sixty-ninth session): OBS probe (docs/research/release-flow.md "OBS probe"), all
> 5 steps pass. `osc rebuild` ends "unchanged" (build-compare), so step 2 now changes the source
> (scmsync to 9bee060). Repos with no `<path>` are "broken: no build type" and never publish;
> with a Factory path they publish only the released RPMs, signed with `:Core`'s key. `/public/`
> API reads need no login. Probe projects deleted (user OK); no release token was left (EXIT
> trap). design.md (D1 to D8) and tasks.md written. Task 1.3: decision "Release flow" changed
> (user's choice): a failed or unsettled build holds every release. No VM is running.
> Done 2026-12-24 (sixty-eighth session): decision "Release flow" (user's choices: frozen `:Testing`, a
> package VM test on the GitHub runner, daily cron, users and installer move to `:Release` in the
> same change). docs/research/release-flow.md: OBS source (a release token with no package releases
> one named package per `/trigger/release` call, run as its owner; names kept; source limit
> attribute), GitHub runners have `/dev/kvm`, `tests/repos/service-move-test.sh` (3 repos to 1 at
> the next up/dup/ref, no question; `dup` downgrades unreleased newer builds). xone 0.6.0
> (2026-12-23) has the 7.4 fix, Factory still 0.5.8: wait. Recommends drift still fails on xone
> (expected). No VM is running.
> Package comments still name `openspec/changes/add-release-package` (now under `archive/`):
> `base/varanus-base.spec`, `release/varanus-release.spec`, `repos/varanus-repos.spec`,
> `repos/repoindex.xml`. Fix each with that package's next bump, not alone (as for
> `varanus-firstboot`).
> Idea: make agama-vm-test.sh stop and print Agama's issues when `agama install` is refused.
> Done 2026-12-24 (sixty-seventh session): 6.3. New `tests/release/vm-fallback-test.sh`: Secure
> Boot on and off, 23 pass each, 0 fail (docs/research/release-package.md "EFI fallback in a
> VM"). No older shim on the history mirror (snapshots from 2026-11-30, all shim 16.1, same
> binary); the stand-in is the package's non-NX `shim.non-nx.efi`.
> 6.4 (user OK): hold lifted, 7 commits pushed; OBS published `varanus-base` 0.9.0,
> `varanus-installer` 0.2.9, `varanus-repos` 0.1.1; the ISO needed `osc rebuild` (Build6.4).
> Published ISO, mirror `Core` refreshed (Kernel, Gaming still 2026-12-20's), no local RPMs:
> Secure Boot on 228 pass, off 172 pass, 0 fail (docs/research/release-package.md "Published
> ISO install"). 7.1, 7.2 done. Change archived (user OK; 6.5 hardware open), delta specs
> synced: new main specs `system-identity`, `update-repos`; `boot-menu` gains "Entries carry the
> Varanus name". No VM is running.
> Done 2026-12-24 (sixty-sixth session): add-release-package 6.1, 6.2. New
> `tests/release/vm-release-check.sh` (run by agama-vm-test.sh, or alone on a kept disk):
> Secure Boot on 222 pass, off 166 pass, 0 fail (docs/research/release-package.md "Installed
> system checks"). Bug fixed: `openSUSE-build-key-import.timer` (only `OnUnitActiveSec=5min`)
> never fires while its service hasn't run since boot; `varanus-repos` 0.1.1 `%post` also starts
> the service (`--no-block`); key back after about 310 s. `tests/repos/install-test.sh` builds
> its update one version up (56 pass). 6.2: `vm-update-test.sh` takes `W`, `SECUREBOOT`,
> `CODECS=0` and checks os-release and the product: 0 fail. `varanus-repos` 0.1.1 is not on
> OBS yet (it rides with the held commits). No VM is running.
> Done 2026-12-24 (sixty-fifth session): 5.4. `MIRROR=1` runs a test post script that disables the
> service's `varanus:*` repos in the target; installed system verified (disabled, uncached, only
> mirror repos and `varanus-local` enabled). Agama selects `product:Varanus` from the extra repo
> (D7 fallback not needed). Fixed post step 4c: it removed `varanus-local.repo` too; now only the
> three plain aliases (post-repos-test 14 pass).
> Done 2026-12-24 (sixty-fourth session): 5.2, 5.3. Installer `base_product: Varanus`, post step
> 4c removes plain `varanus-*.repo` (+ `.rpmsave`, caches; keeps `service=` files and keeps all if
> no service in target), `tests/installer/post-repos-test.sh` (13 pass), install-test 55,
> post-grub 25. `tools/recommends-drift`: Varanus side adds `product:<base_product>`, stock side
> `openSUSE-release`: review=0 stale=0 on 20261222 with local base/release/repos + 7.3.10 kernel dirs.
> The scheduled (cron 06:17 UTC) `release-sync.yml` run: check
> `gh run list --workflow release-sync.yml`. Bot commits land on main: `git pull` first.
> Done 2026-12-24 (sixty-third session): add-release-package 4.3 to 4.6, 5.1.
> `tests/repos/install-test.sh` (55 pass), `tools/vendor-keys-check` `OWN_KEYS` watches our
> OBS key (19 pass), `varanus-repos` 0.1.0-1.1 published in `:Core` (pushed, e0d19eb),
> `varanus-base` 0.9.0 requires release and repos (install test 148 pass).
> Open: our OBS key expires 2029-02-10; whether an extended key replaces the installed one
> is untested (docs/research/release-package.md "Watching our OBS key").
> `firstboot/varanus-firstboot.spec` line 26 still names the change's old path
> (`openspec/changes/add-first-boot-helper/design.md`): fix it with the next
> `varanus-firstboot` bump, not alone.
> Mirror: `Core` refreshed 2026-12-23; `Kernel` and `Gaming` are 2026-12-20's: don't refresh
> those while xone has no 7.4 KMP. No VM is running.
> Done 2026-12-23 (sixty-first session): add-release-package 4.1, 4.2. `tests/repos/service-test.sh`
> (docs/research/release-package.md "varanus-repos"): a zypp variable in a `ris` URL is kept in the
> `.repo` file and expanded on use (change moves repos at once); only `/etc/zypp/vars.d/` is read.
> `gpgkey=file://` alone still asks (exit 4); `rpm --import` from scriptlets fails on rpm's lock;
> `openSUSE-build-key`'s importer works. User's choice: `%post` arms that importer (D6, decisions.md).
> Agama's files: priority 99, autorefresh, keep off. New `repos/` (varanus-repos 0.1.0, builds,
> rpmlint clean, container smoke test ok; `%preun` removes the service), meta file, README row.
> The import timer itself (systemd) is untested: task 6.1 checks it in the VM. Not pushed.
> Done 2026-12-23 (sixtieth session): add-release-package 2.7, 3.1 to 3.3. New
> `tests/release/efi-fallback-test.sh` (40 pass): shim's `%posttrans` reinit runs before our
> `%transfiletriggerin` in zypper's default mode, with `ZYPP_SINGLE_RPMTRANS=1`, and with a
> package after shim (a stub stands in for `update-bootloader`; the real one in a VM is 6.3).
> New `.github/workflows/release-sync.yml`; `varanus-release` package meta applied, built and
> published in `:Core` (`zypper se -t product` lists `Varanus`); `.obs/workflows.yml` has its
> step. By-hand run committed 45f4070 (Factory rev 4472), OBS rebuilt `-2.1`; a second run
> changed nothing. Pushed 1028d93 (user OK). docs/research/release-package.md "EFI fallback
> refresh", "Published in `:Core`", "Daily sync on GitHub".
> Done 2026-12-23 (fifty-ninth session): add-release-package 2.4 to 2.6. New
> `tests/release/install-test.sh` (50 pass). No rpm tag makes a plain `zypper dup -n` swap
> `openSUSE-release` (the installed `product:openSUSE` stays, with Obsoletes too); user's choice:
> Conflicts only, one-time `zypper -n in --force-resolution varanus-release`. Fixed `Varanus.prod`
> (vendor from `%vendor`, arch noarch), whose mismatch stopped every later dup. Our OBS vendor is
> `obs://build.opensuse.org/home:johnny_swingdice`. docs/research/release-package.md "Install
> and swap"; spec scenario, design D1 updated.
> Done 2026-12-23 (fifty-eighth session): add-release-package tasks 1.1 to 2.3. Reran the
> product and ID scans (added a `product(Plain)` control); decisions "Release package's
> dropped-package list" and "EFI fallback refresh"; new `release/` (varanus-release),
> `tools/release-sync` with `tests/release/sync-test.sh` (18 pass); `tools/check` skips the
> bare-spec "unexpanded macro" warning for URL-encoded product provides.
> Done 2026-12-23 (fifty-seventh session): proposed add-release-package. Verified first: a
> `product() = Varanus` provide in a plain createrepo_c repo gives zypper a selectable
> `product:Varanus` (so `base_product: Varanus` can work; `product(Varanus)` alone doesn't);
> `dkms` reads `ID_LIKE`'s first word; Aeon-release ships no vendors file (ours must carry
> `00-openSUSE.conf`); shim's `%posttrans` runs `update-bootloader --reinit` (fallback trigger
> must run after it). docs/research/release-package.md "Product solvable, tools that read `ID`,
> shim scripts". Nothing built or pushed.
> Done 2026-12-23 (fifty-sixth session): add-first-boot-helper 2.3, 5.1, 5.2, 6.1; change
> archived (user OK, 5.3 hardware left open as with add-flat-boot-menu), delta specs synced:
> new main specs `first-boot-helper`, `media-codecs`, `nvidia-driver`; `vendor-repos` "Key
> changes are caught" covers the helper's keys. `vendor-keys.yml` run 51400772246 by hand
> passed (brave, nvidia, packman ok). The push of b367c7c reached OBS (webhook 200 "ok") with
> the new `varanus-firstboot` step. osc login fixed (user). Package meta
> applied; `varanus-firstboot` 0.1.3, `varanus-desktop-kde` 0.5.0, `varanus-base` 0.8.1,
> `varanus-secureboot` 0.3.1 built and published in `:Core`; the OBS RPM matches the local
> build. Full install from ISO Build6.2 (published repos via the mirror, no local RPMs): 189
> pass, 1 fail from a test race (fixed: `agama-vm-test.sh` waits for autoinstall's
> "Configuration loaded"; boot-only rerun 12 pass). `vm-test.sh` on that disk: 33 pass, 0 fail
> (docs/research/firstboot.md "Full ISO install from the published repos").
> Done 2026-12-23 (fifty-fifth session): task 4.3, user's choice. No Tumbleweed FFmpeg or
> GStreamer update is near (Tumbleweed, Packman, multimedia:libs on 8.1.3 and 1.28.10), so new
> mode `tests/packman/test.sh newer-tw` repackages Tumbleweed's 14 FFmpeg/fdk-aac builds one
> version up (vendor openSUSE, priority 99): `up` takes them before the switch, after it `dup`,
> `up` and `dup --allow-vendor-change` take none (docs/research/packman.md "Tumbleweed ships a
> newer build first"). VM rerun (`BOOT=1`) caught Packman's FFmpeg rebuild `1699.12.pm.1`: `up`
> moved the 6 libraries Packman to Packman, 14 pass, 0 fail, no vendor change. The research note
> had said the container cases showed this; they hadn't ("Inferred, not seen", now seen).
> OpenSpec CLI 2.4.2 (user upgrade) fails `--strict` on requirement text over 500 characters:
> user's choice, the 35 long requirements (7 main specs, the change) now have short
> "Verified by:" lines (test, date, note; details stay in the notes and archived change specs),
> 9 statements tightened; rule in `.claude/rules/docs.md` and `openspec/config.yaml`.
> `tools/check`: 0 errors. The user made the OpenSpec skills and commands global
> (`~/.claude/skills`); their removal from `.claude/` is committed with this handoff.
> Done 2026-12-23 (fifty-third session): task 3.7: `MokNew` is mode 0600 while it waits and a
> user's `mokutil --list-new` prints nothing (docs/research/secureboot.md "A queued certificate,
> seen without root"), so the 0.1.2 window showed the install button with the certificate queued
> (root helper refused). User's choice: a state file. `varanus-secureboot` 0.3.1: `check` writes
> the pending certificates to `/run/varanus-secureboot/enroll-queued` (0644), `%post` runs it on
> upgrade; `varanus-firstboot` 0.1.3 reads it, Requires `varanus-secureboot >= 0.3.1`, and the
> NVIDIA success line is "Done. Restart the computer to use it." (was a repeat). Container
> tests: state 46, UI 24, root 51, install 28, guide 103. Fresh install with both: 184 pass
> (boot1 look checks fixed by `look-check.sh`'s panel wait); `vm-test.sh` 33, `vm-nvidia-test.sh`
> 64, `vm-update-test.sh` 14, all 0 fail; screenshots checked by eye. Specs' "Verified by:"
> updated; research note docs/research/firstboot.md (4.4). `vm-update-test.sh` takes `BOOT=1`:
> its rerun on snapshot 20261222 upgraded 17 packages, no codec one, no vendor change.
> Recommends drift CI fails daily since 2026-12-22: xone KMP only for 7.3.10, kernel 7.4.0
> (expected, waiting on xone); `tools/recommends-drift-solve` now prints the `+problem` lines.
> Done 2026-12-23 (fifty-second session): user decision "NVIDIA offer waits for the signing
> certificate under Secure Boot" (decisions.md, design D8): `nvidia-common-G07` blacklists nouveau
> for every kernel and kernel-default has no NVIDIA module. Task 3.8, `varanus-firstboot` 0.1.2:
> waits while the certificate is flagged, or queued (`sudo varanus-secureboot` clears the flag;
> read without root from efivarfs `MokNew`); root helper exit 9; guide updated. Container tests:
> state 41, UI 24, root 49, install 27, guide 103 pass. A first chain run was stopped: the first
> password dialog after login came after more than 30 s, and the rest of 4.1 failed with it
> (`vm-lib.sh` now waits 60 s); no results kept. The 0.1.2 install run: 171 pass, 13 fail, all
> boot1 look checks: `appletsrc` read before Plasma wrote the panels (a screenshot a minute later
> shows bar and dock complete; boot2 passed them all). `tests/installer/look-check.sh` now waits up
> to 90 s for the panels; not rerun yet. `vm-nvidia-test.sh` reworked: run 2 (flagged) and run 2q
> (queued) check the waiting box and the root helper's refusal; run 3 installs again.
> Done 2026-12-22 (fifty-first session): 4.1 rerun after moving its helpers into
> `tests/varanus-firstboot/vm-lib.sh`: 32 pass, 0 fail (32 is every check the script prints;
> the 33 recorded below and in the 4.1 "Verified by:" lines can't come from it: fix to the new
> run's count). New `vm-nvidia-test.sh` (4.2): binds a sample sysfs tree (real devices plus a
> Turing 0x10de:0x1e04) over `/sys/bus/pci/devices`, so the real window runs the NVIDIA offer
> (license, password, install, message) three times: Secure Boot on with the OBS certificate
> enrolled (restart only, no flag), on with a throwaway self-signed certificate in
> `/etc/uefi/certs` flagged by `varanus-secureboot check` (names `sudo varanus-secureboot`),
> and off. First run: runs 1 and 2 passed (varanus-nvidia 0.1.0-2.1 and the cachyos KMP
> 620.85.02_k7.3.8_1 from our repos, NVIDIA's 620.85.02 userspace, pinned key, `nvidia.ko`
> signed by the enrolled OBS cert, 110 s); run 3 failed only because the copied vars keep
> Secure Boot on even with the non-MS OVMF build: now boots with fresh
> `ovmf-x86_64-4m-vars.bin` and restores the Secure Boot vars after. New `vm-update-test.sh`
> (4.3): `zypper up` then `dup`, vendor comparison after each, never run yet. Found and fixed
> in the tests: `a11y.py texts` printed no log lines (Qt names the log field "Log"), so the
> "no key question in the log" checks of 4.1 and 4.2 read nothing; they now also fail when the
> log pane has no zypper command. NVIDIA's newest G07 (2026-12-22) is 620.85.02, the KMP's.
> Nothing pushed (the push is task 5.1).
> Done 2026-12-22 (fiftieth session): 4.1. `vm-test.sh` 33 pass, 0 fail, screenshots in
> `build-out/vm/firstboot/` checked by eye; `look_brave_dock` fix confirmed (install 185 pass).
> Found and fixed (`varanus-firstboot` 0.1.1): Packman's GStreamer packages have no H.264
> decoder, so the codecs offer also installs Tumbleweed's `gstreamer-plugins-libav` (user's
> choice; `avdec_h264` on Packman's `libavcodec62`); a Packman repo the offer added and couldn't
> refresh is removed again, so a retry can take another mirror; the success line no longer
> repeats the panel text and the log ends at its last line. Test fixes: SDDM autologin needs
> `DISPLAYMANAGER_AUTOLOGIN` in `/etc/sysconfig/displaymanager` (drop-in `User=` is ignored,
> docs/research/desktop-look.md); AT-SPI role is `button`; arguments to the guest quoted.
> Container tests on 0.1.1: root 44, guide 103, install 27, UI 21, state 33 pass. Not pushed
> (as below: the push is task 5.1).
> Done 2026-12-22 (forty-ninth session): 3.6. User guide `docs/user/codecs-and-nvidia.md`;
> `tests/varanus-firstboot/guide-test.sh` runs every tagged command block of it in the 3.1
> container setup plus the `varanus-firstboot` RPM (run line in its header): 101 pass, log
> `build-out/firstboot-tests/guide-test.log`. Switching back from Packman works (`removerepo`,
> `install --oldpackage --from repo-oss` the Packman packages, remove the 11 Packman-only ones,
> `rpm -e` the key). Details in tasks.md 3.6. The base container has no `awk`/`diff`.
> Done after that: `varanus-base` 0.8.1 Requires `(snapper-bash-completion if snapper)` (user OK,
> new Tumbleweed drift); drift with all local builds review=0. Not pushed (OBS would rebuild
> desktop-kde 0.5.0 before `varanus-firstboot` exists in `:Core`; the push is task 5.1).
> Drift runs: no Varanus solve works while xone has no 7.4 KMP (`varanus-gaming` needs it). Until
> then add `--local build-out/obs-kernel-7.3.10 --local build-out/obs-kmp-7.3.10`; the weekly CI
> run fails the same way.
> Done 2026-12-22 (forty-eighth session): 3.4 and 3.5. `firstboot/varanus-firstboot.spec` 0.1.0
> (noarch): polkit action (`auth_admin_keep` for active sessions, `no` otherwise), menu and
> `/etc/xdg/autostart` entries, `%check` runs `vf.pinned_keys()` on the shipped keys and
> `desktop-file-validate`. Requires `python3-PyQt6`/`python3-base` (primary Python's provides),
> `pkexec` by name (`run0-wrappers` also has `/usr/bin/pkexec`). rpmlint: only
> `polkit-untracked-privilege` (badness 10 < 999; openSUSE blocks filtering it). rpmlint-mini's
> validator needs glib in the build root, hence `BuildRequires: desktop-file-utils`. The window
> and root helper set `sys.dont_write_bytecode` (root would leave an unowned `__pycache__`).
> `tests/varanus-firstboot/install-test.sh` 27 pass (pkaction on a private system bus; the spec's
> `%check` from `rpmspec -P` fails with a key removed or an unpinned key added).
> `varanus-desktop-kde` 0.5.0 Requires it: build `tools/local-build desktop-kde -- --repository
> /work/build-out/branding`, install test 152 pass. Nothing pushed to OBS. No VM is running.
> Done 2026-12-22 (forty-seventh session): 3.3. Window `firstboot/varanus-firstboot` (PyQt6):
> codecs offer with mirror drop-down, NVIDIA license text with "I accept" checkbox, log pane,
> "Show at login" (`~/.config/varanus-firstboot.conf`), `--autostart` rules, failure and Secure
> Boot texts. License loader `vf.nvidia_license()` checks repomd.xml's signature against the pinned
> NVIDIA key and susedata's sha256 (live read: 5,723 chars). `ui-test.py` 21 pass (container with
> `python313-PyQt6`, run line in its header), `state-test.py` 33 pass, screenshots in
> `build-out/firstboot-tests/shots/`.
> Hardware checks wait until all other work is done (user, 2026-12-21): skip every "(hardware)" /
> "(user action)" boot item.
> (user action) Task 2.3: OK to push and run `vendor-keys.yml` by hand on GitHub. From 2026-12-31 the
> weekly check fails on Packman's key (expires 2027-03-31, 90-day window) until Packman extends it
> and `firstboot/vendor-repos/packman/keys/` gets the refreshed file: expected, by design.
> PyQt6's GPL-3.0-only license: accepted by the user (2026-12-22); 5.1's push still comes after group 4.
> Done 2026-12-22 (forty-fifth session): key files `firstboot/vendor-repos/{packman,nvidia}/`
> (matched the pins); `tools/vendor-keys-check` scans installer/ and firstboot/ folders (repo URL
> for vendors with no `.repo`; hints "refresh the key file" when the vendor's copy expires later),
> `tests/installer/vendor-keys-test.sh` 13 pass. Root helper `firstboot/root` + shared module
> `firstboot/varanus_firstboot.py` + `firstboot/codecs`: `tests/varanus-firstboot/root-test.sh`
> 42 pass (log `build-out/firstboot-tests/`), `state-test.py` 27 pass. Found: with Packman
> unreadable, `zypper in --from packman` installs Tumbleweed's build (exit 106), so the helper stops
> on a failed Packman refresh and checks vendors after; NVIDIA's EULA blocks `zypper -n`
> (docs/research/packman.md "Root helper", "NVIDIA's license"). No VM is running.
> Earlier in group 1: `rpmkey-packman` is useless (expired 2010 key), dropped; zypper's refresh
> renews the key by itself; `>= 0x1e00` GPU rule verified; window toolkit PyQt6 (user).
> Order agreed 2026-12-21:
> 1. First-boot helper (Packman / NVIDIA): shipped in `:Core` and archived 2026-12-23
>    (`openspec/changes/archive/2026-12-23-add-first-boot-helper/`).
> 2. Release package (os-release, GRUB titles still say "openSUSE Tumbleweed") and
>    `varanus-repos`: both decided 2026-12-23, change add-release-package proposed 2026-12-23.
> 3. QEMU boot test in CI → `:Release`; "Recommends drift" first CI run and the mirror-speed
>    drop-in (item 6); `:Optimized` (shelved 2026-12-26); Later items.
> Watch: xone 0.5.8 fails to compile on kernel 7.4 (user chose to wait, no patch). When a xone
> release or Factory has upstream's 4ec0b748, `tools/kmp-sync` brings it; then check the KMP
> on OBS and run `vm-boot-test.sh` with it.
> Done 2026-12-22 (forty-fourth session, earlier): proposed `add-first-boot-helper` (Qt 6 Python window +
> polkit root helper; Packman Essentials explicit switch list + OpenH264; NVIDIA via Tumbleweed's
> repo package + pinned key; browsers later). `tests/packman/test.sh` + docs/research/packman.md.
> Packman's key expires 2027-03-31. Nothing built yet. No VM is running.
> Done 2026-12-22 (forty-third session): kernel-cachyos 7.4.0-1 (new series, bumped by hand: the
> daily Action saw the 7.3.10 PR still open; commit bb3dd27, pushed). Refreshed 0005 from
> kernel-source 8eabb2d4346d, panic screen as Tumbleweed (`kmsg`, QR code built in with no URL).
> OBS published 7.4.0.1-1.1 and the NVIDIA and xpadneo KMPs; xone failed (above).
> `signing-check.sh` 0 fails; `vm-boot-test.sh` with NVIDIA + xpadneo passes with Secure Boot
> off and on (docs/research/kernel-cachyos.md "7.4.0-1 bump"). MOK enrollment docs: new
> `docs/user/secure-boot.md`, the first user guide. Claude's own commits (handoff) carry the
> Co-Authored-By trailer; `/commit-msg` headers don't (that skill's rule). No VM is running.
> Done 2026-12-21 (forty-second session): CachyOS's new signing key checked against Arch's
> keyring and added (user OK); kernel-cachyos 7.3.10-1 with BORE 7.0.4 and
> `CONFIG_DEFAULT_HOSTNAME="(none)"`, `prep-check.sh` PASS; `fix-dma-mapping-freeze.patch` in the
> NVIDIA KMP (user OK, drop it once Factory or NVIDIA has the fix); `tools/kmp-sync` asks for
> review on a new version while we carry a patch. OBS published 7.3.10.1-1.1 and all KMPs;
> signing check 0 fails; VM boot test with the KMPs passes with Secure Boot off and on
> (docs/research/kernel-cachyos.md "7.3.10-1 bump").
> Done 2026-12-21 (forty-first session): add-flat-boot-menu 3.1 to 5.1, change archived (5.2
> hardware "not yet"). `:Core` 0.2.8-1.1, ISO Build6.2 (`build-out/vm/varanus-iso/6.2/`): full
> install with Secure Boot on 190 pass, 0 fail. With the local 0.2.8 before that:
> Secure Boot on 184 pass, off 128 pass, 0 fail; GRUB shots checked by eye. New
> `tests/installer/recovery-boot-test.sh`: recovery boots with `single nomodeset`; root is
> locked, so no rescue shell, but Enter goes on to the login screen
> (docs/research/boot-default.md "Flat menu on installed systems"). Old VM disks and ISOs older
> than Build6.1 deleted from `build-out/vm/` (logs and shots kept). No VM is running.
> Done 2026-12-21 (fortieth session): OBS home repos measured at 21 to 27 MB/s (IPv4), so
> packages on the ISO moved to "Later" (docs/research/mirrors.md "Our OBS repos"); KIWI
> `config.sh` item closed (both units start by preset); decisions.md "GRUB menu" changed
> (recovery `nomodeset`, the post script writes the settings). add-flat-boot-menu 1.1 to 2.3:
> `grub2-common` ships `/etc/default/grub` as `%config(noreplace)`; `installer/grub-menu` +
> post script step 4b; `tests/installer/post-grub-test.sh` 25 pass; varanus-installer 0.2.8
> local build, rpmlint clean, `install-test.sh` 52 pass.
> Done 2026-12-20 (thirty-ninth session): add-iso-branding 3.2 to 4.2 (4.2 "not yet", user
> OK), change archived. varanus-installer 0.2.7 (gdm
> drop-in `50-varanus-splash.conf` clears tty1 and quits Plymouth before Agama's retain-splash
> quit; `/usr/lib/issue.d/05-varanus-cursor.issue` brings tty1's cursor back; install test 50
> pass), `:Core` 0.2.7-1.1; `:Images` r5 (`quiet` on the Install entry); ISO Build6.1
> (`build-out/vm/varanus-iso/6.1/`, 963,876,864 B). `vm-iso-look.sh` with Secure Boot on and
> off: 0 text frames from the splash to the kiosk (a text frame must now also be dark: the
> kiosk's faded first paint had 63 colors). After the splash: ~6 s black, ~9 s gnome-kiosk
> gray, then the installer; user accepted black and gray (spec reworded). Full install with
> Secure Boot on: 180 pass, 0 fail. Findings and tables: docs/research/installer.md "ISO boot
> look". Installed GRUB entries still say "openSUSE Tumbleweed" (os-release, "Release
> package"). `build-out/vm/varanus-iso/6.1/install-sb/` keeps that run's
> logs and screenshots (VM disks of all `agama-run*` runs deleted 2026-12-21).
> Done 2026-12-20 (thirty-seventh session): 3.1. `tools/push-images -n` clean (no drift),
> pushed `:Images` r4, OBS built Build5.1 by itself (`build-out/vm/varanus-iso/5.1/`, sha256
> OK, build.log, .packages). The build log rsyncs `themes/varanus`; the ISO has
> `boot/grub2/themes/varanus/theme.txt` and `/.signature`, no starfield; live initrd has
> `Theme=varanus`, the varanus theme and `two-step.so`. Size 963,352,576 B (Build4.1
> 947,380,224 B, +16 MB). Mirror refreshed (kernel-cachyos 7.3.8.1-1.9 and its KMPs).
> Done 2026-12-20 (thirty-fifth session): 6.3 (system-config and roadmap ticked), 5.5 accepted as
> "not yet" by the user, change archived and delta specs synced to the main specs.
> Done 2026-12-20 (thirty-fourth session): 5.4, 6.1, 6.2. Admin's picks (Breeze GRUB theme,
> spinner splash, Breeze SDDM via `/etc/sddm.conf.d/kde_settings.conf`) and users' picks
> (wallpaper, Breeze and None splash through the Splash Screen page) all stayed across
> `zypper dup` to release-5 rebuilds (obs-build `--release`: `tools/local-build branding --
> --release 5`; RPMs in `build-out/rel5/`, `-0` kept in `build-out/rel0/`) and a reboot. Extra
> VM checks for 6.1: wallpaper picker, GRUB scrolling with 23 entries, boot with no display,
> removing the GRUB branding (takes `varanus-base`, `-desktop-kde`, `-gaming` with it). Not
> covered: offline update screen, `grub2-bls`/systemd-boot in a VM. docs/research/branding.md
> "Admin's and user's choices across an update" and "More boot and look checks in the look
> VM"; docs/branding/README.md now describes the layers, re-render and the D3 choice.
> Look VM (stopped): overlay has users `wown1`, `wown2`, `grub2-theme-breeze`,
> `plymouth-theme-spinner` (still the Plymouth default), Breeze SDDM `kde_settings.conf`, no
> GRUB branding or meta-packages, `mirror-varanus-*` repos disabled: reset before reuse.
> Done 2026-12-20 (thirty-third session): 5.3. Tumbleweed got Agama 26, so no pin: Factory
> r48's kiwi packages ported (`agama-autoyast-schema` for `yast2-schema`, `brltty`, Orca,
> speech-dispatcher, ALSA), pushed (`:Images` r3), ISO Build4.1 built
> (`build-out/vm/varanus-iso/4.1/`). VM runs from the published repos: Secure Boot 178 pass,
> `SECUREBOOT=0` 122 pass, `ENCRYPT=1` 187 pass, every shot checked (docs/research/branding.md
> "VM tests from the published repos"). User choice: on an encrypted install GRUB asks for the
> password once (plain text, before its theme) and the splash doesn't ask; spec requirement now
> "Disk password at boot", `boot_check` types it at GRUB. How the initrd gets the key is
> unknown (crypttab `none`, no key file). Roadmap follow-up "Encrypted boot look".
> Done 2026-12-19 (thirty-second session): 5.2. All 14 `:Core` packages built and published:
> `varanus-branding` 0.1.0 (grub2-, plymouth-branding-varanus, `varanus-logos`,
> `varanus-wallpapers`), `varanus-base` 0.8.0, `varanus-desktop-kde` 0.4.0-3.1.
> Done 2026-12-19 (thirty-first session): 5.1. `tests/branding/vm-look-sizes.sh` at four sizes,
> 72 pass, 0 fail, every shot checked. GRUB menu now 760×332 px, 8 entries: OVMF gave GRUB
> 800×600 for a 2560×1080 screen and the old 840×380 menu didn't fit (design.md D4). The
> spinner check moved from the login frames to `look_spinner` (`ksplashqml --test`; waits up to
> 60 s for `plasma_waitforname org.kde.KSplash`, which hands a stale call to the first splash
> started after a login). `varanus-branding` rebuilt, install test 81 pass. Look VM stopped;
> final shots in `build-out/vm/look/sizes/`. docs/research/branding.md "Look VM at four screen
> sizes".
> Done 2026-12-19 (thirtieth session): `varanus-desktop-kde` 0.4.0 rebuilt with the About logo
> path; install test 150 checks pass. `tests/branding/vm-look-sizes.sh` (new harness for 5.1);
> `look_login` moved from `agama-vm-test.sh`'s `desktop_check` into `look-check.sh`. Found the
> Plasma splash drew no spinner in the VM (also in the 4.4 dry run): `layer.samples: 4` hides
> it when ksplashqml has no EGL; now `preferredRendererType: Shape.CurveRenderer`, checked in the
> VM with `ksplashqml --test`, rebuilt, install test 150 pass. `look_login` now fails when all
> Plasma splash frames have the same pixels. docs/research/branding.md "Look VM at four screen
> sizes".
> Done 2026-12-19 (twenty-ninth session): 4.4. `agama-vm-test.sh` sources `boot-check.sh`;
> `SCREEN=WxH` (VGA device with EDID, installed boots only, `W` suffix) and `ENCRYPT=1` (the
> profile's storage with LUKS2 on `/` in test.json, `W` suffix `-enc`); first boot through
> `boot_check`, the Secure Boot reboot through `reboot_installed boot2`, with `SECUREBOOT=0` one
> `reboot_installed` plus a login screen shot; `desktop_check` wants the `varanus` SDDM theme and
> counts Plasma splash frames; `look_branding` in `look-check.sh` (settings, launcher icon and
> SVG, lock and unlock, About shot); `look_vm.py panels` prints `icon:` lines. `boot_check` no
> longer presses Enter at GRUB (the saved entry can be in a submenu): the timeout boots. Dry run
> on the look VM at 1920×1080 passed but for the expected (no real LUKS, USB stub) and found the
> About page showing BeautyLine's Ubuntu logo: `kcm-about-distrorc` now names
> `/usr/share/icons/hicolor/256x256/apps/distributor-logo-varanus.png` (design.md D7,
> docs/research/branding.md "VM test dry run"). Look VM: user `wbrand`, `GRUB_TIMEOUT=8`.
> Done 2026-12-19 (twenty-seventh session): 4.2 and 4.3. `varanus-desktop-kde` 0.4.0: the SDDM
> theme, `kscreenlockerrc`, `kcm-about-distrorc` and `Splash.qml` are in `-look`, which Requires
> `varanus-wallpapers` and `varanus-logos`. User choice: the login theme lives in `-look` with its
> own `60-varanus-look.conf` (`Current=varanus`), after `-settings`' `50-varanus-theme.conf`
> (`Current=breeze`), so removing the look brings back Breeze, not SDDM's built-in theme (D6).
> User choice: the launcher mark keeps the bar's amber-to-magenta gradient. BuildRequires
> `plasma6-desktop` and `varanus-wallpapers` (`brp-25-symlink` needs link targets); build with
> `tools/local-build desktop-kde -- --repository /work/build-out/branding`. Install test 150
> checks pass (needs `build-out/branding`). Notes in docs/research/branding.md (end of "Package
> install test"). Follow-up, not in tasks: the theme has no `contents/previews/splash.png` for
> the Splash Screen KCM tile.
> Done 2026-12-19 (twenty-sixth session): 3.2 to 3.5 ticked, 4.1 and the SDDM preview.
> `tests/varanus-branding/install-test.sh` (81 checks; run command in docs/research/branding.md
> "Package install test"; no `--privileged`; needs an empty `/etc/fstab` or
> `regenerate-initrd-posttrans` skips dracut). User choice: both boot packages `Obsoletes`
> Tumbleweed's branding (Provides+Conflicts alone makes `zypper -n` stop on a prompt;
> decisions.md "Branding packages", D1). `varanus-base` 0.8.0 Requires `plymouth`,
> `plymouth-dracut`, `plymouth-branding-varanus`, `(grub2-branding-varanus if grub2-common)`
> (install test 143 checks; `-bls` doesn't pull the GRUB theme; drift `review=0 stale=0`,
> `plymouth-lang` in the baseline). User choice: the SDDM preview is rendered
> (`branding/art/sddm-preview.svg`, `sddm/preview.png`, D6). design.md D3 now says
> `plymouth-branding-varanus` Requires `google-noto-sans-fonts`. rpmlint filters carry reasons;
> `tools/check` still prints 3 warnings for the unversioned Obsoletes (on purpose).
> Done 2026-12-19 (twenty-fifth session): 3.3 and 3.4 code (above). User choice 2026-12-19:
> `activate-theme` also replaces a `GRUB_THEME` naming `grub2-branding-openSUSE`'s theme (D4,
> decisions.md "Branding packages", new boot-branding scenario). docs/research/branding.md
> "GRUB theme package (task 3.3)".
> Done 2026-12-19 (twenty-fourth session): 3.1. `branding/varanus-branding.spec` 0.1.0 (four
> subpackages, `%check` checks every image's size and that it is truecolor, `%fdupes`;
> `varanus-branding-rpmlintrc` filters `branding-supplements-missing`, no `branding-varanus`
> exists). `tools/local-build branding` writes `build-out/branding/`. The wallpapers RPM is 21 MB.
> User choice 2026-12-19: `keymap-render.png` (keyboard layout names at the password prompt,
> at offsets compiled into Plymouth) is copied at build time from `plymouth-theme-spinner`;
> the subpackage's License adds GPL-2.0-or-later and ships `COPYING.plymouth`. Read in Plymouth
> 4bd41a3 `ply-keymap-icon.c` (not tested): without it the keyboard icon and layout name aren't
> drawn and caps lock still shows.
> Done 2026-12-19 (twenty-third session): 2.4. `branding/art/render OUT` (bash, awk,
> `rsvg-convert` only; about 10 s, 123 files; layout and sizes in docs/research/branding.md
> "Render (task 2.4, 2026-12-19)"); `--compare OUT` writes the difference with the reference
> and the icon sheets (needs `cut-layers` first). New sources: `logo.svg`, `background.svg`,
> `icon.svg`, `plymouth/*.svg`, `grub/*.svg`. The GRUB wordmark is its own theme image
> (design.md D4). The tools image now has `rsvg-convert` and gawk. The user checked every
> preview 2026-12-19 (wallpapers, splash, GRUB mock, icons): accepted. Current outputs:
> `build-out/art-render/`, `build-out/art-cmp2/compare/`; Tumbleweed's spinner theme files in
> `build-out/spinner-ref/`.
> Gotcha: `rsvg-convert` loads an `<image>` only from the SVG's own folder or below (the
> render copies the layers into `OUT/.work/`). Rerun `branding/art/cut-layers` if `build-out/`
> is gone. Inkscape only through `branding/art/inkscape`. Preview small icons at true size or
> render them larger from the vector, never nearest-neighbor blown up. Don't raise
> Real-ESRGAN's tile size (`-t 1024` reset the GPU's Vulkan context).
> `build-out/vm/look/vars-sb.bin` is the Secure Boot (Microsoft keys) firmware store, keep it.
> Done 2026-12-18 (twentieth session): 2.2. `branding/art/cut-layers` writes `head.png`
> (1600×737) and `swoosh.png` (3840×2160), both committed; the logo is filled from its edges by
> `branding/art/fill-holes.py` (harmonic fill, numpy + Pillow on the host), the hexagon lines
> are wiped by a grayscale opening. Checked by eye at 100% in a 3840×2160 render; method,
> leftovers and hashes in docs/research/branding.md. The head's gaps are transparent (open
> strokes), so a full-color logo icon on light themes needs a navy plate (2.4/3.4).
> Done 2026-12-18 (nineteenth session): 1.6 (Plasma takes `[Wallpaper] Image=` from the global
> theme's defaults for desktop and lock screen; `[kscreenlockerrc]` there is ignored, startplasma
> copies a fixed list; `/usr/etc/xdg/kscreenlockerrc` works; D5 updated) and 1.7 (SDDM theme with
> relative links to Breeze's QML loads and is listed in the KCM; `theme.conf` needs `logo=`;
> D6 updated). docs/research/branding.md, `tests/branding/vm-wallpaper-defaults.sh`,
> `vm-sddm-theme.sh`.
> Done 2026-12-18 (eighteenth session): 1.4 (user: two-step,
> watermark sized for 1080p, both 4K cases accepted; boot-branding spec "Splash fits the screen"
> reworded to match), 2.1 (user OK: `branding/art/get-tools` fetches Real-ESRGAN v0.2.5.0 and the
> Exo 2 / Saira OFL fonts into `build-out/art-tools/` with pinned sha256 and builds the
> `varanus-art` image with Inkscape 1.4.4; `branding/art/inkscape` runs it; Exo 2 first choice,
> picked in 2.3), 1.5 (`tests/branding/vm-grub-theme.sh`: with Secure Boot on the signed GRUB
> refuses every `.pf2` font, only built-in Unifont Mono 16; user: Unifont always, no `.pf2`,
> `GRUB_GFXMODE` stays `auto`; GRUB needs truecolor PNGs; no 4K GOP mode in the VM). Found: no
> package provides `grub2` on an install (it is BIOS GRUB), so `varanus-base` uses
> `(grub2-branding-varanus if grub2-common)`; check `-bls` in 4.1. User asked about rEFInd:
> kept GRUB (no TW package, Secure Boot chain, no snapper boot entries); optional later only if
> the user asks. Earlier: 1.1 to 1.3 (seventeenth session, docs/research/branding.md); user
> choices: installed system only, wallpaper = splash image with the logo, boot splash = logo and
> spinner (plain navy), art `CC-BY-SA-4.0`; decisions "Branding art" and "Branding packages".
> Done 2026-12-18 (sixteenth session): `add-baloo-default` archived
> (`openspec/changes/archive/2026-12-18-add-baloo-default/`, 12 of 12), pushed; its two
> requirements are in `openspec/specs/desktop-kde/spec.md`. `varanus-desktop-kde` 0.3.0-1.1
> published in `:Core`. Full installs from the published repos: Secure Boot on 153 pass,
> 0 fail; `SECUREBOOT=0` 105 pass, 0 fail (`build-out/vm/baloo-3.3/`, `baloo-3.3-nosb/`;
> logs and shots, disks deleted 2026-12-21). Findings (docs/research/baloo.md): turning content indexing on
> only covers new or edited files until `balooctl6 purge` (accepted and documented); a 23-byte
> one-line text file is indexed garbled (upstream); `heroic-games-launcher` 2.22.4 can't be
> installed today (needs `libicui18n.so.78`). The test's wait for `agama install` now survives
> one ssh timeout. The `build-out/vm/fonts-4.2/` disks
> were deleted 2026-12-21 (shots kept).
> (user action) `add-fonts` task 4.3 is still "not yet": text on a real RGB LCD and an OLED
> screen, by eye (docs/research/fonts.md "Real screen").
> Done 2026-12-18 (fifteenth session): `add-fonts` archived
> (`openspec/changes/archive/2026-12-18-add-fonts/`, 12 of 12); its spec is now
> `openspec/specs/system-fonts/spec.md`.
> Done 2026-12-18 (fourteenth session): 4.2 to 5.3. 4.2: Konsole (Qt) and Brave grayscale with
> nothing set and RGB after the user picks it in Plasma's Fonts page; GTK3 forced to X11 gets
> Plasma's RGB default, kept (user, 2026-12-17); spec and design.md D3 updated. The 4.2 VM
> (`build-out/vm/fonts-4.2/`) had its disks deleted 2026-12-21.
> Done 2026-12-17 (thirteenth session): 4.1, `SECUREBOOT=0` run 101 pass, 0 fail, no boxes
> (`build-out/vm/fonts-4.1/`). Done 2026-12-17: 1.1 to 3.1, pushed in
> 140d157, `varanus-base` 0.7.0-1.1 and `varanus-settings` 0.8.0-1.1 published in `:Core`;
> results in docs/research/fonts.md. Findings: `varanus-base` brings fontconfig itself
> (pipewire -> ffmpeg -> libass), so `if fontconfig` is always true; kept (user, 2026-12-17),
> spec scenario now "Minimal install". `fonts-config` (the RGB default) comes only through
> `xorg-x11-fonts-core`. Side finding, out of scope: `zypper addlocale ja` pulls ibus, mozc,
> mlterm (381 packages); an Agama install in Japanese not yet checked.
> Branding (2026-12-18): reference images in `docs/branding/`: `concept-2026-12.png` (sheet)
> and `splash-2026-12.webp` (16:9 splash). Both are AI-generated (user, 2026-12-18), so they
> stay reference only; shipped assets are cut from them and rebuilt in layers for 4K, labeled
> `CC-BY-SA-4.0` (decisions.md "Branding art", user 2026-12-18). Text checked: no "openSUSE".
> The traced SVGs and the duplicate sheet WebP were dropped (user). Next: /opsx:propose the
> branding change.
> Done 2026-12-17 (tenth session): `add-brave` archived
> (`openspec/changes/archive/2026-12-17-add-brave/`, 36 of 36); its specs are now
> `openspec/specs/web-browser/spec.md` and `vendor-repos/spec.md`.
> 1) (user action) 5.3 marked "not yet" (user, 2026-12-17): Brave on a real GPU (starts, plays a
> video, starts after a reboot, no shader cache crash); docs/research/brave.md "Real GPU (task
> 5.3)". Spec scenarios still "not yet": network set up only inside the installer, a user-picked
> default browser, a real new Brave release.
> 2) Not fixed from the 3.9 review (minor, each needs a new `varanus-installer`): if the key
> import or repo add fails, the notice still names only `sudo zypper install brave-browser`;
> `pattern-icon() = brave-browser` may not be in Agama's icon set; the source RPM lacks
> `vendor-repos/` (accepted). Agama's required-space figure leaves Brave out (about 480 MB low);
> empty "Desktops" card (Agama 25). Fonts: example.org in Brave shows boxes for Arabic and CJK
> (for the fontconfig change). Open: which program re-activates the portal at logout
> (`busctl monitor`).
> Done 2026-12-17 (ninth session): 5.1, 5.2, 5.4, 6.1, 6.3, committed. `patterns-varanus` created
> on OBS (webhook had already synced installer 0.2.6-5.1 and base 0.6.5-2.1), workflow step added;
> drift review=0 stale=0; ISO Build15.3 (`build-out/vm/varanus-iso/15.3/`) VM tests from the
> published repos: Secure Boot 131 pass, `SECUREBOOT=0` 94, `BRAVE=unreachable` 135, 0 fail (MOK
> then Brave notice both answered). `vendor-post-test.sh` 40 pass (Brave's own commands, dup from
> an older Brave, unpinned key). Details: docs/research/brave.md.
> Done 2026-12-17 (eighth session): tasks 4.2 and 4.3, nothing pushed to OBS. 4.2: Secure Boot
> run 127 pass, 0 fail, `SECUREBOOT=0` run 90 pass, 0 fail. The first Secure Boot run's core
> dumps (`xdg-desktop-portal-kde`, `ksecretd`) are a Plasma logout race: a Qt service
> D-Bus-activated after KWin has stopped finds no display and aborts. It came back in the rerun
> (boot1), so `desktop_check` now lists such dumps as a NOTE and fails on any other. KWallet
> stays off with Brave: every on-demand `kwalletd6`/`ksecretd` start exits 255 (vendor
> `kwalletrc`). 4.3: Plasma Integration 2.2.1 installed from the Chrome Web Store works with no
> setup; a playing video shows in Plasma's Media Player and pausing there pauses Brave. Details
> in docs/research/brave.md "Dock, links and logout" and "Plasma Integration and media
> controls"; screenshots in `build-out/vm/brave-4.3/shots/`. Open: which program re-activates
> the portal at logout (needs `busctl monitor`).
> Done 2026-12-17 (seventh session): tasks 4.1, 4.1b, 4.1c (107, 105, 110 pass, 0 fail;
> docs/research/brave.md "Full VM installs"). Settled: `zypper --root /mnt` on the live ISO sees
> the target's repos, Agama's lock doesn't block step 6a, no `brave-keyring` process is left.
> Agama shows questions one at a time, oldest first: the MOK notice, then Brave's. Mirrors: the
> user turned IPv6 off on the host; U.S. mirrors went from 0.4 to about 3.5
> MB/s a connection (docs/research/mirrors.md, `tests/mirrors/speed-test.sh`); VM installs
> through MirrorCache take 13 to 23 min, so the tests no longer use `TW_MIRROR`.
> In progress: tasks 3.7, 3.8, 3.9 and 5.5 done 2026-12-17 (sixth session), not pushed to OBS.
> 3.7: `tools/vendor-keys-check` and `vendor-keys.yml` (weekly, keeps one "Vendor keys" issue);
> `tests/installer/vendor-keys-test.sh` 7 pass. 5.5: pushed, manual run 50049903395 passed.
> 3.8: decisions.md "Brave install" rewritten, new "Vendor repos", changed notes in "Browser",
> "Patterns and recommends", "Installer"; rules fixed. 3.9: review plus a container run of the
> real post script found four step 6a bugs, all fixed in `varanus-installer` 0.2.6: repo added
> with autorefresh off (now `addrepo -f`), `--no-recommends` before `install` (zypper exit 2),
> `rpm --whatprovides "pattern() = x"` never matches (now a `pattern()` provider list), and the
> not-picked cleanup removed 1 of 3 keys. New `tests/installer/vendor-post-test.sh` (privileged
> container, three modes) 23 pass; install test 44 pass; docs/research/brave.md "Post script in
> a container". Local RPMs in `build-out/installer`, `base`, `patterns` are current.
> In progress: tasks 2.8, 2.9, 3.6, 2.10 done 2026-12-17 (fifth session), not pushed to OBS.
> 2.8: profile has 3 Varanus repos; marker has no Requires, description names `sudo zypper
> install brave-browser`. 2.9: `varanus-post.sh` step 6a (picked vendor: `rpm --root /mnt
> --import` keys, copy `.repo`, `zypper --root /mnt -n --no-recommends install`, judged by `rpm
> -q`; unpicked: remove any repo/key found), 6b (one background Agama notice,
> `varanusVendorNotice`, log `/var/log/varanus-vendor-notice.log`), 6c (pattern removal);
> `Requires: rpm, zypper`. 3.6: `installer/vendor-repos/brave-browser/` (Brave's `.repo`
> byte-identical, 3 keys one per file named by fingerprint, `fingerprints`, `pattern`,
> `packages`); `%check` fails on key/pin mismatch (checked with a copy missing one key).
> `tools/local-build` now packs subfolders as `DIR.obscpio` as obs-scm-bridge does (read in
> obs-scm-bridge 0.8.1 `cpio_directories` and obs-build's `build`; on OBS not yet seen: 5.1).
> 2.10: drift tool adds vendor repos of preselected patterns from the folders (`VENDORS` env,
> `/vendor` mount); `--local build-out/patterns --local build-out/base` on 20261215: review=0
> stale=0, `brave-browser` from `@brave-browser`.
> In progress: tasks 2.7 and 3.4 done 2026-12-16 (fourth session). 2.7: `tools/recommends-drift`
> solves the preselected `user_patterns` too and takes `--local DIR` (local builds as a plaindir
> repo, priority 80); `--local build-out/patterns --local build-out/base` on 20261215: review=0
> stale=0, `pattern:varanus_brave` made from the plain RPM. The weekly CI drift run will fail
> until `patterns-varanus` is published in `:Core` (task 5.1): push both together. 3.4:
> base `%description` names desktop-file-utils, `load-profile` comment on `extraRepositories`,
> the agama-autoinstall CPU drop-in is a symlink (rpmlint clean; installer test 32 pass).
> 3.5 results so far: docs/research/installer-app-selection.md "Task 3.5"; screenshots and the
> VM's files in `build-out/vm/keys-exp/` (VM stopped; helpers were in the session scratchpad,
> boot steps as in `tests/installer/agama-vm-test.sh`, kiosk clicks need a hot-plugged
> `qemu-xhci` + `usb-tablet` and QMP `input-send-event` as `build-out/vm/look/env.sh` `click`).
> 3) Later: candidates for `add-app-selection` repos (user picks 2026-12-16): `games`,
> `games:tools`, `Emulators:Wine`, `M17N:fonts`, and the OpenH264 packages from the repo
> already enabled (docs/research/installer-app-selection.md). LibreWolf's URL (`repo.` vs
> `rpm.librewolf.net`) still open. Vivaldi and Chrome are out. Proton: already covered
> (ProtonPlus in `varanus-gaming`, decisions.md "Gaming package set").
> Gotcha: en.opensuse.org page fetches get 403; the MediaWiki API works
> (`api.php?action=parse&page=PAGE&prop=wikitext&format=json&formatversion=2`).
> The look VM may be running; its overlay has Brave and user `br`: stop it and reset it first.
> In progress: tasks 2.5 and 2.6 done 2026-12-16 (third session): `patterns/`, new package
> `patterns-varanus` 0.1.0 with `patterns-varanus-brave` (local build rpmlint clean; meta
> `obs/packages/patterns-varanus.meta.xml` not yet applied, no workflow step yet);
> `installer/varanus.yaml` offers `varanus_brave` in `user_patterns` and no longer lists
> `brave-browser`; `varanus-post.sh` step 6 removes `patterns-varanus-*` (their apps taken out of
> `AutoInstalled` first) and, with Brave unchecked, Brave's repo, caches and keys; install test
> 32 pass. Tasks 1.4 and 2.1 to 3.3 done 2026-12-16, not yet pushed to OBS: decisions.md
> "Brave install" and "GLib app index", rule in `.claude/rules/rpm-packaging.md`;
> `varanus-installer` 0.2.6 (Brave's repo with `$basearch` URL and 3 fingerprints, `brave-browser`
> first in the product's mandatory packages, now a pattern); `varanus-base` 0.6.5 (`desktop-file-utils if
> libgio-2_0-0`, and `libboost_thread1_92_0` -> `1_93_0`, a Tumbleweed rename the drift run found;
> base test 47 pass); `tools/recommends-drift` fails on any Brave-repo package but
> `brave-browser`/`brave-keyring`/`brave-origin` (stricter list checked to fail); drift on 20261215
> with 0.6.5's Requires as stand-ins: review=0 stale=0. Desktop test 126 pass with the native
> messaging and Brave removal checks (`build-out/install-test-desktop-kde-brave-3.3.log`).
> `build-out/secureboot` had a stale 0.3.1 RPM (the abandoned 2026-12-12 trigger try,
> installer.md); rebuilt 0.3.0 from git.
> Done 2026-12-16: tasks 1.2 and 1.3, plan updated (docs/research/brave.md). Brave reads Chrome's
> `/etc/opt/chrome/native-messaging-hosts`, where Plasma's package already ships its host file:
> nothing to ship (D5). Plasma's opener picks Brave with nothing set (D4). New gap found: with
> Recommends off `desktop-file-utils` is missing, so no `mimeinfo.cache` and `gio open` (GTK
> apps) opens nothing; fix is D7, in `varanus-base`. Tests: `tests/brave/native-messaging-test.sh`,
> `links-in-vm.sh`. The look VM is powered on or may be off: its overlay has Brave and user `br`;
> reset it before other use.
> Done 2026-12-16: `add-brave` proposed after the user gave Brave's own openSUSE commands
> (`zypper addrepo .../brave-browser.repo`, `zypper install brave-browser`) as the method; the
> installed repo must match that file. Task 1.1: `tests/brave/install-test.sh` 31 pass
> (docs/research/brave.md): works with Recommends off; a non-interactive first refresh refuses
> Brave's key, so the image profile must pin its fingerprints (design.md D3).
> Done 2026-12-16: the look shipped and `add-kde-look` is archived
> (`openspec/changes/archive/2026-12-16-add-kde-look/`, 28 of 28 tasks); its spec is now
> `openspec/specs/desktop-kde-look/spec.md`. 6.3: `varanus-base` 0.6.4 built in `:Core`, then
> `tools/recommends-drift` on snapshot 20261214 gave review=0 stale=0. 6.2 (hardware) marked
> "not yet" (user): GPU load in the pill, blur, hybrid-laptop GPU sleep (desktop-look.md "Ship").
> Done 2026-12-16: task 6.1. Klassy, Panel Colorizer, BeautyLine and the panel theme published in
> `:Core` (metas applied, workflow steps added), `varanus-desktop-kde` 0.2.0-2.1 published from
> 8dc258e; a VM install from the published repos only passes 100 checks, 0 fail (desktop-look.md
> "VM test of the look"). VM installs are slow (98 min) because MirrorCache picks slow mirrors:
> was worked around with `TW_MIRROR=`; not needed since 2026-12-17 (item 6, docs/research/mirrors.md).
> Done 2026-12-15: task 5.4. Full VM reruns of 5.1 with the extended `look-check.sh` and the
> 0.2.0 RPMs: Secure Boot on (both kernels) 101 pass, `SECUREBOOT=0` 74 pass, 0 fail
> (desktop-look.md "VM test of the look"). A test bug in the pin check (pill output reused its
> variable) was found and fixed on the way.
> Done 2026-12-15: the "Remove Klassy" rerun of 5.4 (desktop-look.md "Scenarios by hand"):
> removes only `klassy` and the meta-package, Breeze title bars and style, the rest of the look
> stays. The look VM's overlay now has Klassy removed and a user `rk`: reset it before using it.
> Done 2026-12-15: task 3.3 (`contrast-test.py` checks `Varanus.colorscheme` too, 17 pairs,
> lowest 4.83:1). 5.4's empty pills (user decisions, design.md D4, desktop-look.md "Empty
> pills"): the input method widget is left out of the layout (always idle on Varanus, Plasma
> gives an idle one a 32 px cell; fcitx5 shows its own tray icon, checked in the VM); the empty
> open-apps pill stays (Plasma keeps 18 px, Panel Colorizer can't hide it). `look-check.sh` now
> checks the full top-bar order, the open apps without pins, the plain desktop, five pills at
> the top edge (`look_vm.py pills`), the clock pill within 3 px of center (measures 2 to 2.5 px
> left) and Konsole's Varanus profile; not yet run in a full VM test.
> Done 2026-12-15: clock centered (5.4 first part; design.md D4, desktop-look.md "Pills": negative
> margins on the expanding spacers through Panel Colorizer overrides, 1 px off with 1 or 3 apps,
> 2 px for a Japanese user). 4.5: Klassy is required by `varanus-desktop-kde`, not the look;
> `BuildRequires: hicolor-icon-theme` and an rpmlint filter. 4.6: install test, 119 PASS in a
> container (`build-out/install-test-4.6.log`).
> Look VM, `build-out/vm/look/` (powered off): `disk.qcow2` is an overlay on `base.qcow2`, a copy of
> the 2026-12-15 `SECUREBOOT=0` install (kernel-cachyos, the five local packages, user gamer).
> The overlay has test users and hand-installed files; reset it before 5.4's reruns:
> `qemu-img create -f qcow2 -b "$PWD/build-out/vm/look/base.qcow2" -F qcow2
> build-out/vm/look/disk.qcow2`. Never back it with an `agama-run*` disk. Source `env.sh` and
> `login.sh` there (`up`, `wait_ssh`, `loginas USER`, `state USER`, `png NAME`). `variant.sh NAME
> X X` installs the repo's layout script, logs in a new user NAME, and crops the bar to
> `shots/NAME-bar.png`. Gotchas: HMP `mouse_move` doesn't move KWin's pointer (`up` adds a USB
> tablet; `click X Y` uses QMP); the dock needs about one second of sliding along the bottom edge;
> Qt 6's `qml` tool on the host is `/usr/lib/qt6/bin/qml` and needs `QT_FORCE_STDERR_LOGGING=1`.
> Read the tasks, design and note, not upstream sources in full. ISO Build15.2 passes the VM test
> with Secure Boot on and off.
> (user action) On hardware: Wi-Fi passwords with KWallet off (docs/research/kwallet.md).
> ISO rebuilds: after a varanus-installer update, request it (`tools/tw osc rebuild
> home:johnny_swingdice:Varanus:Images agama-installer:Varanus_KDE x86_64_v3 x86_64`, OBS
> write; OBS doesn't rebuild it alone). A `tools/push-images` commit starts one by itself.
> Gotcha: the Bash hook blocks command text with `zypper`/`osc`, even inside `$(...)` or
> heredocs: put such loops in a script file.
0. Desktop: `varanus-desktop-kde` shipped 2026-12-14. Brave shipped 2026-12-17. The Baloo
   default, fonts (decided 2026-12-17, decisions.md "Fonts": in `varanus-base` and
   `varanus-settings`, not the KDE package) and branding each come in a later change.
   Desktop look (decided 2026-12-14 after an explore session; decisions.md "Desktop look",
   evidence in docs/research/desktop-look.md): spec `openspec/specs/desktop-kde-look/spec.md`
   (change `add-kde-look`, proposed 2026-12-14, shipped and archived 2026-12-16 with
   `varanus-desktop-kde` 0.2.0; hardware checks, task 6.2, still open). Klassy (style and title bars), Varanus palette, Sweet Ambar Blue panel
   theme recolored, Panel Colorizer pills on top, plain Plasma bottom dock, BeautyLine icons,
   KWin's own blur; Kvantum, Darkly and Better Blur out. Four new packages (Klassy, Panel
   Colorizer, Sweet theme, BeautyLine) plus a `Varanus` global theme. Helium's license is
   fine (CC BY-SA 4.0). Plasma 6.8 behavior of each part: checked in a VM 2026-12-14.
   Login screen, splash, wallpaper and the installed system's GRUB theme came with the
   branding change (`add-branding`, published 2026-12-19); the ISO's boot menu and splash with
   `add-iso-branding` (ISO Build6.1, 2026-12-20). Later, through an OpenSpec change: `osc release`
   to a `:Release` flow. Packages on the ISO: not needed for speed now (2026-12-21, "Later"). Spec gaps marked
   "Verified by: not yet": kernel-default sorting above kernel-cachyos, a user zypp override,
   Plasma notification on hardware.
1. Name: "Varanus OS" (decisions.md "Name", 2026-12-13). Rename: docs, Claude config and
   `TRADEMARKS.md`, `LICENSE` copyright lines and `obs/*.meta.xml` done 2026-12-13 (meta pushed to OBS
   2026-12-13); package text at each package's next version bump. Done for the installer:
   varanus-installer 0.2.4 and the kiwi file, ISO Build15.1 (`build-out/vm/varanus-iso/new/`):
   CPU refusal 0 fail, SB-on install 40/0, header "Varanus OS". Left: the other packages'
   text at their next bump (`grep -rn 'Varanus Linux'` lists them). Keep the `varanus` prefix and
   the GitHub repo name. (user action) Trademark: unregistered use by VARANUS LLC and a
   "Varanus" gaming mouse (GamKoo/XG) still to check; then a clearance opinion (USPTO Law
   School Clinic program or an attorney) and an intent-to-use filing for "Varanus OS" in
   Apeirux Studio LLC's name. USPTO searches (2026-12-12, Classes 9/42, `*VARANUS*` in all
   classes) found no live VARANUS mark; reg. 5458992 was cancelled 2024-11-15.
   Branding concept (logo, Plymouth splash mock) saved 2026-12-17 as reference only:
   `docs/branding/concept-2026-12.png`; palette, contrast, splash requirements and what must
   happen before any asset ships (SVG redraw, small mark, artwork origin/license) are in
   `docs/branding/README.md`.
2. btrfsmaintenance leftovers, need hardware:
   whether missed monthly balance/scrub fire right at boot (Persistent catch-up), and
   whether scrub hurts game I/O on NVMe (`none` scheduler ignores the idle class). `:Optimized`
   flags decided 2026-12-26: shelved (decisions.md "`:Optimized`").
3. KMP leftovers, waiting on outside events: the next push touching `nvidia/` should make a
   new varanus-nvidia revision in `:Kernel` (`tools/tw osc api
   /source/home:johnny_swingdice:Varanus:Kernel/varanus-nvidia/_history`; re-read, OBS reads
   were stale twice); the daily "KMP sync" commit/PR path first runs on a real Factory update.
4. (user action, any time) Boot kernel-cachyos 7.3.8.1-1.1 on hardware, with and without
   Secure Boot, and check `vulkaninfo --summary` shows the hardware driver, not lavapipe.
   On an NVIDIA GPU also install `varanus-nvidia` (needs NVIDIA's repo) and check `nvidia`
   loads. Upstream pesign issue #92 is still open (2026-12-09).
5. kernel-cachyos host name: fixed in 7.3.10-1 (`CONFIG_DEFAULT_HOSTNAME="(none)"`, as
   kernel-default; it was `cachyos`; the published RPM's config has it). Still to check in a VM:
   with no `/etc/hostname` (also not in the initrd: dracut copies it) both kernels give the
   same name. The release package can then set `DEFAULT_HOSTNAME=` in os-release
   for both (not tested yet).
6. Download speed: done 2026-12-26 (user's choice; decisions.md "Mirror choice"): Varanus ships
   no mirror or speed setting. A `download.min_download_speed` drop-in moves zypper only among
   MirrorCache's few nearby mirrors and fails the update when all are slower; no zypp.conf key
   prefers IPv4; `cdn.opensuse.org` caches only metadata (docs/research/mirrors.md, test
   `tests/mirrors/slow-mirror-test.sh`). VM tests run without `TW_MIRROR`.

## Phase 0: Setup
- [x] Local repo + layout; GitHub repo `Apeirux-Studio/Varanus-Linux` (moved from `Nwyfre/Varanus-Linux` on 2026-12-25; origin uses HTTPS + repo-local `gh` credential helper)
- [x] License: MIT + SPDX exceptions + TRADEMARKS.md
- [x] `/handoff` project skill
- [x] First commit + push
- [x] `gh` token has the `workflow` scope (pushes touching `.github/workflows/` work)
- [x] Claude workflow: lean CLAUDE.md, path-scoped rules, skills (/osc /new-package
      /experiment /tw-pkg /decide /check /handoff), guard + lint hooks, package-reviewer agent
- [x] Tools container `tools/tw` (osc, obs-build, linters); `tools/check`, `tools/local-build`
      (verified with the `tests/local-build` smoke spec), `tools/tw-pkg`; git pre-commit hook
- [x] OBS User Guide distilled into `.claude/skills/osc/obs-reference.md`
- [x] openSUSE account (user)
- [x] osc login as `johnny_swingdice`; `osc build` from `tools/tw` verified with the smoke spec
- [x] Decide GitHub → OBS source delivery: per-package scmsync + `.obs/workflows.yml`
- [x] (user action, done 2026-12-04; OBS token id 13358) GitHub fine-grained token (Contents: read, Commit statuses: read+write),
      then `osc token --create --operation workflow --scm-token …` in your own terminal,
      then a GitHub webhook to `https://build.opensuse.org/trigger/workflow?id=<id>`
      (Pull requests + Pushes). See `.claude/skills/osc/obs-reference.md`
- [x] `.obs/workflows.yml`: push to main re-syncs scmsync packages via `trigger_services`
      (verified 2026-12-04 with varanus-settings 0.2.0)
- [x] OBS project skeleton: `home:johnny_swingdice:Varanus` (container) + `:Core`
      (`x86_64_v3` repo, v3 Optflags in `obs/core.prjconf`), applied and verified 2026-12-03
- [x] GitHub repo public (2026-12-03), so OBS can clone it
- [ ] (user action, optional) Persist osc trust for `openSUSE:Tumbleweed`: run one
      `osc build` in your own terminal and pick `1` at the trust prompt (see /osc skill)

## Phase 1: kernel-cachyos
- [x] Research upstream layout + Tumbleweed integration; decisions.md "Kernel" (sources:
      CachyOS release tarball; compiler: GCC) (2026-12-05; docs/research/kernel-cachyos.md)
- [x] KMP macros work with a standalone `cachyos` flavor (`tests/kernel-cachyos/kmp-flavor.sh`,
      2026-12-05); spec requirements in docs/research/kernel-cachyos.md
- [x] OBS probe (`tests/obs-probe/`): server-side `#!RemoteAsset` fetch + `.asc` check of the
      270 MB tarball, and module signing with the project cert (2026-12-05; `:Probe` deleted)
- [x] Decide how MOK enrollment works when root is locked (`--root-pw` fails: `%post` exits
      255, nothing queued): installer + `varanus-secureboot` helper (decisions.md
      "kernel-cachyos MOK enrollment", 2026-12-07). `mokutil` comes from
      `patterns-base-bootloader` (Requires)
- [x] `varanus-secureboot` package (`secureboot/`, `:Core`, required by `varanus-base`
      0.3.0): sudo helper, root boot check + file trigger, user notification. VM tests
      pass with root locked and with a root password (2026-12-07; docs/research/secureboot.md)
- [x] `varanus-secureboot` 0.1.0 and `varanus-base` 0.3.0 build and publish on `:Core` (2026-12-07)
- [ ] Notification in a real Plasma session (hardware test)
- [x] Decide the boot-entry safety net: kernel-cachyos default, then the user's last pick,
      kernel-default until the cert is enrolled (decisions.md "Default boot kernel",
      2026-12-07; GRUB `fallback` tested and rejected, docs/research/boot-default.md)
- [x] Default-boot-kernel unit in `varanus-secureboot` 0.2.0: at boot and after kernel
      installs/removals, `update-bootloader --default`; VM test passes (SB unenrolled →
      kernel-default, enrolled → cachyos, manual pick sticks, other flavor reinstalled keeps
      the default; 2026-12-07, docs/research/boot-default.md)
- [x] `varanus-secureboot` 0.2.0 built and published on `:Core` (download mirror, 2026-12-07)
- [x] `varanus-secureboot` 0.2.1: default-boot-kernel unit handles the flat GRUB menu
      (decisions.md "GRUB menu"); VM test passes with `LAYOUT=flat` and `LAYOUT=submenu`
      (2026-12-07). Built and published on `:Core` (0.2.1-1.1, 8522cc9)
- [x] Same-flavor kernel update moves the default to the new kernel: VM test with
      kernel-default 7.3.5 → 7.3.7, both GRUB layouts (2026-12-08;
      `tests/boot-default/vm-update-test.sh`, docs/research/boot-default.md)
- [x] Snapshot boots: `varanus-secureboot` 0.2.2 skips a snapshot booted from GRUB's snapshot
      menu, and a kernel booted after `snapper rollback` isn't a pick. VM test passes in both
      layouts; 0.2.1 fails it (2026-12-08; `tests/boot-default/vm-snapshot-test.sh`,
      docs/research/boot-default.md). Built and published on `:Core` (0.2.2-1.1, 3d5db54)
- [x] Default boot kernel on systemd-boot and grub2-bls: `varanus-secureboot` 0.3.0 reads and
      sets entries through sdbootutil. VM test passes on both images; 0.2.2 fails it
      (2026-12-08; `tests/boot-default/vm-bls-test.sh`, docs/research/boot-default.md).
      Built and published on `:Core` (0.3.0-1.1, 93b156f)
- [x] Default boot kernel with Secure Boot on systemd-boot and grub2-bls: VM test passes on
      both, no package change (2026-12-08; `tests/boot-default/vm-bls-sb-test.sh`,
      docs/research/boot-default.md)
- [x] Spec from the CachyOS release tarball + config (GCC, `GENERIC_V3`) with a Varanus
      overlay (`kernel-cachyos/config.varanus`, enforced by `apply-config.sh`), SUSE
      scriptlets, `multiversion(kernel)`, devel tree for KMPs. Local build + install/KMP
      test pass (2026-12-05; `tests/kernel-cachyos/install-test.sh`)
- [x] `:Kernel` OBS project applied; kernel-cachyos builds there (about 93 min), and pushes
      re-sync it (2026-12-06). No prjconf needed so far
- [x] When KMPs or images path to `:Kernel`, `kmod(zram.ko)`/`kernel-uname-r` have two
      providers (Factory's prjconf already `Prefer:`s for this): add a `Prefer:`. Checked
      2026-12-26: OBS `_buildinfo` of xone, xpadneo, nvidia-open-driver-G07-signed (`:Kernel`)
      and `agama-installer:Varanus_KDE` (`:Images`, paths `:Release`) has no choice error (the
      ISO takes kernel-default), so none is needed. Add one if a build turns unresolvable
- [x] `_constraints` for large build workers (35 GB disk, 4 GB RAM, as kernel-default)
- [x] Secure Boot signing via pesign-obs-integration verified on OBS: all modules signed +
      `.ko.zst`, vmlinuz verifies against `/etc/uefi/certs/75B9F6A1.crt` (2026-12-06;
      `tests/kernel-cachyos/signing-check.sh`)
- [x] VM boot test (QEMU/OVMF, GRUB2 + shim), plain and Secure Boot with MOK enrollment
      driven through MokManager: `tests/kernel-cachyos/vm-boot-test.sh` (2026-12-06). Found
      enforcing LoadPin blocking root-fs modules; fixed in `config.varanus`
- [x] Lockdown `integrity` under Secure Boot, `none` without, as kernel-default: SUSE
      patches 0003-0007 (decisions.md "kernel-cachyos lockdown"). `7.3.7.2-3.1` passes both
      VM test modes with no extra cmdline (2026-12-06)
- [x] BORE scheduler (decisions.md "kernel-cachyos scheduler", 2026-12-07): `7.3.7.2-4.1`
      builds on OBS and passes both VM test modes with `kernel.sched_bore = 1`
- [ ] Boot test on hardware; sdboot / grub2-bls images
- [x] MOK enrollment docs: docs/user/secure-boot.md (2026-12-22)
- [x] Firmware on Varanus: `varanus-base` 0.4.0 Requires the desktop firmware set,
      `sof-firmware` and CPU microcode (decisions.md "Firmware"; docs/research/firmware.md).
      Local build + `tests/varanus-base/install-test.sh` pass (2026-12-07)
- [x] `varanus-base` 0.4.0 built and published on `:Core` (0.4.0-1.1, 8dab289; 2026-12-08)
- [x] GitHub Action: poll linux-cachyos-bore + `CachyOS/linux` releases → update spec and the
      BORE patch (checked against linux-cachyos-bore's `b2sums`) → push → OBS builds
      (`.github/workflows/kernel-bump.yml`, `tools/kernel-bump`, `tests/kernel-cachyos/prep-check.sh`;
      decisions.md "kernel-cachyos bumps"; local runs 2026-12-09, docs/research/kernel-cachyos.md)
  - [x] First run on GitHub (workflow_dispatch): run 48351407509 bumped to cachyos-7.3.8-1,
        passed the %prep check and pushed d7c73cc to main; the OBS webhook got 200 (2026-12-09).
        Run 48350845769 before it failed on a non-fast-forward push (main moved after checkout);
        the commit step now runs `git pull --rebase origin main` before pushing
  - [x] OBS built and published kernel-cachyos 7.3.8.1-1.1 from d7c73cc (r7, 2026-12-09)
  - [x] (user action) Settings → Actions → General: "Allow GitHub Actions to create and
        approve pull requests", needed for the pull-request path (2026-12-09)
- [ ] KMPs for kernel-cachyos (decisions.md "KMPs for kernel-cachyos"), each a KMP-only copy
      of the Factory spec in `:Kernel`, built locally, then on OBS:
  - [x] `xpadneo/` → xpadneo-kmp-cachyos 0.10.5 (local build + install test pass, OBS build signed 2026-12-09)
  - [x] `xone/` → xone-kmp-cachyos 0.5.8, signed, unlike Factory's (local build + install test pass, OBS build signed 2026-12-09)
  - [x] `nvidia-open-driver-G07-signed/` → non-CUDA KMP 620.85.02 (local build + install test
        with NVIDIA's userspace pass, OBS build signed 2026-12-09)
  - [x] Verify `#!RemoteAsset` works with GitHub archive URLs (all three, 2026-12-09)
  - [x] `Prefer:` for `kmod(zram.ko)`/`kernel-uname-r` in `:Kernel`: not needed, the three KMP builds resolved (2026-12-09)
  - [x] Install test: each KMP with its userspace, ksym() Requires resolve, vermagic
        matches (2026-12-09, container)
  - [x] Modules load on kernel-cachyos (VM, OBS-signed RPMs, with and without Secure Boot;
        2026-12-10, docs/research/kmp.md "Module loading in a VM")
  - [x] Daily Action: sync Version, sources and patches from Factory (`.github/workflows/kmp-sync.yml`,
        `tools/kmp-sync`; first run by hand 2026-12-10, `changed=0`)
  - [x] Decide which package Requires each KMP (decisions.md "KMP install", 2026-12-10)
  - [x] `nvidia/` → varanus-nvidia 0.1.0, noarch meta in `:Kernel`: local build rpmlint clean;
        `tests/varanus-nvidia/install-test.sh` passes in 3 orders (`together`,
        `kernel-first`, `both-kernels`: our KMP at the userspace's version, no
        `-kmp-default`) (2026-12-10). Built on OBS `:Kernel` (0.1.0-1.1, rpmlint 0 errors/0
        warnings, 2026-12-10).
- [x] kernel-cachyos provides `kmod(ntsync.ko)` and `kmod(zram.ko)` (local build 2026-12-05)
- [x] kernel-cachyos: `CONFIG_ZSWAP_DEFAULT_ON` unset (overlay, enforced)

## Phase 2: Core
- [x] varanus-settings 0.1.0: zypp onlyRequires, sysctl, HDD bfq, ntsync (built with
      `osc build` against `:Core`; `tests/varanus-settings/install-test.sh` passes).
      On OBS `:Core` via scmsync, built there 2026-12-04
- [x] varanus-settings 0.2.0: zram (size = RAM, zstd, priority 100) + swappiness 100,
      page-cluster 0; local build + install test pass, built on OBS `:Core` (2026-12-04)
- [x] varanus-settings: remaining `system-config.md` items (2026-12-09). 0.6.0: writeback
      (dirty ratios 10/3, per-disk caps for USB/HDD/SD; decisions.md "Writeback"). Local
      build, install test and `tests/varanus-settings/vm-writeback-test.sh` (4G and 1G) pass.
      memlock: nothing to change. Btrfs zstd and fontconfig moved to Phase 5 / desktop package
- [x] varanus-settings 0.6.0 on OBS `:Core` (0.6.0-1.1, built 2026-12-09)
- [ ] (low) On `kernel-default-base` systems, varanus-settings pulls `kernel-vanilla` for
      `kmod(ntsync.ko)` (docs/research/writeback.md). Consider a condition preferring
      kernel-default if existing Tumbleweed users on minimal images hit it
- [x] Run `tests/varanus-settings/verify.sh` on a booted Varanus system: `agama-vm-test.sh`
      runs it at each boot, kernel-default and kernel-cachyos all pass (2026-12-27,
      docs/research/zram.md "On an installed system"). Real hardware: not yet
- [x] varanus-base 0.1.0: requires varanus-settings, the PipeWire audio stack and GameMode
      (incl. 32-bit libs); local build + `tests/varanus-base/install-test.sh` pass (2026-12-04).
      On OBS `:Core` via scmsync, built there 2026-12-04
- [x] sched-ext: varanus-settings 0.3.0 presets `scx.service` (scx_flash) on, with a
      `%triggerin -- scx` for install order; varanus-base 0.2.0 requires `scx`. Local
      builds + both install tests pass; built on OBS `:Core` (2026-12-04; docs/research/sched-ext.md)
- [x] ~~KIWI `config.sh`: enable `scx.service` and `ananicy-cpp.service` explicitly~~ Not
      needed (2026-12-21): Agama installs from the repos, no image `config.sh`, and both units
      start on an installed system by preset (ISO Build6.1 install test, boot journals
      2026-12-20). The flat-menu change adds an install-test check for them
- [ ] (optional) Report to Tumbleweed: `libgamemodeauto0-32bit` doesn't require
      `libgamemode0-32bit` (the 64-bit pair does), so 32-bit GameMode breaks without it
- [x] x86-64-v3 CPU check (decisions.md "CPU check"; docs/research/cpu-check.md):
  - [x] `varanus-cpu-check` 0.1.0 (`cpu-check/`, `:Core`): Lua `%pretrans` gate; local build +
        VM test pass (IvyBridge refused, host installs; 2026-12-08, `tests/cpu-check/vm-test.sh`)
  - [x] OBS package applied, built and published on `:Core` (0.1.0-1.1, 2026-12-08)
  - [x] `Requires(pre): varanus-cpu-check` (+ `#!BuildIgnore`) in kernel-cachyos and
        ananicy-cpp: built and published on OBS (kernel-cachyos 7.3.7.2-5.1, ananicy-cpp
        1.2.0-29.1; dependency type `pre` checked in the RPMs, 2026-12-08)
  - [x] OBS probe: an `x86_64` repository can build and publish RPM arch `x86_64_v3`
        (`#!BuildTarget` + `#!BuildIgnore: post-build-checks`); zypper hides it on non-v3
        arch (2026-12-08, docs/research/cpu-check.md; `:Probe` project deleted)
  - [x] Decided: RPM arch `x86_64_v3` + marker `varanus-needs-x86-64-v3-cpu` + keep
        `varanus-cpu-check` (decisions.md "CPU check", 2026-12-08)
  - [x] Build settings in `obs/core.prjconf` (`Target:`, `Support: !post-build-checks`) work
        in local obs-build; specs need `%{x86_64}` for `%ifarch`/`ExclusiveArch` (2026-12-08,
        docs/research/cpu-check.md "Build settings in the prjconf")
  - [x] `obs/core.prjconf` applied on OBS (2026-12-08): builds come out `x86_64_v3` in
        `:Core`, `:Gaming` and `:Kernel`; `Constraint:` accepted (all workers match)
  - [x] Spec fixes: ananicy-cpp `%ifarch %{x86_64}`, kernel-cachyos `ExclusiveArch: %{x86_64}`
        (pushed 2026-12-08)
  - [x] `varanus-needs-x86-64-v3-cpu` 1.0 (`needs-x86-64-v3-cpu/`, `:Core`): applied, built
        and published as `x86_64_v3` (2026-12-08); `tests/cpu-check/repo-install.sh` passes.
        1.0-2.1 with `debug_package %{nil}` publishes no empty `-debugsource`
  - [x] ananicy-cpp rebuilt and published as `x86_64_v3` (1.2.0-32.2, 2026-12-08)
  - [x] kernel-cachyos as `x86_64_v3` on OBS (7.3.7.2-6.1, 2026-12-08): pesign-obs-integration
        drops the PE signature and the arch. Decided: kernel stays `x86_64`
        (decisions.md "CPU check"; `obs/kernel.prjconf`, local queryconfig passes)
  - [x] `obs/kernel.prjconf` applied; 7.3.7.2-6.2 is `x86_64`, PE-signed, still
        `-march=x86-64-v3` (2026-12-09)
  - [x] 7.3.7.2-6.2: signing check, install + KMP test and VM boot (with and without Secure
        Boot) all pass (2026-12-09, docs/research/kernel-cachyos.md "VM boot test")
  - [x] Reported the `x86_64_v3` bug upstream: https://github.com/openSUSE/pesign-obs-integration/issues/92 (2026-12-09). When it's fixed in
        Tumbleweed, revisit `obs/kernel.prjconf` (decisions.md "CPU check")
  - [x] Meta packages: `varanus-gaming` 0.3.0 requires the marker and
        `(ananicy-cpp if varanus-needs-x86-64-v3-cpu)` (local build passes, 2026-12-08)
  - [x] KIWI: an image build from the `x86_64_v3` repositories picks up the v3 packages
        (local kiwi-ng and OBS, 2026-12-09; images need `Target: x86_64-linux`,
        decisions.md "CPU check" 4., docs/research/cpu-check.md "KIWI images")
  - [x] ISO check, with the installer decision: `tests/installer/cpu-vm-test.sh` on our ISO
        passes (Build14.3, Build15.1; 2026-12-13, docs/research/cpu-check.md)
- [x] "Unpattern" helper for existing Tumbleweed users
  - [x] Research + decision (2026-12-09; docs/research/unpattern.md, decisions.md "Unpattern helper")
  - [x] `varanus-unpattern` 0.1.0 (`unpattern/`): local build, `tests/unpattern/install-test.sh`
        passes (blocker, zypp lock, second pass, `patterns-varanus*` kept; 2026-12-09)
  - [x] `varanus-unpattern` on OBS `:Core` (0.1.0-1.1, built 2026-12-09; `trigger_services` step added)
- [x] "Recommends drift" GitHub Action (decisions.md "Patterns and recommends", 2026-12-11).
  - [x] `tools/recommends-drift` (+ `-solve`), `docs/recommends-baseline.txt` (empty),
        `.github/workflows/recommends-drift.yml` (2026-12-11). Local run: 237 to decide,
        snapshot 20261209 (docs/research/recommends-drift.md).
  - [x] Triage the 237 into Requires (varanus-base 0.6.1, varanus-desktop-kde) or baseline skips
        (2026-12-12; 8 on hold: translations, plymouth-dracut)
  - [x] Post-0.6.1 drift (3 second-order items) and translations resolved: varanus-base 0.6.2
        (2026-12-12). Drift now: only plymouth-dracut (branding)
  - [x] First CI run (workflow_dispatch) opens the "Recommends drift" issue (issue #1 by
        github-actions, 2026-12-12; later #3 and #5)
- [x] Recommends audit for gaming packages (2026-12-09, docs/research/gaming-recommends.md):
      varanus-base 0.5.0 requires the GPU drivers (decisions.md "GPU drivers",
      docs/research/gpu-drivers.md) and libinput-udev; varanus-gaming 0.4.0 adds the needed
      Recommends. Local builds and both install tests pass (all 3 gaming orders); built
      on OBS as varanus-base 0.5.0-1.1 and varanus-gaming 0.4.0-1.1

## Phase 3: Gaming
- [x] ananicy-cpp 1.2.0 (BPF listener, glibc 2.42 header patch from upstream) and
      ananicy-rules-cachyos 1.1.50 (`/etc/ananicy.d`, decisions.md): local builds, all 4
      upstream test suites, `tests/ananicy-cpp/install-test.sh` pass (2026-12-04).
      On OBS `:Gaming` via scmsync, built there 2026-12-04: the server-side `obs_scm`
      `_service` works under scmsync
- [x] `:Gaming` and `:Core` metas enable debuginfo (ananicy-cpp was shipped unstripped); OBS
      ananicy-cpp 1.2.0-1.2 has -debuginfo/-debugsource, rpmlint clean (2026-12-04)
- [x] varanus-gaming 0.1.0 (decisions.md "Gaming meta-package") requires ananicy-cpp,
      the rules and varanus-base; varanus-settings 0.4.0 presets `ananicy-cpp.service` on
      with a `%triggerin`. Local builds + `tests/varanus-gaming/install-test.sh` (3 install
      orders) pass (2026-12-04). On OBS: varanus-gaming 0.1.0 in `:Gaming` and
      varanus-settings 0.4.0 in `:Core` built and published (2026-12-05)
- [ ] (optional) Report to CachyOS/ananicy-rules: 1.1.50 fails its own `lint.py` (type
      "TODO" for tumblerd, duplicate spectacle/ds.exe, 2 malformed lines); harmless at runtime
- [x] Gaming package set audited against Tumbleweed; decisions.md "Gaming package set" (2026-12-05)
- [x] Bottles 67.7 in `bottles/` (imported from games:tools; License tag adds the bundled
      ProtonDB/winetricks data; unused zh_Hans/zh_Hant catalogs dropped): local build +
      meson tests pass. On OBS `:Gaming` via scmsync, built and published, rpmlint
      clean (2026-12-05)
- [x] varanus-gaming 0.2.0 (Tumbleweed gaming apps, Bottles, Wine's needed Recommends
      promoted) and varanus-settings 0.5.0 (`lactd.service` preset + `%triggerin -- lact`):
      local builds + `tests/varanus-gaming/install-test.sh` (3 orders, 20 checks each)
      pass. Built and published on OBS `:Gaming` / `:Core` (2026-12-05)
- [x] Heroic: installs again (2026-12-26). An unchecked installer choice (decisions.md
      "Heroic", user's choice): `openspec/changes/archive/2026-12-27-add-heroic/` (released to `:Release`
      2026-12-27, run 52117345042; the ISO carries it after add-heroic 5.2)
- [x] `tools/tw-pkg plan` prints the solver problem or zypper error on failure (2026-12-05)
- [x] game-devices-udev vs steam-devices compared; docs/research/game-devices-udev.md
      (2026-12-05). Found steam-devices wasn't installed on Varanus (it only
      Supplements steam)
- [x] game-devices-udev 1.1 in `game-devices-udev/` (Stadia flashing rules with whole-vendor
      NXP/ARM/Freescale access stripped in %prep; the Stadia controller rules stay) and
      varanus-gaming 0.2.1 (`Requires: steam-devices`, `game-devices-udev`): local builds
      + rpmlint clean; `tests/varanus-gaming/install-test.sh` passes in all 3 orders
      (2026-12-05). Built on OBS `:Gaming` (game-devices-udev 1.1-1.1, varanus-gaming
      0.2.1), rpmlint 0 errors/0 warnings (2026-12-05)
- [x] varanus-gaming 0.5.0: `Requires: (xpadneo-kmp-cachyos if kernel-cachyos)` and the same
      for xone (decisions.md "KMP install"). Local build; `tests/varanus-gaming/install-test.sh`
      passes in 4 orders: the 3 old ones pull no kernel-cachyos or KMP (34 checks), `with-kernel`
      gets both KMPs and xpadneo/xone, no kernel-default (36 checks) (2026-12-10). Built on OBS
      `:Gaming` (0.5.0-1.1, 2026-12-10); rpmlint had 1 error, `explicit-lib-dependency
      libvulkan_nouveau-32bit` (since 0.4.0), now filtered in `varanus-gaming-rpmlintrc`;
      0.5.0-2 and varanus-base 0.5.0-2 (new `varanus-base-rpmlintrc`) rebuilt with rpmlint
      0 errors/0 warnings (2026-12-10).

## Phase 4: Optimized (shelved 2026-12-26)
- [x] Mesa probe (docs/research/optimized.md): zypper tests, four local builds, RADV
      compile benchmark (2026-12-26)
- [x] /decide flags and scope: shelved, no rebuilds (decisions.md "`:Optimized`", 2026-12-26).
      Revisit only for a package with a clear measured gain, or with v4/znver4

## Phase 5: Images + release
- [x] varanus-desktop-kde 0.1.0 on OBS and installed by the ISO (2026-12-14, Build15.2;
      docs/research/desktop-kde.md)
- [x] The desktop look (`openspec/specs/desktop-kde-look/spec.md`): `varanus-desktop-kde` 0.2.0 and its four
      packages published in `:Core`, VM install from the published repos 100 pass (2026-12-16;
      docs/research/desktop-look.md). Hardware checks (task 6.2) still open
- [x] Brave and its repo (`openspec/changes/archive/2026-12-17-add-brave/`): `varanus-installer` 0.2.6,
      `varanus-base` 0.6.5 and `patterns-varanus` published in `:Core`, ISO Build15.3 VM test
      from the published repos 131 pass (2026-12-17; docs/research/brave.md). Spec
      `openspec/specs/web-browser/spec.md`, `vendor-repos/spec.md`; archived 2026-12-17.
      Hardware check (task 5.3) "not yet"
- [x] Fonts (`openspec/changes/archive/2026-12-18-add-fonts/`): `varanus-base` 0.7.0 (Noto Sans for 26 scripts) and
      `varanus-settings` 0.8.0 (grayscale) published in `:Core`, VM install from the published
      repos 101 pass (2026-12-17; docs/research/fonts.md). X11-only apps on Plasma keep Plasma's
      RGB default (user, 2026-12-17). Spec `openspec/specs/system-fonts/spec.md`; archived
      2026-12-18. Hardware check (task 4.3) "not yet"
- [x] Baloo default (`openspec/changes/archive/2026-12-18-add-baloo-default/`, 2026-12-18):
      `varanus-desktop-kde` 0.3.0, file names only, game folders excluded
- [x] Branding (`openspec/changes/archive/2026-12-20-add-branding/`, archived 2026-12-20; spec
      `openspec/specs/boot-branding/spec.md`): login screen, splash, wallpaper, GRUB theme on
      the installed system. `varanus-branding` 0.1.0, `varanus-base` 0.8.0,
      `varanus-desktop-kde` 0.4.0 published in `:Core` (2026-12-19); VM tests from the published
      repos (docs/research/branding.md). Art: the AI-generated images, rebuilt in layers for 4K,
      `CC-BY-SA-4.0` (decisions.md "Branding art", 2026-12-18); render steps in
      docs/branding/README.md. Hardware check (task 5.5) still open
- [x] Encrypted boot look: on an encrypted install (Agama's layout, `/boot` inside the encrypted
      root) GRUB asks for the disk password as plain text over the firmware logo, before it can
      read its theme, and the splash never asks (user chose to keep this layout, 2026-12-20;
      boot-branding spec "Disk password at boot"). 2026-12-27: a themed prompt from the EFI
      partition can't have our background (Tumbleweed's signed `grub.efi` lacks
      `gfxterm_background`) and shim/grub2 updates rewrite that `grub.cfg` (docs/research/branding.md
      "Themed disk password prompt"). User's choice: keep today's prompt. Left for later: a
      separate unencrypted `/boot` so Plymouth asks, or BLS/systemd-boot with TPM unlock
- [x] Release package: `varanus-release` replacing `openSUSE-release`, and `varanus-repos` with
      our repos as a zypp service (decided 2026-12-23, decisions.md "Release package", "Our repos
      on installed systems"; research docs/research/release-package.md). OpenSpec change
      `openspec/changes/archive/2026-12-24-add-release-package/` (archived 2026-12-24; specs
      `system-identity`, `update-repos`, `boot-menu`): published in `:Core`, ISO Build6.4 installs with
      all checks passing, Secure Boot on and off (2026-12-24). Hardware check (task 6.5) open
- [x] Installer decision: stock Agama + Varanus product file, image profile, post script
      (2026-12-10, decisions.md "Installer"; VM test `tests/installer/agama-vm-test.sh` run 7
      passes all 29 checks, docs/research/installer.md)
- [x] Push varanus-base 0.6.0 (base system, SELinux, tools, snapshot tooling, openSUSE-repos
      Requires) and varanus-unpattern 0.2.0 (keeps the hwcaps pattern) to OBS (pushed
      2026-12-11; confirm the builds finish, list review still to do)
- [x] KIWI installer ISO (decisions.md "ISO type", "ISO sources": an OBS `_link` to Factory's
      `agama-installer` with our own kiwi file in `images/`, a profile per desktop) carrying
      Agama and our three installer files, turned from the prototypes in `tests/installer/` into packaged
      files. They already do, in the VM: the MOK cert queued with the user's new password
      (decisions.md "kernel-cachyos MOK enrollment"), the first user in `gamemode` and `lact`
      (docs/system-config.md), `compress=zstd:1`, SELinux, the default boot kernel
      (post script step 5; a package trigger runs before Agama writes the bootloader config,
      so it stays in the post script, decided with the user 2026-12-12). Our repos: a `varanus-repos` package (decided
      2026-12-23, "Release package" above). Our packages stay on OBS, not
      on the ISO: the repos gave 21 to 27 MB/s on 2026-12-21 (docs/research/mirrors.md "Our OBS
      repos"); an offline ISO is under "Later" (user, 2026-12-21)
  - [x] How the ISO loads our image profile without starting an install (2026-12-12,
        installer.md "The ISO's KIWI description and profile loading"): our own unit runs
        `agama config load` after agama-web-server, before agama-autoinstall (source read)
  - [x] `varanus-installer` 0.1.0 (`installer/`, `:Core`): product file, image profile, post
        script, `varanus-installer-profile.service` + `load-profile` (preset-enabled). Local
        build, rpmlint clean, `tests/installer/install-test.sh` 13/13 (2026-12-12). VM test
        with the RPM in the live ISO passes 34/34 (installer.md "varanus-installer package").
        Published in `:Core` 2026-12-13, workflow step added
  - [x] `images/`: `_link`, `agama-installer.kiwi` (x86_64 only, profile `Varanus_KDE` →
        boot entry "Install Varanus KDE (x86_64)", label `Install-Varanus-KDE-x86_64`; drop
        `agama-products-opensuse` and the openSUSE branding packages, whose GRUB theme
        `fix_bootconfig.x86_64` expects, so the menu falls back to plain text until we have
        branding; use `MozillaFirefox-branding-upstream`, `plymouth-branding-upstream`,
        `grub2-branding-upstream`, all in Tumbleweed), the osc push script,
        `obs/images.meta.xml` + prjconf. The ISO needs no v3 packages (varanus-installer is
        noarch) until our packages go on it
  - [x] `agama-vm-test.sh` boots our ISO (ISO=) without the ssh-loaded product and profile
        (2026-12-13: 33 pass, 1 open: config after the OEMDRV load, see Next up 0)
  - [x] Profile vs a user's `inst.auto`/OEMDRV profile: its `scripts` replace ours; post script
        now by file:// URL, users repeat that entry (decisions.md "Installer post script",
        2026-12-13; varanus-installer 0.2.0)
  - [x] Themed boot menu: our own `fix_bootconfig.x86_64` (`config-cdroot`), the Varanus GRUB
        theme and live splash, no boot text from the splash to the installer
        (`openspec/changes/archive/2026-12-20-add-iso-branding/`; ISO Build6.1, `:Images` r5, varanus-installer
        0.2.7, 2026-12-20; docs/research/installer.md "ISO boot look"). Real hardware: task 4.2
  - [x] x86-64-v3 check on the ISO with a clear refusal message (varanus-installer 0.2.0;
        `tests/installer/cpu-vm-test.sh` on the stock ISO passes, 2026-12-13; on our ISO
        after the rebuild)
- [x] Flat GRUB menu on installed systems, recovery entries with `nomodeset`: varanus-installer
      0.2.8, ISO Build6.2 (2026-12-21; `openspec/changes/archive/2026-12-21-add-flat-boot-menu/`;
      docs/research/boot-default.md "Flat menu on installed systems"). Real hardware: not yet
- [x] First-boot helper (Packman / NVIDIA opt-in): `varanus-firstboot` 0.1.3 in `:Core`, pulled
      in by `varanus-desktop-kde` 0.5.0 (2026-12-23; `openspec/changes/archive/2026-12-23-add-first-boot-helper/`;
      docs/research/firstboot.md). Real NVIDIA GPU: not yet
- [x] QEMU boot test in GitHub Actions → `osc release` into `:Release` (decisions.md "Release
      flow"): builds go to a frozen `:Testing`, a package VM test runs on the runner, then
      `:Testing` → `:Release` (`.github/workflows/release.yml`, daily). Installed systems, the
      installer and `:Images` use only `:Release`; published ISO Build6.6 installs with Secure
      Boot on and off (2026-12-26; `openspec/changes/archive/2026-12-26-add-release-flow/`;
      docs/research/release-flow.md)

## Later
- [ ] x86_64_v4 + znver4 repositories with automatic repo selection by CPU
- [ ] COSMIC edition, then other desktops
- [ ] Tiling desktop for gaming (user, 2026-12-27): bake-off of KWin + PlasmaZones, Umbriel,
      cosmic-comp and Hyprland, each with Noctalia (docs/research/tiling-desktop.md). Source
      survey done; stage 1 (VM, `tests/tiling/vm-bakeoff.sh`) done for B (Umbriel), C and A
      without PlasmaZones; PlasmaZones packaged (`plasmazones/`, local build only); A with it and
      the Hyprland control not yet; stages 2 (user)
      and 3 (hardware) not run
- [ ] Own domain in front of the download.opensuse.org repo URLs
- [ ] Live KDE Plasma ISO with Agama (decisions.md "ISO type")
- [ ] (optional) Offline installer ISO that carries our packages as a repo on the medium. Not
      needed for speed: our OBS repos gave 21 to 27 MB/s on 2026-12-21, against 40 KB/s on
      2026-12-10 (docs/research/mirrors.md "Our OBS repos"; user, 2026-12-21)
