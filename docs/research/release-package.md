# Release package: what Tumbleweed's openSUSE-release does (2026-12-23)

Question: what does a Varanus release package have to replace or keep, so os-release and the
GRUB titles can say Varanus OS (roadmap order item 2)? Metadata, package contents and the
scripts that read them were inspected; no Varanus release package was built or installed.

Run: `tools/tw-pkg info|files|rdeps|provides ...` against Tumbleweed 20261222 (commands in
the table).

| Finding | Command | Result |
|---------|---------|--------|
| Who ships `/usr/lib/os-release` | `tools/tw-pkg provides /usr/lib/os-release` | `openSUSE-release` (x86_64) |
| Its files (besides 20 license texts) | `tools/tw-pkg files openSUSE-release` | `/etc/os-release`, `/usr/lib/os-release`, `/etc/products.d/{openSUSE.prod,baseproduct}`, `/etc/YaST2/control.xml`, `/etc/issue.net`, `/usr/lib/issue.d/{10-openSUSE,70-network,90-openSUSE}.issue`, `/usr/lib/motd.d/welcome`, `/etc/zypp/vendors.d/00-openSUSE.conf` |
| Its provides | `tools/tw-pkg info openSUSE-release` | 67,045, nearly all `weakremover(<pkg>)`; also `distribution-release`, `suse-release`, `suse-release-oss`, `aaa_version`, `product(openSUSE)`, `product-update() = dup` |
| Its requires | same | only `product_flavor(openSUSE)` (from `openSUSE-release-{ftp,dvd,usb-kde,livecd-kde,appliance-*,...}`) |
| What needs a release package | `tools/tw-pkg info <pkg>` | `aaa_base`, `kernel-default`, `patterns-base-minimal_base` require `distribution-release`; `rpm-repos-openSUSE-Tumbleweed` and `libdnf-repo-config-zypp` require `suse-release`. None names `openSUSE-release` |
| A second product in Tumbleweed | `tools/tw-pkg info Aeon-release` | same version (20261222-4470.1), same build: `distribution-release`, `suse-release`, `product(Aeon)`, 67,028 `weakremover()`, requires `product_flavor(Aeon)` |

What this means (inferred, not tested):
- A Varanus release package must provide `distribution-release` and `suse-release`, or
  `aaa_base`, the kernels and the minimal pattern lose their provider.
- The `weakremover()` list is how `zypper dup` removes packages Tumbleweed dropped. A
  replacement without it would leave dropped packages installed. Aeon keeps it by being built
  with Tumbleweed's own product build, which Varanus can't do on a home project.
- `/usr/lib/os-release` and `/etc/os-release` belong to `openSUSE-release`; shipping either
  path in another package conflicts with it unless that package replaces it.
- Earlier finding: Agama's product file needs a product package, and without one the solver
  picks `Aeon-release` (docs/research/recommends-drift.md).

## Packaging, GRUB, EFI and zypp (2026-12-23)

Run: `docker run --rm -v "$PWD/tests/release:/t:ro" opensuse/tumbleweed bash /t/inspect.sh`
(Tumbleweed 20261222; grub2 2.16-7.1, shim 16.1-4.3). Sources read by hand are named per row.

| Question | Result |
|----------|--------|
| How `/etc/os-release` is packaged | A plain symlink `../usr/lib/os-release`, not `%config`. `/usr/lib/os-release` is a plain file. No scriptlets or triggers. `/etc/products.d/baseproduct` is a symlink to `openSUSE.prod` |
| Conflicts | `distribution-release` (only one release package at a time), `aaa_version`, old release names |
| os-release text | `NAME="openSUSE Tumbleweed"`, `ID="opensuse-tumbleweed"`, `ID_LIKE="opensuse suse"`, `VERSION` commented out, `LOGO="distributor-logo-Tumbleweed"` |
| GRUB menu titles (`grub2-mkconfig`) | `GRUB_DISTRIBUTOR` from `/etc/default/grub` if set (Tumbleweed ships it commented out). Else `GRUB_OS_ID` from `/etc/SUSE-brand`, only when that file's `VERSION` is 16.0 or newer (Tumbleweed has no `/etc/SUSE-brand`; `branding-openSUSE` ships `/usr/etc/SUSE-brand` with `VERSION = tumbleweed`). Else os-release `NAME` |
| EFI directory (`shim-install`) | Sources `/etc/default/grub`; without `GRUB_DISTRIBUTOR` it uses os-release `NAME`. The first word, lowercased, is the directory (`/EFI/opensuse`) and the boot entry (`opensuse-secureboot`) |
| Fallback `EFI/boot/bootx64.efi` | `shim-install` replaces an existing fallback only when it contains the CA string picked from that first word ("openSUSE Secure Boot CA1" for `opensuse*`). Any other name gives no CA string, so an existing fallback is never refreshed again. A missing fallback is still written. update-bootloader's `grub2-efi/install` has the same `NAME` check |
| update-bootloader's EFI name | `lib_get_efi_distro_dir` reads os-release only, and only for log lines (`lib_efi_log_boot_entry`) |
| GRUB theme class | `--class` comes from the same name. Our theme has `icon_width = 0`, so no class icon shows |
| Our repo | No file hard-codes `EFI/opensuse` (grep, 2026-12-23) |
| libzypp and `baseproduct` (source, github.com/openSUSE/libzypp master, `zypp/target/TargetImpl.cc`, `zypp/repo/RepoVariables.cc`) | Target distribution and label, and `$releasever` (the base product's version; falls back to the `distroverpkg` provider). No Varanus, Brave or `openSUSE-repos-Tumbleweed` repo file uses `$releasever` |
| Who depends on product names (full dump of the repo solv files) | `distribution-release`: aaa_base, the kernels, `patterns-base-minimal_base`, rpmdevtools, supermin. `suse-release`: `rpm-repos-openSUSE-Tumbleweed`, `libdnf-repo-config-zypp`. `product(openSUSE)` only inside rich deps: `patterns-base-base` (purge-kernels-service, Recommends), `patterns-server-kvm_tools`, spack. `transactional-update` wants `product-update() = dup` |
| Where `openSUSE-release` comes from | `openSUSE:Factory/000release-packages`, a `_multibuild` of openSUSE-, Aeon-, Kalpa-, MicroOS- and NonOss-release. All share `Source100: weakremovers.inc` (66,930 lines) by `%include`. Public: `https://build.opensuse.org/public/source/openSUSE:Factory/000release-packages/weakremovers.inc` (HTTP 200, no login). staging-bot commits it about twice a day |
| How Aeon does it | Own os-release (`NAME="Aeon"`, `ID="aeon"`, `ID_LIKE="suse opensuse opensuse-tumbleweed ..."`), `/etc/products.d/Aeon.prod`, `Provides: product(Aeon)` and friends written in the spec, a `-appliance` flavor subpackage for `product_flavor(Aeon)`, `Conflicts: distribution-release`, baseproduct symlink made in `%post` |

Other derivatives (OBS search `contains(@name,'-release') and starts-with(@project,'home:')`,
specs read with `osc cat`, 2026-12-23):
- GeckoLinux (dormant): keeps `openSUSE-release` as it is. Only Calamares' `efiBootloaderId`
  says `geckolinux` (tarball `GeckoLinux_ROLLING_Plasma`).
- Lyra OS (`home:rodrigosbrito:lyra`, Leap 16.1): keeps the base release package.
  `lyra-release` replaces the `/etc/os-release` symlink with its own file in `%posttrans`, and
  again from a `%transfiletriggerin` when an update of the base package puts the symlink back.
  It saves the original for `--restore` on removal.
- vexos-release, highwind-release and others: their own os-release with `Provides:
  distribution-release` and `Conflicts: openSUSE-release`. None carries the `weakremover()`
  list.
- Gekkota (Slowroll): `Requires: openSUSE-release`, no os-release of its own.

Installed systems and our repos (seen: `zypper lr` on the installed VM in
`tests/varanus-firstboot/vm-update-test.sh`'s run of 2026-12-23, log
`build-out/vm/firstboot-update-20261222.out`, lists `mirror-varanus-core`, `-gaming`, `-kernel`
and `varanus-local`, which only the test's Agama profile adds; docs/research/branding.md saw the
same): Agama writes the profile's `extraRepositories` into the target's `/etc/zypp/repos.d/` as
plain repo files. It doesn't copy the ISO's own installation repos (decisions.md "Installer"). They point at
`:Core`, `:Gaming` and `:Kernel` directly. No package owns them, so an update can't change
them when `:Release` comes.

Conclusions (inferred, not tested):
- Any way that puts "Varanus" in the GRUB titles through `NAME` or `GRUB_DISTRIBUTOR` also
  moves new bootloader installs to `/EFI/varanus` and stops the fallback refresh. Varanus
  ships openSUSE's signed shim, so after a shim update the fallback would keep an old shim.
  That matters on firmware that loses its boot entries, and if SBAT ever revokes that shim.
- Only the `/etc/SUSE-brand` route changes the titles alone, and it needs a `VERSION` of 16.0
  or newer in a SUSE file that isn't ours (a hack).
- A replacement release package doesn't need to copy the list by hand: `%include` of
  `weakremovers.inc`, kept current from the public URL (a `_service` or a daily sync like
  `tools/kmp-sync`).
- Agama product: with `product(Varanus)` provided, the product file could say
  `base_product: Varanus`. Whether OBS home repos expose a `product:` solvable for it is not
  checked.
- Changing `ID` can break tools that test for `opensuse-tumbleweed`; Aeon keeps it in
  `ID_LIKE`. Not checked which tools look.

Options to weigh before a proposal (the user's call, with the `varanus-repos` question):
1. `varanus-release` replacing `openSUSE-release` (as Aeon-release does: own os-release and
   product file, `%include` of Factory's `weakremovers.inc`). The EFI directory and fallback
   points above apply unless `NAME`'s first word stays "openSUSE".
2. A `_link` to Factory's `000release-packages` with a patch for the os-release text, rebuilt
   in `:Core` (keeps everything else; a multibuild of five products to trim, and a patch that
   breaks when staging-bot changes the spec).
3. Keep `openSUSE-release`; set only the visible names elsewhere (issue, Plymouth, About page,
   GRUB titles via `GRUB_DISTRIBUTOR` with the EFI points above), leaving os-release as
   Tumbleweed's (GeckoLinux).
4. Keep `openSUSE-release`; a Varanus package writes `/etc/os-release` as a file and restores
   it from a file trigger after each `openSUSE-release` update (Lyra). `rpm -V` reports the
   changed symlink; the EFI points apply if `NAME` changes.

## Product solvable, tools that read `ID`, shim scripts (2026-12-23)

Tumbleweed 20261222 containers. Scripts: `tests/release/product-solvable.sh`,
`tests/release/id-scan.sh` (run lines in their headers). Rest read by hand
(`rpm -q --scripts`, `rpm -qp --provides`). Both scripts were rerun on 2026-12-23 (same
snapshot) with the same results. `product-solvable.sh` now also builds a control package
with only `product(Plain)`: `zypper se -t product` finds nothing for it (exit 104).

| Question | Result |
|----------|--------|
| Does a plain createrepo_c repo give a `product:` solvable? | Yes, when the package provides `product() = Varanus` (with `product(Varanus)`, `product-label()`, `product-cpeid()`): `zypper se -t product` lists `Varanus` (noarch) and `zypper in -D -t product Varanus` resolves. `product(Varanus)` alone gives no product |
| Aeon-release provides besides the list | `product() = Aeon`, `product(Aeon)`, `product-label()`, `product-cpeid()`, `product-url(releasenotes)`, `product-endoflife()`, `product-update() = dup`, `system-installation() = Aeon`, `distribution-release`, `suse-release(-oss)`. Files: os-release pair and `Aeon.prod` only: no vendors file. The spec adds about 70 `weakremover()` lines of its own besides `%include %{SOURCE100}` |
| `openSUSE-release`'s vendors file | `/etc/zypp/vendors.d/00-openSUSE.conf`: `vendors=openSUSE,obs://build.opensuse.org/openSUSE:Factory,SUSE,SUSE LLC <https://www.suse.com/>` |
| Factory's list | `weakremovers.inc` rev 4471, 3,082,011 B, only `# <release>` comments and `Provides: weakremover(...)` lines |
| Licenses (`rpm -qp --qf '%{LICENSE}'`, spec headers read 2026-12-23) | `openSUSE-release` is `BSD-3-Clause`, Aeon-release `GPL-2.0-or-later`. Both spec headers give the spec file the package's license. `weakremovers.inc` has no license header |
| Tools that test os-release | `dkms` uses `ID_LIKE`'s first word (`opensuse*` → `/updates`). Only `fastfetch`, `distrobox-generate-entry`, `libKF6UserFeedbackCore` and Agama's `y2erb.rb` contain `opensuse-tumbleweed` (names, logos; inferred from strings) |
| When shim updates the bootloader | `%post` flags `/run/update-bootloader/reinit`; `%posttrans` runs `update-bootloader --reinit`, which calls `shim-install` (the fallback test of `NAME` `openSUSE*` is in `/usr/lib/bootloader/grub2-efi/install`) |
| `openSUSE-repos-Tumbleweed` | `ris` service `/usr/share/zypp/local/service/openSUSE/`; `%post` renames old plain repo files to `.rpmsave`; `%posttrans` `ZYPP_READONLY_HACK=1 zypper addservice`; `%postun` removes the service on erase; uses `/etc/zypp/vars.d/DIST_ARCH` |

Used by openspec/changes/archive/2026-12-24-add-release-package/design.md.

## First build of varanus-release (2026-12-23)

`tools/release-sync` (Factory revision 4471) filled `release/weakremovers.inc`; `tools/local-build
release` built `varanus-release-20261223-0.noarch.rpm`, rpmlint clean. Compared with the published
`openSUSE-release` 20261222-4470.1 in a throwaway Tumbleweed container (`rpm -qp --provides`,
`sort -u`, `comm`): 67,028 `weakremover()` provides each, none only on one side. The other provides
are D1's (design add-release-package). `tests/release/sync-test.sh` covers the tool's refusals:
18 pass.

## Install and swap (2026-12-23)

Tumbleweed 20261222 container image with `openSUSE-release`, repos as of 2026-12-23, the local
`varanus-release-20261223-0` rebuilt from its source RPM with our OBS vendor. Run:
`docker run --rm -v "$PWD/build-out/release:/rpms:ro" -v "$PWD/tests/release:/t:ro"
opensuse/tumbleweed bash /t/install-test.sh` (50 pass, 0 fail). The swap variants were run by
hand in the same image (a stand-in `needs-release` 1, then 2 with `Requires: varanus-release`).

| Question | Result |
|----------|--------|
| Plain `zypper -n dup` swap, `Conflicts: distribution-release` only | Stops, exit 4. Solution 1 is "deinstallation of product:openSUSE"; `-n` answers cancel |
| Same with `Obsoletes: openSUSE-release` | Stops, exit 4: solution 1 is "install product:Varanus from vendor obs://build.opensuse.org/home:johnny_swingdice replacing product:openSUSE from vendor openSUSE", a vendor change dup doesn't make |
| Same with `--allow-vendor-change`, or the package's vendor set to `openSUSE` (control) | Still stops, exit 4: the installed `product:openSUSE` loses its release package, and dup keeps it because repo-oss has it ("deinstallation of product:openSUSE", "break product:openSUSE") |
| `Obsoletes: product:openSUSE` | rpmbuild refuses it ("Illegal char ':'", "Only package names are allowed in Obsoletes") |
| `zypper -n in --force-resolution varanus-release` (Conflicts only) | Swaps: 1 new package, 1 removed, exit 0. `baseproduct` survives the erase as our packaged symlink (no `%posttrans` needed) |
| `zypper -n dup --force-resolution` | Swaps too, but takes solution 1 for every problem of a full dup (not chosen) |
| Plain `zypper -n dup` after the swap, first build | Stops, exit 4: "the installed product:Varanus-20261223-0.x86_64 does not belong to a distupgrade repository". `Varanus.prod` said arch `x86_64` and vendor `Varanus OS`; the repo's product takes the package's (noarch, OBS vendor). `openSUSE.prod`'s vendor `openSUSE` equals its package's |
| Same after the fix (`.prod` vendor from the build's `%vendor`, arch `noarch`) | exit 0; `needs-release` 2 taken, `openSUSE-release` not brought back, `zypper products -i` shows only `Varanus`, base |
| Our OBS vendor | Published RPMs carry `obs://build.opensuse.org/home:johnny_swingdice` (the home project, not `:Core`; `varanus-base` 0.5.0 from the mirror). A local build has none |
| os-release, login texts | D2's fields; no `VERSION`; "Tumbleweed" only in `ID_LIKE`; `10-varanus.issue` greets with Varanus OS |
| `00-openSUSE.conf` | Same content as `openSUSE-release`'s, owned by `varanus-release` only after the swap |
| `dkms` | Its own `distro_version` and `override_dest_module_location` give `opensuse-tumbleweed opensuse suse` and `/updates` (control: `ID` alone would give `/kernel`) |
| Release consumers | `zypper in -f aaa_base` (`distribution-release`) and `zypper in openSUSE-repos-Tumbleweed` (`suse-release`) succeed; `openSUSE-release` stays out |
| Dropped packages | `boost-license1_56_0` (on the list, no version), installed from a repo that is then removed: the forced switch keeps it, the next plain `zypper -n dup` removes it. Control `orphan-keep` (not on the list) stays |
| Vendor group | `zypper up` takes a package from `openSUSE` to `obs://build.opensuse.org/openSUSE:Factory` with no question; control: `openSUSE` to our OBS vendor is not taken |

What this means: no rpm tag on our side makes a plain `zypper dup -n` swap a system that has
`openSUSE-release`. The user chose (2026-12-23) the one-time `zypper -n in --force-resolution
varanus-release`, with Conflicts only. Only systems installed before the package have
`openSUSE-release` (test VMs); new installs never get it (design D7).

## EFI fallback refresh (2026-12-23)

Tumbleweed container image, repos as of 2026-12-23 (shim 16.1-4.3, rpm 4.20.1-12.2, libzypp
17.38.19, zypper 1.14.103), the local `varanus-release-20261223-0`. Run:
`docker run --rm --tmpfs /boot/efi -v "$PWD/build-out/release:/rpms:ro" -v
"$PWD/tests/release:/t:ro" opensuse/tumbleweed bash /t/efi-fallback-test.sh` (40 pass, 0 fail).
The real `update-bootloader --reinit` can't run in a container: with no EFI variables it calls
`shim-install --removable --no-nvram`, and `grub2-probe` fails on tmpfs ("failed to get canonical
path of `tmpfs'"). A stub `/sbin/update-bootloader` stands in. It copies the new `shim.efi` to
`EFI/varanus/` and leaves `EFI/boot/` alone, as reinit does under the name `varanus`. Task 6.3
covers the real one in a VM.

| Question | Result |
|----------|--------|
| shim's scriptlets | `%post` flags `/run/update-bootloader/reinit` only when `/etc/sysconfig/bootloader` has `LOADER_TYPE=grub2-efi`. `%posttrans` then runs `/usr/libexec/grub2-instdev-fixup.pl` if present (not installed with `grub2-x86_64-efi` here) and `/sbin/update-bootloader --reinit`. `/sbin/update-bootloader` is its own symlink to `pbl`, not under a `/sbin` link |
| Order, `zypper in -f shim` (zypper's default, one rpm call per package) | `update-bootloader --reinit` first, then our trigger. libzypp runs the trigger with the deferred post-transaction scripts, not at the end of shim's rpm call |
| Order, `ZYPP_SINGLE_RPMTRANS=1` | Same: zypper prints shim's posttrans, then "Executing triggerin script for: varanus-release" |
| Order, shim plus `after-shim` (`Requires(pre): shim`, installed after it) | Same: the fallback is the new shim, so the trigger ran after the reinit |
| Control: a transaction without shim | The trigger doesn't fire; a stale fallback stays |
| Script on fake trees (`VARANUS_ESP`, `VARANUS_EFI_SRC`) | Stale openSUSE shim: replaced by `EFI/varanus/shim.efi`, with `fallback.efi` and `MokManager.efi`; no temporary file left. Current: no change, no output. Foreign fallback: untouched. Missing `EFI/boot`: not made. No ESP, or no `EFI/varanus`: nothing. Failed rename: says so, exit 0, old fallback whole |
| ESP found without `VARANUS_ESP` | `/boot/efi` on another device than `/boot` (the tmpfs) is taken as the ESP |

What this means: the risk noted when D5 was written (zypper's per-package rpm calls firing the
trigger before the deferred `%posttrans`) doesn't happen with rpm 4.20 and libzypp 17.38. The
trigger stays as designed.

## Published in `:Core` (2026-12-23)

`obs/packages/varanus-release.meta.xml` applied (`tools/tw osc meta pkg -F ...`); OBS synced
`release/` from main (a7368ed) and built `varanus-release-20261223-1.1` (noarch, vendor
`obs://build.opensuse.org/home:johnny_swingdice`). From a Tumbleweed container with the
published `:Core` repo (`x86_64_v3`) added: `zypper -n se -s -t product -r core` lists
`Varanus`, product, `20261223-0`, noarch. So the repo offers a selectable `product:Varanus`,
as the plain createrepo_c repo did (`tests/release/product-solvable.sh`). Whether Agama
selects it from an extra repository is task 6.1.

## Daily sync on GitHub (2026-12-23)

`.github/workflows/release-sync.yml`, run by hand (`gh workflow run release-sync.yml`) after
the push of 1028d93:

| Run | Result |
|-----|--------|
| 51434624912 | Factory revision 4472, 67,028 to 67,030 lines (+2, -0). Committed 45f4070 to main (`release/weakremovers.inc`, a `.changes` entry by github-actions[bot]; Version stays 20261223, the same day) |
| OBS after that push | Source rev 2, `weakremovers.inc` md5 equals 45f4070's; built `varanus-release-20261223-2.1` |
| 51435084466, right after | "list unchanged (67030 lines)", changed=0, no commit |

Not seen yet: a scheduled (cron) run. It uses the same job.

## `varanus-repos`: zypp variable, key trust, Agama's repo settings (2026-12-23)

Task 4.1 of `openspec/changes/archive/2026-12-24-add-release-package`. Run from the repo root (log in
`build-out/repos-service-test.log`):

    docker run --rm -v "$PWD/tests/repos:/t:ro" opensuse/tumbleweed bash /t/service-test.sh

Setup: local createrepo_c repos signed with throwaway GPG keys stand in for the OBS repos and
key (packages signed with `rpmsign`, `repomd.xml.asc` and `repomd.xml.key` as OBS publishes).
A `ris` service at `/usr/share/zypp/local/service/varanus/` is added and refreshed with the
same commands as `openSUSE-repos-Tumbleweed`'s `%posttrans`. Its repo URL is
`dir:/srv/${varanus_repo_dir}/core`, with `x86_64_v3` in `/etc/zypp/vars.d/varanus_repo_dir`,
and `gpgkey="file:///usr/lib/rpm/gnupg/keys/gpg-pubkey-<id>-<created>.asc"`.

| Case | Result |
|------|--------|
| `.repo` file the service writes | `baseurl=dir:/srv/${varanus_repo_dir}/core`: the variable is kept, not expanded |
| `zypper lr -u` | `dir:/srv/x86_64_v3/core` |
| Variable set to `x86_64_v4`, no service refresh | `lr -u` shows `.../x86_64_v4/core` at once; the refresh takes the v4 repo's package |
| Same, after `zypper refs` | Same URL; the file still holds the variable |
| A variable in `/usr/etc/zypp/vars.d/` only (libzypp 17.38.19) | Not read: `lr -u` shows `${...}` unexpanded. `openSUSE-repos-Tumbleweed` ships its `DIST_ARCH` in `/etc/zypp/vars.d/` |
| First `zypper -n ref`, key only in `/usr/lib/rpm/gnupg/keys/` | Exit 4. zypper reads the key from the `gpgkey` file and asks "New repository or package signing key received" (fingerprint, `Rpm Name: gpg-pubkey-<id>-<created>`); `-n` rejects it. Key not in the rpm database after |
| Same after `rpm --import` of the key file | Exit 0, no question; installing a package from the repo: exit 0, no question |
| Repo signed by another key, same `gpgkey` line | Exit 4, with the trust question for that key; it is not imported |
| `rpm --import` in `%post`, in `%posttrans`, `rpmkeys --import` in `%post` (package installed by zypper) | All three: scriptlet exit 1, "can't create transaction lock on /usr/lib/sysimage/rpm/.rpm.lock (Resource temporarily unavailable)", key not imported (zypper exit 0) |
| `/usr/sbin/import-openSUSE-build-key` run after zypper exits | Exit 0, imports our key; the next `zypper -n ref -f` asks no question |

`openSUSE-build-key` (1.0-69.1) is how Tumbleweed solves this. Its `%post` writes the trigger file
`/var/lib/openSUSE-build-key/imported`, then enables and starts
`openSUSE-build-key-import.timer` (`OnUnitActiveSec=5min`). The timer's service runs
`import-openSUSE-build-key`. That script exits while `/run/zypp.pid` is set and runs
`rpm --import` on each `/usr/lib/rpm/gnupg/keys/gpg-pubkey-*.asc` that isn't in the rpm
database (all keys there since 2026-01-16, per its changelog). It disables the timer once every
import has worked.

Agama's plain repo files, read on the ISO Build6.2 install disk (Secure Boot on, `MIRROR=1`,
so the aliases are `mirror-varanus-*`; a throwaway overlay booted with no network):

| Setting | Value |
|---------|-------|
| File content | `[alias]`, `enabled=1`, `autorefresh=1`, `baseurl=` only (no `name`, `priority`, `keeppackages`, `gpgkey`) |
| `zypper lr -d` | Priority 99 (default), Autorefresh On, Keep Packages Off, GPG Check on, GPG Key URI empty |
| OBS key | `gpg-pubkey-017f0948-6b11fde0` already in the rpm database, from the profile's `gpgFingerprints` |

Conclusions:
- A `/etc/zypp/vars.d/` variable works in a `ris` repo URL. Changing it moves the repos at once,
  so the "Later CPU targets" requirement holds with one `repoindex.xml` for every target.
- `gpgkey=file://` alone doesn't stop the key question. The key has to be in the rpm database.
  A package can't put it there from its own scriptlets.
- User's choice (2026-12-23): `varanus-repos` ships the key in `/usr/lib/rpm/gnupg/keys/`, and
  its `%post` arms `openSUSE-build-key`'s importer the way that package's own `%post` does.
  Agama installs have the key already. The importer covers other paths (a converted
  Tumbleweed, a new key file in an update). The timer itself (systemd, the 5-minute interval)
  isn't checked in a container. In the VM (task 6.1) it didn't fire until `%post` also
  started its service: see "Installed system checks, Secure Boot on and off".
- The service's repos get Agama's settings: enabled, autorefresh, default priority, keep-packages
  off. Unlike Agama's files, they also get a name.
- Variable expansion works on the URL string, so an `https://` URL behaves as `dir:` did here
  (inferred here, confirmed by the install test below).

## `varanus-repos` install test (2026-12-23)

Task 4.3. Run from the repo root after `tools/local-build repos` (log in
`build-out/repos-install-test.log`; needs network for the OBS refresh):

    docker run --rm -v "$PWD/build-out/repos:/rpms:ro" -v "$PWD/tests/repos:/t:ro" \
      opensuse/tumbleweed bash /t/install-test.sh

The test rebuilds the local source RPM with our OBS vendor as 0.1.0, and as 0.1.1 with Core
moved to `.../Core:/Next/`, Kernel dropped and a repo `extra` added. It runs in two phases.
Phase 1 is an Agama install: Agama's three plain files are present and the key is trusted.
Phase 2 is a converted Tumbleweed: the package is erased, the key is removed from the rpm
database, and the package is installed again. Result: 55 pass, 0 fail.

| Case | Result |
|------|--------|
| Phase 1: `zypper in varanus-repos` | Exit 0. `zypper ls` lists `varanus`; `varanus:core`, `:gaming`, `:kernel` listed once each at the OBS `x86_64_v3` URLs |
| Agama's plain `varanus-*.repo` files | All three moved to `.rpmsave`, their aliases gone from `lr`; the stock `repo-*.repo` files untouched |
| `.repo` file the service writes | Keeps `${varanus_repo_dir}`; `gpgkey=file:/usr/lib/rpm/gnupg/keys/gpg-pubkey-017f0948-6b11fde0.asc` (zypp writes `file:///` as `file:/`) |
| Phase 2: install with the key not in the rpm database | Exit 0; `%post` writes the importer's trigger file; key still not in the database after |
| Refresh before the import (control) | Exit 4, "New repository or package signing key received" |
| `import-openSUSE-build-key`, run as the timer would | Exit 0, "Importing gpg-pubkey-017f0948-6b11fde0" |
| `zypper -n ref` of the three real OBS repos after it | Exit 0, no key question; `lr` shows `(r ) Yes` for all three |
| A `dir:` repo signed by another key, same `gpgkey` line | Refresh fails; that key is not imported |
| `x86_64_v4` in `/etc/zypp/vars.d/varanus_repo_dir` | All three `https://` URLs point at `x86_64_v4` at once |
| `zypper up varanus-repos` to 0.1.1, `varanus:gaming` disabled by the user before | Exit 0. Core at the new URL; `varanus:kernel` and its file removed; `varanus:extra` added; Gaming still disabled, Core still enabled; the variable file unchanged |
| `zypper rm varanus-repos` | Exit 0. Service, its repos and repo files, the service file, the variable file and the key file are gone. The imported key stays in the rpm database |

Not covered in a container: the import timer under systemd (task 6.1) and the first
`zypper -n ref` on a VM installed from the ISO (task 6.1). In phase 1 a plain file whose key
isn't trusted makes `zypper in` exit 106 (repos skipped). That can't happen after an Agama
install, which trusts the key from the profile.

## Watching our OBS key (2026-12-23)

Task 4.4. `tools/vendor-keys-check` now also checks the key `varanus-repos` ships
(`OWN_KEYS`), daily in `vendor-keys.yml` (weekly until 2026-12-26). The key is `0D985E0046888A1368D57B7092F2ED99017F0948`
(RSA 4096), created 2026-12-03 and expiring 2029-02-10. `tests/installer/vendor-keys-test.sh`
(19 pass) covers it: passes as shipped; fails with `--days 3000` (expiry), under a file name
rpm wouldn't give it, and with Brave's key in its place (not the pin, OBS's key not shipped,
the repos signed by an unshipped key).

Open, not verified: OBS extends a project key before it expires, and the key's creation time
(so rpm's name `gpg-pubkey-017f0948-6b11fde0`) stays the same. The check then fails with
"the vendor's copy expires ...: refresh the key file". `openSUSE-build-key`'s importer skips a
key whose name is already in the rpm database, though, so it wouldn't bring the extended key
into an installed system. Whether rpm 6 or libzypp replace an expired trusted key with the
extended copy from the `gpgkey` file has to be tested before 2029-02-10, with a throwaway key
extended by hand.

## VM install with the service, from the mirror (2026-12-24)

Task 5.4, design D8. `tests/installer/agama-vm-test.sh` on the stock Agama ISO
(agama 25+727) with `varanus-installer` 0.2.9 (`base_product: Varanus`), Secure Boot on:

    TW_MIRROR=https://ftp.fau.de/opensuse MIRROR=1 \
      LOCAL_RPMS="build-out/base build-out/release build-out/repos" tests/installer/agama-vm-test.sh

Result: 195 pass, 0 fail (log `build-out/vm/agama-5.4b.out`, disk `build-out/vm/agama-run/`).

- The test's mirror setup: Agama takes the profile's repos as `mirror-varanus-*`, and a
  test-only post script (`test-mirror`, listed before `varanus-post`) runs
  `zypper --root /mnt -n modifyrepo -d` on `varanus:core`, `varanus:gaming` and `varanus:kernel`.
  Agama ran it before `varanus-post` (it logs whether `/var/log/varanus-post.log` exists yet).
  On the installed system the three service repos are present and disabled; the enabled
  Varanus repos are the three mirror repos and `varanus-local`; neither after the install nor
  after `zypper -n refresh` is there a cache of a `varanus:*` repo. Post step 6's zypper
  refreshed Brave's repo and the `openSUSE` service's repos only. In a container the same
  `modifyrepo -d` keeps the repos disabled across `zypper refresh-services varanus`.
- Agama picks the base product from an extra repo: the journal has "Selecting base product:
  Varanus" and `job: install product:Varanus-20261223-0.noarch`, from the profile's Core repo,
  then installs `varanus-release` (from `varanus-local`, as it was the newer build at
  priority 90). `openSUSE-release` appears only as a candidate in Tumbleweed's oss repo. So
  D7's fallback is not needed. The other 6.1 checks on the installed disk are still to do.
- Bug found and fixed: post step 4c removed every `varanus-*.repo`, which included the test's
  `varanus-local.repo` (and would include a user's own repo with such a name). It now removes
  only `varanus-core`, `varanus-gaming` and `varanus-kernel`, as `varanus-repos`' `%post`
  does; `tests/installer/post-repos-test.sh` covers it (14 pass).
- `tests/installer/mirror-repos.py` takes its default projects from `repos/repoindex.xml`.
- A first run without `TW_MIRROR` failed before the install: `download.opensuse.org` listed an
  oss `appdata.xml.gz` that its mirrors didn't have yet (404, "not found on medium"). Agama then
  reset its resolvables and reported "Failed to find the product Varanus", which says nothing
  about the product itself. The test went on to `agama install` despite Agama's 3 issues, and
  its log bundle was empty (45 bytes).

## Installed system checks, Secure Boot on and off (2026-12-24)

Task 6.1. `tests/release/vm-release-check.sh`, run by `tests/installer/agama-vm-test.sh` after
the first boot (it can also run alone on a kept disk). Stock Agama ISO (agama 25+727) with
local `varanus-installer` 0.2.9; local `varanus-base` 0.9.0, `varanus-release` 20261223,
`varanus-repos` 0.1.1 via `varanus-local`:

    [SECUREBOOT=0] TW_MIRROR=https://ftp.fau.de/opensuse MIRROR=1 \
      LOCAL_RPMS="build-out/base build-out/release build-out/repos" tests/installer/agama-vm-test.sh

| Check | Secure Boot on | Secure Boot off |
|-------|----------------|-----------------|
| Whole run | 222 pass, 0 fail (`build-out/vm/agama-6.1-sb.out`) | 166 pass, 0 fail (`build-out/vm/agama-6.1-nosb.out`) |
| `hostnamectl` | Operating System: Varanus OS | same |
| `agetty --show-issue` | "Welcome to Varanus OS - Kernel 7.3.10-1-default (tty1)." | same, kernel 7.3.8-1-cachyos |
| `zypper products -i` | `Varanus` only, base; no `openSUSE-release` | same |
| `grub.cfg` | 4 kernel entries "Varanus OS, with Linux ..."; no title names openSUSE or Tumbleweed; screenshot checked by eye | same |
| ESP | `EFI/boot`, `EFI/varanus` (shim.efi, grub.efi, MokManager.efi, shim.non-nx.efi); no openSUSE directory | same |
| `efibootmgr` | `varanus-secureboot` (`\EFI\varanus\shim.efi`) is BootCurrent, plus `varanus-secureboot-non-nx`; no openSUSE entry | same |
| `zypper ls` / repo files | service `varanus` (ris); `varanus:core`, `:gaming`, `:kernel` once each, `service=varanus`; no plain `varanus-*.repo`; no other file points at our OBS project | same |
| Post script timing | Agama had written the profile's repo files (`mirror-varanus-*`) and the service's when `varanus-post` ran | same |
| Key import (below) | key back after 311 s; `zypper -n refresh -f` of 8 repos: exit 0, no question | 309 s; same |

Key import: `rpm -e gpg-pubkey-017f0948-6b11fde0`, then a forced refresh of `mirror-varanus-core`
fails on the key (exit 4, the control). Then `rpm -U --force --nosignature` of the
`varanus-repos` RPM, and the rpm database is polled every 15 s for 10 minutes.

- **Bug found and fixed (`varanus-repos` 0.1.1).** With 0.1.0 (the kept 5.4 disk, Secure Boot
  on) the key never came back: the timer was enabled and active, but `systemctl list-timers`
  showed NEXT `-`. `openSUSE-build-key-import.timer` has only `OnUnitActiveSec=5min`, which
  counts from the service's last start. The service is disabled (no preset), so after a boot
  it hasn't run, and the timer never fires. `openSUSE-build-key`'s own `%post` arms it the same
  way, so Tumbleweed has the same gap (inferred from its scriptlet, not tested on Tumbleweed).
  0.1.1's `%post` also runs `systemctl start --no-block openSUSE-build-key-import.service`.
  In the VM that run came during `rpm -U` and failed on rpm's lock ("key 1 import failed"),
  which keeps the trigger file. The timer fired 305 s later, imported the key, and the
  importer disabled the timer. The service run within zypper exits early ("zypper is
  running"), and the timer then retries in the same way (inferred from the script).
- A plain `zypper -n refresh` with cached metadata checks no signature, so it passed with
  the key missing. The check uses `refresh -f`, and skips `varanus-local`, the test's
  unsigned repo, which asks for its own reason.
- After the reinstall the service's repos stay disabled and uncached (MIRROR=1): the
  `refresh-services` in `%posttrans` keeps the user's choice.
- `tests/repos/install-test.sh` with 0.1.1: 56 pass. Its update case now builds one version
  past the built one (`<version>.1`), not a fixed 0.1.1.

## Updates on the installed system (2026-12-24)

Task 6.2, on the Secure Boot 6.1 disk (Tumbleweed repos live, Varanus repos from the mirror):

    W=build-out/vm/agama-run CODECS=0 BOOT=1 KEEP=0 tests/varanus-firstboot/vm-update-test.sh

Result: 0 fail (`build-out/vm/release-update-sb.out`). `zypper -n up` upgraded 68 packages and
`zypper -n dup` had nothing to do. Both exited 0 with no key question, and no installed package
changed vendor. Afterwards `/usr/lib/os-release` was unchanged (Varanus OS),
`varanus-release` 20261223-0 was kept with no `openSUSE-release`, Varanus was still the only
(base) product, and `zypper verify` passed. `CODECS=0` skips the Packman codec checks, since
no codecs offer ran on this disk.

## EFI fallback in a VM (2026-12-24)

Task 6.3, on both 6.1 disks (shim 16.1-4.3, `varanus-release-20261223-0`, kernel
7.3.8-1-cachyos), with no VM running:

    tests/release/vm-fallback-test.sh > build-out/vm/fallback-test-sb.out 2>&1
    SECUREBOOT=0 tests/release/vm-fallback-test.sh > build-out/vm/fallback-test-nosb.out 2>&1

Result: Secure Boot on 23 pass, off 23 pass, 0 fail.

No older shim could be had. `download.opensuse.org/history/` keeps snapshots from 2026-11-30
on, and each one has shim 16.1. `shim-16.1-4.2` (history 20261201) and `-4.3` ship the same
signed binaries (sha256 `5b241af1...` for `shim.efi`). The stand-in for "the previous shim" is
the package's other openSUSE-signed binary. `shim.efi` is the NX build (the same as
`shim.nx.efi`), and `shim.non-nx.efi` is a different file (`31456bbe...`, the same as
`shim-opensuse.efi`). Both carry the CA string and both boot. The test copies the non-NX build
over `EFI/varanus/shim.efi` and `EFI/boot/bootx64.efi`, and appends bytes to `EFI/boot/fallback.efi`
and `MokManager.efi`.

| Check | Result |
|-------|--------|
| After the install | `EFI/boot/bootx64.efi`, `fallback.efi`, `MokManager.efi` are the package's; `EFI/varanus/boot.csv` is `shim.efi,varanus-secureboot`; NVRAM has `varanus-secureboot` (`shim.efi`) and `varanus-secureboot-non-nx` |
| `zypper -n in -f --repo openSUSE:repo-oss shim` | Exit 0. The real `update-bootloader --reinit` put `shim.efi` back in `EFI/varanus`, then our trigger printed "refreshed" and copied it to the fallback, with `fallback.efi` and `MokManager.efi` from the package. No temporary file left; the journal has the line under `varanus-efi-fallback` |
| `--repo` | Without it zypper exits 106: the refresh of agama-vm-test.sh's unsigned `varanus-local` stops at "unsigned, Continue?" (shim still installs) |
| Every `Boot####` deleted, reboot | OVMF made its auto entries again and started `Boot0002 "UEFI Misc Device"` (the disk). shim found `fallback.efi`, which made `varanus-secureboot` (`\EFI\varanus\shim.efi`) from `boot.csv` and booted it with no extra reset (`BootCurrent` stayed 0002). Secure Boot still on (or off); the system was "running" |
| `update-bootloader --reinit` after | `varanus-secureboot-non-nx` back (fallback.efi only makes the `boot.csv` entry); the fallback still current |

## Published ISO install (2026-12-24)

Task 6.4. After the push (user OK), OBS published `varanus-base` 0.9.0-1.1,
`varanus-installer` 0.2.9-1.1 and `varanus-repos` 0.1.1-1.1 in `:Core`. The ISO didn't rebuild
by itself: it was rebuilt after `tools/tw osc rebuild home:johnny_swingdice:Varanus:Images
agama-installer:Varanus_KDE x86_64_v3 x86_64` (Build6.4, which carries `varanus-installer`
0.2.9; Build6.3 from 2026-12-23 still had 0.2.8). The mirror's `Core` was refreshed
(`tests/installer/mirror-repos.py Core`). `Kernel` and `Gaming` stay at 2026-12-20, because xone
has no KMP for kernel-cachyos 7.4. No local RPMs, so every Varanus package came from the signed
published repos.

    MIRROR=1 ISO=build-out/vm/varanus-iso/6.4/varanus-installer*.iso tests/installer/agama-vm-test.sh \
      > build-out/vm/agama-6.4-sb.out 2>&1
    SECUREBOOT=0 MIRROR=1 ISO=build-out/vm/varanus-iso/6.4/varanus-installer*.iso \
      tests/installer/agama-vm-test.sh > build-out/vm/agama-6.4-nosb.out 2>&1

| Run | Result |
|-----|--------|
| Secure Boot on | 228 pass, 0 fail |
| Secure Boot off | 172 pass, 0 fail |
| Release checks (both) | Varanus is the only (base) product, Varanus OS in `hostnamectl`, all 4 kernel entries "Varanus OS, with Linux ...", booted through `varanus-secureboot`, the import timer put our key back after 309 s (on) and 310 s (off), `zypper -n refresh -f` asked nothing |
| GRUB screenshots (`boot2-grub.png`), checked by eye | Varanus theme; titles as above; kernel-cachyos highlighted as the default |
