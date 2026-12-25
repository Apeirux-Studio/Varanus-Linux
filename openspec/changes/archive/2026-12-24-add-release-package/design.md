# Design: add-release-package

## Context

See proposal.md for why. The two choices this builds on are settled: decisions.md "Release
package" (`varanus-release` replaces `openSUSE-release`, Aeon's model) and "Our repos on
installed systems" (`varanus-repos`, a zypp service). Evidence so far:
docs/research/release-package.md.

What the design builds on in this repo:
- The product file `installer/varanus.yaml` has `base_product: openSUSE`. The image profile
  `installer/profile.json` adds `varanus-core`, `varanus-gaming` and `varanus-kernel` as
  `extraRepositories`. Agama writes them into the target as plain repo files.
- The post script `installer/varanus-post.sh` already rebuilds `grub.cfg` (step 4b), so a new
  install's GRUB titles come from the os-release present at the end of the install.
- `tools/kmp-sync` and `.github/workflows/kmp-sync.yml`: a daily data-only sync from Factory
  that commits to main, and the push triggers OBS (decisions.md "KMPs for kernel-cachyos").
- Packages reach OBS by `scmsync` from a subdirectory of this repo (`obs/packages/*.meta.xml`).
- `tools/recommends-drift` solves with the product file and names `openSUSE-release` for both
  sides.
- Tests that expect the old repo aliases: `tests/installer/install-test.sh` (profile aliases),
  `tests/installer/agama-vm-test.sh` (mirror mapping), `tests/installer/mirror-repos.py`.

Tumbleweed behavior relied on, and where it was seen. Rows marked 2026-12-23 (this proposal)
were run while writing it. Task 1.1 moves their scripts into `tests/release/` and records them
in the research note.

| Behavior | Where |
|---|---|
| A package in a plain createrepo_c repo that provides `product() = Varanus` (plus `product(Varanus)`, label, cpeid) gives zypper a selectable `product:Varanus`. `product(Varanus)` alone gives none | Container experiment, 2026-12-23 (this proposal) |
| Aeon-release: own os-release, `Aeon.prod`, `product()` provides, `Conflicts: distribution-release`, `%include` of `weakremovers.inc` plus about 70 `weakremover()` lines in the spec. It ships no vendors file | `Aeon-release.spec` and RPM read 2026-12-23 (this proposal) |
| `openSUSE-release` ships `/etc/zypp/vendors.d/00-openSUSE.conf` (`vendors=openSUSE,obs://build.opensuse.org/openSUSE:Factory,SUSE,SUSE LLC <https://www.suse.com/>`), the `issue.d` greeting and `motd.d/welcome` | Container, 2026-12-23 (this proposal) |
| Factory's `weakremovers.inc` (rev 4471, 3,082,011 B) holds only `# <release>` comments and `Provides: weakremover(...)` lines. It is public without login | Download 2026-12-23 (this proposal) |
| GRUB titles come from `GRUB_DISTRIBUTOR` if set, else os-release `NAME` | docs/research/release-package.md |
| shim-install names the EFI directory and boot entry from the first word of `NAME`. It refreshes an existing fallback only when that fallback contains the CA string for an `opensuse*` (or `sle*`) name. A missing fallback is always written | Same note, and `shim-install` lines 61 to 95 and 329 to 334 read 2026-12-23 |
| update-bootloader's `grub2-efi/install` has the same `NAME` test (`openSUSE*`) for the fallback | `/usr/lib/bootloader/grub2-efi/install` read 2026-12-23 |
| shim's `%post` flags a reinit, and its `%posttrans` runs `update-bootloader --reinit` | `rpm -q --scripts shim`, 2026-12-23 |
| `openSUSE-repos-Tumbleweed`: `ris` service in `/usr/share/zypp/local/service/openSUSE/`. `%post` renames old plain repo files to `.rpmsave`, `%posttrans` runs `ZYPP_READONLY_HACK=1 zypper addservice`, and `%postun` removes the service on erase | `rpm -ql`/`--scripts`, 2026-12-23 |
| Tools that test os-release. `dkms` uses `ID_LIKE`'s first word (`opensuse*` gives `/updates`). Only `fastfetch`, `distrobox-generate-entry`, `libKF6UserFeedbackCore` and Agama's `y2erb.rb` contain the string `opensuse-tumbleweed`, all for names or logos (inferred from strings) | Scan of a container with boot, update, desktop and gaming tools, 2026-12-23 (this proposal) |

## Goals / Non-Goals

**Goals:**
- An installed system names itself Varanus OS everywhere Tumbleweed's name showed: os-release,
  GRUB titles, console greeting, zypper's product.
- Tumbleweed packages and tools keep working. `zypper dup` keeps removing what Tumbleweed
  drops.
- Our repos on installed systems are owned by a package, so a later update can move them to
  `:Release`.
- No regression of the boot path, with Secure Boot on and off, including the firmware fallback.

**Non-Goals:**
- The ISO's live system. It keeps `openSUSE-release`, and its menu is already Varanus's
  (`images/agama-installer.kiwi`).
- Moving an existing install's `/EFI/opensuse` and its `opensuse-secureboot` entry. No Varanus
  install has been released, and test VMs are reinstalled. See Risks.
- `DEFAULT_HOSTNAME` in os-release (roadmap, kernel-cachyos item 5, still untested).
- The `:Release` project and its URLs (order item 3). This change keeps `:Core`, `:Gaming`
  and `:Kernel`.
- grub2-bls and systemd-boot, as in spec `boot-menu`.
- Shipping openSUSE's product EULA texts (`skelcd-openSUSE`). Varanus has no product EULA.

## Decisions

### D1. `varanus-release`: one noarch package in `release/`, versioned by the sync date
`release/varanus-release.spec` builds one noarch package in `:Core`. There is no flavor
subpackage: Aeon's `-appliance` exists for Tumbleweed's product builder, which Varanus doesn't
use. `Version` is the date (`YYYYMMDD`, UTC) of the Factory list it carries, like Tumbleweed's
release packages. `tools/release-sync` sets it (D4). `VERSION_ID` and `product(Varanus)` use the
same version.

Provides and conflicts, from Aeon-release and the research note's dependency dump:
`distribution-release`, `suse-release = %{version}-%{release}`, `suse-release-oss`,
`product-update() = dup`, `product() = Varanus`, `product(Varanus) = %{version}-0`,
`product-label() = Varanus OS`, `product-cpeid()`, `product-endoflife()`, and
`Conflicts: distribution-release`, and no Obsoletes. Task 2.5 found that no tag makes a plain
`zypper dup -n` swap `openSUSE-release`: the installed `product:openSUSE` belongs to it, and
dup keeps that product (with Obsoletes as well, and with `--allow-vendor-change`). The switch
is one `zypper -n in --force-resolution varanus-release` (user's choice, 2026-12-23), which
Conflicts alone allows. `Varanus.prod` takes its vendor from the build's `%vendor` and has arch
`noarch`: otherwise the installed product differs from the repo's and every dup stops at it.
Evidence: docs/research/release-package.md "Install and swap".

Files: `/usr/lib/os-release` and the `/etc/os-release` symlink, and
`/etc/products.d/Varanus.prod`. Also `/etc/products.d/baseproduct` packaged as a symlink, not
made in `%post` as Aeon does. In the same transaction that erases `openSUSE-release`, rpm
keeps the path the new package owns (task 2.5, 2026-12-23). Login texts: `/usr/lib/issue.d/10-varanus.issue` ("Welcome to Varanus OS -
Kernel \r (\l).") and `/usr/lib/motd.d/welcome`. Also `/etc/issue.net`, and the vendors file
(D3). Alternatives: two packages, os-release only and the list (no gain: every system needs
both); Aeon's version-in-spec (the sync tool writes it either way).

### D2. os-release fields
```
NAME="Varanus OS"
ID="varanus"
ID_LIKE="opensuse-tumbleweed opensuse suse"
VERSION_ID="<version>"
PRETTY_NAME="Varanus OS"
ANSI_COLOR="0;36"
CPE_NAME="cpe:/o:varanus:varanus:<version>"
HOME_URL="https://github.com/Apeirux-Studio/Varanus-Linux"
BUG_REPORT_URL="https://github.com/Apeirux-Studio/Varanus-Linux/issues"
LOGO="distributor-logo-varanus"
```
`ID_LIKE` starts with `opensuse-tumbleweed`, as decided, because `dkms` takes the first word.
`LOGO` names the icon `varanus-logos` ships. `varanus-release` doesn't Require it: a missing
icon falls back, and the desktop packages already pull the logos. `VERSION` stays unset, as
on Tumbleweed (rolling). Not setting `GRUB_DISTRIBUTOR` keeps the admin's override working
(spec `boot-menu`). The installer writes no `GRUB_DISTRIBUTOR` (`installer/grub-menu` sets only
the menu settings).

### D3. Tumbleweed's vendor group, unchanged
`varanus-release` ships `/etc/zypp/vendors.d/00-openSUSE.conf` with the same content and file
flags as `openSUSE-release`'s. It keeps the same path so the swap leaves exactly one file.
Our OBS vendor is not added: adding it would let `zypper up` switch freely between Tumbleweed's
and our builds of a package name (for example the NVIDIA KMPs). The path names upstream, which
the trademark rule allows. Task 2.4 checks that zypper still reads it.
Alternative: `00-varanus.conf` with the same line (clearer name, but two files for one rule
while both packages exist on mirrors and in old snapshots).

### D4. The weakremover list: `tools/release-sync`, daily, commits to main
`release/weakremovers.inc` is generated. It is Factory's `000release-packages/weakremovers.inc`
followed by the `Provides: weakremover(...)` lines written into Factory's `openSUSE-release.spec`
(about 70, for example `kernel-default < 3.11`), so the list equals what Tumbleweed's own
release package carries. The spec pulls it in with `%include %{SOURCE100}`.

`tools/release-sync` (Python, like `tools/kmp-sync`) reads both files anonymously from
`api.opensuse.org/public`. It writes the merged file, and when that changed it sets `Version`
to today's date, adds a `.changes` entry naming the Factory revision, and prints
`changed=0|1 rev=`. Because the file is pasted into a spec, the tool refuses any line that
isn't a `#` comment or `Provides: weakremover(<name>)` with an optional version comparison.
It also refuses a list that shrank by more than 10%. Both cases fail the run instead of
committing.

`.github/workflows/release-sync.yml` runs it daily. On a change it commits only `release/` to
main, as `kmp-sync.yml` does for data-only syncs. The push rebuilds `varanus-release` on OBS.
Then each Tumbleweed snapshot's dropped packages reach Varanus within a day or two. A
weakremover only lets the solver drop a package that no repo offers any more, so a list a few
hours ahead of the published snapshot changes nothing early (inferred from how Tumbleweed
publishes Factory's list with each snapshot; task 2.6 checks the drop case).

Alternatives: an OBS `_service` with `download_url` (OBS doesn't rerun it daily by itself
under `scmsync`, and the list wouldn't be in git); reading the list from the published
`openSUSE-release` RPM's provides (exactly the snapshot, but needs rpm tooling in the Action
and a 60 MB repo download); a pull request each day (a daily click for data only).

### D5. Fallback refresh: a transaction file trigger in `varanus-release`
Under the name `varanus`, shim-install and update-bootloader no longer refresh an existing
`EFI/boot/bootx64.efi`, so after a shim update the fallback would keep the old shim.
`varanus-release` ships `/usr/libexec/varanus-release/efi-fallback` and runs it from
`%transfiletriggerin -- /usr/share/efi/x86_64`. That fires after the whole transaction,
including shim's `%posttrans` reinit (verified 2026-12-23, task 2.7, in zypper's default mode and with `ZYPP_SINGLE_RPMTRANS=1`). The script does what
shim-install would do for an `opensuse` name:
- It needs a mounted ESP with `EFI/varanus/shim.efi`. Otherwise it does nothing, for example
  on BIOS or with the ESP not mounted.
- If `EFI/boot/bootx64.efi` is missing, it does nothing: shim-install writes a missing fallback
  itself.
- If the fallback contains `openSUSE Secure Boot CA1`, the CA string shim-install tests for
  openSUSE's shim, and differs from `EFI/varanus/shim.efi`, it copies `EFI/varanus/shim.efi` to
  `EFI/boot/bootx64.efi`. It also copies `fallback.efi` and `MokManager.efi` from
  `/usr/share/efi/x86_64/` into `EFI/boot/`.
- Any other fallback is left alone. Each step is logged to the journal, and a failure never
  fails the transaction.

It lives in `varanus-release` because the name change causes the need, and every system has
the package. Secure Boot off needs it too, so it doesn't belong in `varanus-secureboot`. Recorded in
decisions.md "EFI fallback refresh" (2026-12-23); D4 in "Release package's dropped-package
list" (2026-12-23).
Alternatives: keep `NAME`'s first word "openSUSE" (fails the goal); set `GRUB_DISTRIBUTOR`
(changes the titles too); patch or divert `shim-install` (Tumbleweed's file); shim-install
`--removable` on each update (rewrites the fallback even when another system owns it).

### D6. `varanus-repos`: a `ris` service named `varanus`, keys in the package
`repos/varanus-repos.spec` (noarch, `:Core`) follows `openSUSE-repos-Tumbleweed`:
- `/usr/share/zypp/local/service/varanus/repo/repoindex.xml` lists `core`, `gaming` and
  `kernel` (repo aliases `varanus:core` and so on), enabled and autorefreshed. URLs are
  `https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/<Project>/${varanus_repo_dir}/`.
  The settings stay what Agama's plain files have: default priority (99), autorefresh on,
  keep-packages off (read off the Build6.2 install, task 4.1). Unlike Agama's files, each repo
  also has a name.
- `/etc/zypp/vars.d/varanus_repo_dir` holds `x86_64_v3`. The value comes from a spec macro
  with that default, so a later v4 or znver4 repo sets it in its prjconf and builds the same
  spec. The service writes the variable into the `.repo` file unexpanded. libzypp expands it
  when it uses the URL, so a changed value moves the repos at once (task 4.1).
- The OBS project key (fingerprint `0D985E0046888A1368D57B7092F2ED99017F0948`, the one the
  profile pins) ships in `/usr/lib/rpm/gnupg/keys/`. Each repo's `gpgkey` is a `file://` URL to
  it, so no key is fetched from the network. That alone isn't enough: the first refresh asks
  to trust the key unless it is in the rpm database. A scriptlet can't import it, because rpm's
  transaction lock is held (task 4.1). So `%post` arms `openSUSE-build-key`'s importer, as that
  package's own `%post` does. It writes `/var/lib/openSUSE-build-key/imported` and enables and
  starts `openSUSE-build-key-import.timer`. The timer's service imports every
  `/usr/lib/rpm/gnupg/keys/gpg-pubkey-*.asc` that isn't in the rpm database once zypper has
  finished. Unlike that package, `%post` (0.1.1) also starts the service once (`--no-block`).
  The timer has only `OnUnitActiveSec=5min`, which counts from the service's last run, and
  the service is disabled by default, so the timer alone never fires (VM, task 6.1). The
  service's run during the transaction aborts or fails on rpm's lock, and the timer retries
  every 5 minutes until the import works. The package Requires `openSUSE-build-key`. Agama installs have the key already,
  from the profile's `gpgFingerprints`. The importer covers a converted Tumbleweed and a new
  key file in an update. The key file is named as rpm names the key,
  `gpg-pubkey-017f0948-6b11fde0.asc` (user's choice, 2026-12-23; alternatives: no import, with
  the usual one-time trust question off Agama; our own oneshot service). The vendor-keys
  workflow also watches this key (task 4.4).
- `%post` renames `varanus-core.repo`, `varanus-gaming.repo` and `varanus-kernel.repo` in
  `/etc/zypp/repos.d/` to `.rpmsave`. `%posttrans` adds the service and refreshes it under
  `ZYPP_READONLY_HACK=1`. This follows `openSUSE-repos-Tumbleweed`. On erase, `%preun` removes
  the service, not `%postun` as there: by `%postun` rpm has removed the `%ghost` service file.
- In `/etc`, as zypp reads them only there (libzypp 17.38.19 doesn't read
  `/usr/etc/zypp/vars.d/`, task 4.1): `vars.d/varanus_repo_dir` (`%config`, so the build's
  value wins on update) and the `%ghost` `services.d/varanus.service`.

`varanus-base` Requires both `varanus-release` and `varanus-repos`, so every edition gets them
and removing either takes the meta-package with it. That is the same stance as for the
branding packages.
Alternatives: plain `.repo` files in the package (then the user's `zypper mr` edits are
`%config` merges, and a URL move needs `.rpmnew` handling); a service URL on the web (a server
to run; key trust over the network).

### D7. Installer changes
- `installer/varanus.yaml`: `base_product: Varanus`. Agama then selects `product:Varanus` from
  `:Core`, a profile `extraRepository` loaded before the solve. The product brings
  `varanus-release`, and `openSUSE-release` is never installed. If Agama can't select a product
  from an extra repo (task 6.1), the fallback is no `base_product` with `varanus-release` in
  `mandatory_packages`.
- `installer/varanus-post.sh`, new step 4c: remove the target's plain `varanus-*.repo` files
  that Agama writes from the profile. `varanus-repos`' `%post` covers files present at package
  install, and this step covers files Agama writes later. When Agama writes them is checked in
  task 6.1.
- `images/agama-installer.kiwi`: only the comment that ties the live system's release package
  to the product file's `base_product` changes.
- `tools/recommends-drift`: the Varanus side names `varanus-release` (a local or published
  build), and the stock side keeps `openSUSE-release`.

### D8. Tests
- `tests/release/` (containers, Tumbleweed): `product-solvable.sh` and `id-scan.sh` (this
  proposal's experiments). `install-test.sh` swaps `openSUSE-release` for the local
  `varanus-release` with `zypper dup -n`. It then checks the os-release fields, the
  `zypper products` output, `baseproduct`, the vendors file, a `distribution-release` consumer,
  `dkms`'s distro path, and a fake dropped package that `dup` must remove. `efi-fallback-test.sh`
  runs the trigger script on fake ESP trees: ours stale, ours current, foreign, missing, no ESP.
- `tests/repos/` (container): the service, `.rpmsave` handling, the variable, the key, a URL
  change on package update, and a user-disabled repo across an update.
- VM: `tests/installer/agama-vm-test.sh` with the local RPMs, Secure Boot on and off. It checks
  `hostnamectl`, GRUB titles (screenshot), `efibootmgr` and `/EFI/varanus`, `zypper ls`/`lr`
  and the absence of plain files. `tests/varanus-firstboot/vm-update-test.sh` then runs
  `zypper dup` with vendor comparison. A new `tests/release/vm-fallback-test.sh` forces a shim
  reinstall, then deletes the NVRAM entries and boots through the fallback, Secure Boot on and
  off.
- The mirror setup (`tests/installer/mirror-repos.py`, `agama-vm-test.sh`'s alias map) learns
  the service repos: test VMs disable the `varanus` service's repos and add the mirror ones, as
  they replace the plain files today.

## Risks / Trade-offs

- [Daily package churn] `varanus-release` rebuilds about once a day, and every system downloads
  it on `dup`. Tumbleweed's release package does the same each snapshot; the RPM is small
  (mostly provides).
- [Upstream injects spec text] The list is pasted into a spec. Mitigation: D4's line filter
  and shrink limit; a failed sync fails the workflow, which notifies the user.
- [Fallback refresh misfires] Overwriting the fallback of another system would break that
  system's removable-path boot. Mitigation: the CA-string test, the same one shim-install uses
  for openSUSE, plus D8's foreign-fallback case.
- [Existing installs keep `/EFI/opensuse`] After the swap, the next shim reinit writes
  `/EFI/varanus` and a new entry, and the old directory stays with an old shim. Both
  directories hold a `boot.csv`, so the fallback loader could recreate the old entry. Accepted
  for now: no released installs. Before a first public release, decide on a cleanup (open
  question below).
- [Agama product from an extra repo] Unverified. D7's fallback keeps the install working.
- [Tools that test `ID`] The scan found only names and logos. Steam's own runtime and
  third-party installers weren't scanned (binaries outside Tumbleweed). Inferred low risk,
  because `ID_LIKE` keeps the Tumbleweed ID.
- [Repo aliases change] `varanus-core` becomes `varanus:core`. Scripts or docs that name the
  old alias need updating (task 4.5 greps).

## Open Questions

- Resolved 2026-12-23 (user, task 2.1): License tag `MIT AND BSD-3-Clause`. Our own files are
  MIT like the other packages. The list's extra lines come from `openSUSE-release.spec`, whose
  License tag is BSD-3-Clause, and the spec header gives the spec file the same license.
  `weakremovers.inc` has no license header; the `000release-packages` specs that include it are
  BSD-3-Clause (openSUSE-release) and GPL-2.0-or-later (Aeon-release, its own choice). An
  earlier draft of this note wrongly called openSUSE-release GPL-2.0-or-later.
- Cleanup of `/EFI/opensuse` on systems that switch from `openSUSE-release`: before the first
  public release, or never if every install is fresh. Not needed for this change.
