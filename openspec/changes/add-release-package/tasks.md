# Tasks

## 1. Facts and decisions

- [x] 1.1 Move this proposal's experiments into `tests/release/`: `product-solvable.sh` (a `product() = Varanus` package in a createrepo_c repo gives a selectable `product:Varanus`; `product(Varanus)` alone doesn't) and `id-scan.sh` (files naming `opensuse-tumbleweed`, scripts testing `ID`/`ID_LIKE`, `dkms`'s first-word rule). Rerun both and record them, with the Aeon-release, vendors-file, shim-scriptlet and `openSUSE-repos-Tumbleweed` readings from design.md's table, in docs/research/release-package.md (new section, dated). Verify the scripts reproduce the table and `tools/check tests/release/ docs/` passes
- [x] 1.2 /decide: record D5 (fallback refresh by a transaction file trigger in `varanus-release`) and D4's sync-to-main for the list; refine "Release package" to point at them. Verify `tools/check docs/` passes

## 2. The varanus-release package

- [x] 2.1 (user OK: License tag, design Open Questions) Scaffold `release/` with /new-package: `varanus-release.spec`, `.changes`, `LICENSE`, rpmlintrc if needed; noarch; provides and conflicts as D1; os-release as D2; `Varanus.prod`; packaged `baseproduct` symlink; `10-varanus.issue`, `motd.d/welcome`, `issue.net`; `00-openSUSE.conf` as D3 (same flags as `openSUSE-release`'s). Verify `tools/local-build release` builds, rpmlint is clean, `rpm -qp --provides` shows every D1 provide, and `tools/check release/` passes
- [x] 2.2 `tools/release-sync` (D4): fetch Factory's `weakremovers.inc` and the `weakremover()` lines of `openSUSE-release.spec`, merge into `release/weakremovers.inc`, set `Version` and a `.changes` entry on change, print `changed= rev=`; refuse non-matching lines and a shrink over 10%. New `tests/release/sync-test.sh` with sample inputs: unchanged (changed=0), changed (version and entry), an injected `%post` line (fails, no file written), a 20% shrink (fails). Verify the test passes and `tools/check tools/ tests/` is clean
- [x] 2.3 Run `tools/release-sync` once to fill `release/weakremovers.inc`; rebuild. Verify `rpm -qp --provides` counts match Tumbleweed's `openSUSE-release` (within the day's Factory delta) and `tools/local-build release` builds
- [x] 2.4 New `tests/release/install-test.sh` (Tumbleweed container, local RPM): with `openSUSE-release` installed, add the build dir as a repo and install a dummy package that Requires `varanus-release`; check os-release fields (D2), `/etc/os-release` symlink, `zypper products -i` (Varanus only, base), `baseproduct` target, `00-openSUSE.conf` content, `hostnamectl`-free reads (`. /etc/os-release`), `dkms`'s distro path (`/updates`), a `distribution-release` consumer (`aaa_base` reinstall) and `suse-release` consumer (`openSUSE-repos-Tumbleweed`) resolving without `openSUSE-release`, and a vendor-group update (a package rebuilt with vendor `obs://build.opensuse.org/openSUSE:Factory` taken by `zypper up` with no question). Verify the test passes
- [x] 2.5 Extend 2.4 with the swap itself (D1): `zypper dup -n` replacing `openSUSE-release` with Conflicts only, then with `Obsoletes: openSUSE-release`; keep the smallest that swaps with no question; check `baseproduct` survives the erase of `openSUSE-release` (else make it in `%posttrans`). Record which in the spec comment and the research note. Verify the test passes. Result (2026-12-23): neither swaps on a plain `dup -n` (`product:openSUSE`); user's choice: Conflicts only and a one-time `zypper -n in --force-resolution varanus-release`; also fixed `Varanus.prod` vendor and arch, which stopped every later dup
- [x] 2.6 Extend 2.4: a dummy package named on the list, installed from a repo that is then removed, is removed by `zypper dup`; a dummy not on the list stays. Verify the test passes
- [x] 2.7 Fallback refresh (D5): `/usr/libexec/varanus-release/efi-fallback` and `%transfiletriggerin -- /usr/share/efi/x86_64`. New `tests/release/efi-fallback-test.sh`: the script on fake ESP trees (our stale shim, current, foreign fallback, missing fallback, no ESP), and in a container with a fake `/boot/efi`, `zypper in -f shim` shows the trigger running after shim's `%posttrans`. Verify the test passes and `tools/check release/ tests/` is clean. Result (2026-12-23): 40 pass; the trigger runs after shim's reinit in zypper's default mode and with `ZYPP_SINGLE_RPMTRANS=1` (a stub stands in for `update-bootloader`, which can't run in a container)

## 3. Sync workflow

- [x] 3.1 `.github/workflows/release-sync.yml` (D4): daily, `tools/release-sync`, commit `release/` to main on change, `git pull --rebase` before push, concurrency group. Verify actionlint via `tools/check .github/` passes
- [x] 3.2 (user OK) OBS package meta `obs/packages/varanus-release.meta.xml` (scmsync `subdir=release`), push, apply meta. Verify OBS builds and publishes `varanus-release` in `:Core` and `zypper se -t product` against `:Core` lists `Varanus` (updates the spec's product "Verified by:"). Result (2026-12-23): meta applied (release/ was already on main), built and published as `varanus-release-20261223-1.1`; `zypper se -t product -r core` lists `Varanus` 20261223-0 noarch; `trigger_services` step added
- [x] 3.3 (user OK) Run `release-sync.yml` by hand on GitHub. Verify it passes, commits nothing when Factory hasn't moved, and that a later scheduled run's commit rebuilds `varanus-release` on OBS. Result (2026-12-23): run 51434624912 committed 45f4070 (Factory revision 4472, +2 entries), which OBS synced (source rev 2) and rebuilt as `varanus-release-20261223-2.1`; run 51435084466 right after: changed=0, no commit. A scheduled run not seen yet

## 4. The varanus-repos package

- [ ] 4.1 Experiment (container, /experiment) before packaging: a `ris` service with a repo URL using a `/etc/zypp/vars.d/` variable (expanded or not), and a `gpgkey=file://` key in `/usr/lib/rpm/gnupg/keys/` (first `zypper -n refresh` asks or not; whether `%post` must `rpm --import`). Also read the priority, autorefresh and keep-packages settings of Agama's plain `varanus-*.repo` files on the last installed VM disk. Record in docs/research/release-package.md; adjust D6 if either check fails. Verify `tools/check docs/` passes
- [ ] 4.2 Scaffold `repos/` with /new-package: `varanus-repos.spec` (noarch), `repoindex.xml`, `varanus_repo_dir` from a macro with default `x86_64_v3`, the OBS key file, `%post`/`%posttrans`/`%postun` as D6. Verify `tools/local-build repos` builds, rpmlint is clean, `tools/check repos/` passes
- [ ] 4.3 New `tests/repos/install-test.sh` (Tumbleweed container, local RPM): `zypper ls` shows `varanus`; `zypper lr` shows the three repos once; plain `varanus-*.repo` files present before become `.rpmsave`; `zypper -n refresh` with no key question; a repo signed by another key fails; a rebuilt package with a changed URL moves the repo on `zypper up`; a user-disabled repo stays disabled across that update; a changed variable moves all three repos after `zypper refs`. Verify the test passes
- [ ] 4.4 `tools/vendor-keys-check` and `vendor-keys.yml` also watch the key `varanus-repos` ships (the OBS project key and its expiry). Add a case to `tests/installer/vendor-keys-test.sh`. Verify the test passes
- [ ] 4.5 Grep for the old aliases (`varanus-core`, `varanus-gaming`, `varanus-kernel`) in scripts, tests and user docs; update the ones that mean an installed system's repos. Verify `tools/check` is clean
- [ ] 4.6 (user OK) OBS package meta `obs/packages/varanus-repos.meta.xml`, push, apply. Verify OBS builds and publishes it in `:Core`

## 5. Wiring and the installed system

- [ ] 5.1 `varanus-base`: Requires `varanus-release` and `varanus-repos` (D6), version bump, `.changes`. Verify `tools/local-build base` builds and `tests/varanus-base/` install test passes with the local `release` and `repos` RPMs
- [ ] 5.2 Installer (D7): `installer/varanus.yaml` `base_product: Varanus`; `installer/varanus-post.sh` step 4c removes the target's plain `varanus-*.repo`; kiwi comment; `tests/installer/post-grub-test.sh` or a new post test covers 4c; `tests/installer/install-test.sh` updated. Verify `tools/local-build installer` builds and both tests pass
- [ ] 5.3 `tools/recommends-drift`: the Varanus side names `varanus-release`. Verify a drift run (with the local builds and the 7.3.10 kernel dirs while xone lacks a 7.4 KMP) has review=0 and the stock side unchanged
- [ ] 5.4 Mirror setup for VM tests (D8): `tests/installer/mirror-repos.py` and `agama-vm-test.sh`'s alias map handle the service's repos. Verify a VM install with `MIRROR=1` refreshes only mirror repos for Varanus
## 6. VM and published checks

- [ ] 6.1 VM install (`tests/installer/agama-vm-test.sh`, ISO Build6.2 plus local RPMs via `varanus-local`), Secure Boot on and off: Agama selects `product:Varanus` (else D7's fallback), no `openSUSE-release`, `hostnamectl` says Varanus OS, GRUB titles "Varanus OS, with Linux ..." (screenshot checked by eye), `/EFI/varanus` and `varanus-secureboot` in `efibootmgr`, no `opensuse-secureboot`, `zypper ls`/`lr` as spec `update-repos`, no plain Varanus repo file, and when Agama writes those files relative to the post script. Verify all checks pass; update the specs' "Verified by:"
- [ ] 6.2 `tests/varanus-firstboot/vm-update-test.sh` on the 6.1 disk: `zypper up` and `dup` with vendor comparison, no vendor change, os-release unchanged after. Verify 0 fail
- [ ] 6.3 New `tests/release/vm-fallback-test.sh` on the 6.1 disk, Secure Boot on and off: make the fallback an older shim, `zypper in -f shim`, check the fallback equals `/EFI/varanus/shim.efi`; then delete the NVRAM boot entries and reboot: the system boots through the fallback. Verify 0 fail
- [ ] 6.4 (user OK) Push `varanus-base`, `varanus-installer`; OBS rebuilds `:Core` and `:Images`. Verify the published ISO installs (`agama-vm-test.sh` from the published repos, no local RPMs) with all 6.1 checks passing
- [ ] 6.5 (hardware) Install on real hardware with Secure Boot on: firmware menu shows `varanus-secureboot`, GRUB titles Varanus OS. Waits until all other roadmap work is done (user, 2026-12-21)

## 7. Docs

- [ ] 7.1 docs/research/release-package.md: results of 2.4 to 2.7, 4.1, 4.3, 6.1 to 6.3 (dated, commands, tables); README layout rows for `release/` and `repos/`. Verify `tools/check docs/ README.md` passes
- [ ] 7.2 docs/roadmap.md: tick the "Release package" item, Next up moves to order item 3; docs/system-config.md: tick shipped items (os-release, repos). Verify `tools/check docs/` passes

## Workflow follow-up

- Archive after 6.4 with the user's OK (6.5 hardware may stay open, as with add-flat-boot-menu); sync the delta specs `system-identity`, `update-repos`, `boot-menu`.
- `firstboot/varanus-firstboot.spec` line 26 path fix rides with its next bump (roadmap), not this change.
