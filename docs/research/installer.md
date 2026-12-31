# Installer: Agama vs Calamares (checked 2026-12-10)

Decision: decisions.md "Installer": Agama (settled 2026-12-10 from this note).

What the installer must do (decisions.md): install without patterns and with Requires only;
add the Varanus OBS repos with their signing key; keep Tumbleweed's btrfs + snapper
root-on-snapshot, SELinux and bootloader setup; add zstd compression; put the first user in
the gaming groups; and queue the kernel-cachyos MOK cert with the password the user just
set ("kernel-cachyos MOK enrollment").

## Agama

Run it yourself (host, QEMU/KVM + OVMF, needs network, 20 min to 2 h):
`tests/installer/mirror-repos.py && MIRROR=1 tests/installer/agama-vm-test.sh` (`SECUREBOOT=0` for
plain UEFI; without `MIRROR=1` it uses OBS directly; `RESUME=1` re-attaches
to a run whose VM is still installing). Logs in `build-out/vm/agama-run/`.

Image: the stock Agama installer from `systemsmanagement:Agama:Release`, unmodified:
https://download.opensuse.org/repositories/systemsmanagement:/Agama:/Release/images/iso/agama-installer.x86_64-openSUSE.iso
(`agama-installer.x86_64-25.0.0-openSUSE-Build7.34.iso`, created 2026-11-19, sha256
`beda98e626ed05f024d829c5fe36c03c746989d2282b839a92319fef0f656bde`). It carries
`agama-25+727.31ebf67f3-167.8` and `agama-products-opensuse-25+690.c5cb3b637-94.1`.

How the test drives it:
- Runs 1 to 10 (2026-12-10 to 2026-12-12) describe the prototypes below. Since then the
  files are the `varanus-installer` package (`installer/varanus.yaml`, `profile.json`,
  `varanus-post.sh`), and the test installs that RPM in the live system and starts its
  profile unit ("varanus-installer package" below).
- A second disk labelled `OEMDRV` holds `autoinst.json`. Agama loads it by itself at boot.
  Its only content is a pre script that lets the test's ssh key in, so nothing else is set.
- Over ssh: `tests/installer/varanus-product.yaml` goes to
  `/usr/share/agama/products.d/varanus.yaml` (what a Varanus image would ship), then
  `agama config load` of the "image" profile (product Varanus, `software.onlyRequired`,
  the three OBS repos as `extraRepositories` with `gpgFingerprints`, a post script), then
  the first user as a separate load, the way the web UI sets it. Then `agama install`.
- The post script `tests/installer/varanus-post.sh` (`chroot: false`) reads the first user
  from `agama config show`, adds them to `gamemode` and `lact`, and queues the
  kernel-cachyos cert with `mokutil --import`, using that user's password. Since
  2026-12-12 it also sets the default boot kernel (below, "Locale and default boot").
- Power off, boot the disk with the same UEFI variables, answer MokManager with the
  user's password, then check the installed system over ssh. Under Secure Boot the test
  reboots once more and expects kernel-cachyos.

Findings while setting it up:
- Product file: agama-web-server stops at start-up when a product has no `icon:`.
  `default.svg` (agama-web-ui's neutral logo) works.
- Product YAML covers what we need: `mandatory_patterns: []` plus an explicit
  `mandatory_packages` list, `boot.default_efi_bootloader`, per-volume `mount_options`
  (`compress=zstd:1`), and the btrfs snapshot and subvolume layout.
- `agama config show` prints the first user's password in plain text when it was set
  unhashed, as the web UI does. A post script can therefore queue the MOK cert with
  it, and the password never has to be asked for twice.
- Download speed: `download.opensuse.org` hands home-project files to
  `downloadcontent2.opensuse.org` (home projects are not mirrored), which served 37-40 KB/s
  on 2026-12-10 to the VM and to the host alike. The limit is per connection: four parallel
  range requests got about 210 KB/s together. zypp fetches one file over one connection, so
  the 227 MB kernel-cachyos RPM alone takes about 95 min. A real installer image should
  carry our packages, or the repos need a faster host. For the test,
  `tests/installer/mirror-repos.py` copies the repos with 16 ranges per file (6.6 min on
  2026-12-10) and `MIRROR=1` serves the copy to the VM.
  2026-12-21, IPv4 only: the same server gave 21 to 27 MB/s per connection
  (docs/research/mirrors.md "Our OBS repos"), so the ISO keeps installing from the repos.

### Results (Secure Boot on, 2026-12-10)

Run 2026-12-10, `MIRROR=1`, product package list as in `varanus-product.yaml` at that
date (NetworkManager, kernel-cachyos, kernel-default, lact, openssh-server,
sudo-policy-wheel-auth-self, varanus-base; no patterns). Output: `build-out/vm/agama-test.out`.

| Check | Result |
|---|---|
| OEMDRV `autoinst.json` picked up at boot | pass |
| Our product file and image profile load (`onlyRequired`, 3 repos with `gpgFingerprints`, post script) | pass |
| `agama install` | rc 0, 3 min with the mirror (500 packages) |
| First user created | **no**: journal `Failed to create first user: CommandFailed("User creation failed: exit status: 127")`; the target has no `useradd`. `agama install` still returns 0 and raises no issue |
| Post script reads the first user's plain-text password | pass |
| Post script queues the kernel-cachyos cert with that password (`mokutil --import`, password on stdin) | pass, 1 pending request |
| Post script adds the user to `gamemode`, `lact` | fail: the user doesn't exist (above) |
| Bootloader | classic GRUB 2.16 (`LOADER_TYPE="grub2-efi"`) from `boot.default_efi_bootloader: grub2`; `GRUB_DEFAULT=saved`, `saved_entry=openSUSE Tumbleweed` |
| First boot: MokManager, enroll with the user's password | pass (Secure Boot on, cert "OBS Project" enrolled) |
| Default boot entry | kernel-cachyos 7.3.8-1-cachyos |
| `systemctl is-system-running` | running |
| btrfs root on snapshot, snapper `root` config | pass (`@/.snapshots/1/snapshot`) |
| `compress=zstd:1` from the product's `mount_options` | **ignored**: fstab says `defaults`. Tumbleweed's own product file has no `mount_options`; the profile has `storage` ... `filesystem.mountOptions` (config.schema.json on the ISO) |
| SELinux | **off**: no `getenforce`, kernel command line ends in an empty `security=` |
| zypper, shadow (`useradd`, `usermod`, `passwd`) in the target | **missing** |
| Patterns installed | `patterns-glibc-hwcaps-x86_64_v3` only |
| `50-varanus.conf` (onlyRequires) | pass |

Why the base system is missing: Tumbleweed's Agama product (`tumbleweed.yaml` on the ISO)
gets it from patterns. `mandatory_patterns: [enhanced_base]`, `selinux` as a user pattern
with `selected: true`, and `mandatory_packages` NetworkManager, openSUSE-repos-Tumbleweed,
sudo-policy-wheel-auth-self; `default_efi_bootloader: systemd-boot`. With onlyRequired
and no patterns, nothing pulls in what those patterns hold. In current Tumbleweed:
- `patterns-base-base` Requires shadow, rpm, systemd, util-linux, procps, pam and the
  rest of the core; it only recommends zypper. `patterns-base-sw_management` Requires zypper.
- `patterns-base-enhanced_base` Requires openssh and recommends about 100 tools (sudo,
  less, vim, curl, firewalld, update-bootloader, ...).
- `patterns-base-selinux` Requires policycoreutils, selinux-policy, selinux-tools,
  selinux-policy-base, selinux-autorelabel. Unverified: whether Agama also needs the
  pattern *selected* to write `security=selinux` to the kernel command line.

Run 3 (2026-12-10, `LOCAL_RPMS=build-out/base`, varanus-base 0.6.0 with the base system,
SELinux and tools Requires; `/` mount options in the profile's `storage`): the profile
with `storage` loaded, but the install stopped for 2 h on a question. `allowUnsigned` on a
repo covers its metadata only: zypp still asks "Signature verification failed [6-File is
unsigned]" (class `packageProvideError`, Retry/Ignore) for each unsigned package, and
`agama questions answers` is refused once installing ("expected Configuring"). The test now
loads Ignore answers for the local packages before `agama install`.

Runs 4 to 7 (2026-12-10, `MIRROR=1 LOCAL_RPMS=build-out/base`, Secure Boot on, 6-10 min
each). The preloaded Ignore answers work: the unsigned local package installs without a
question.

| Check | Run 4 (base 0.6.0) | After the fixes below |
|---|---|---|
| First user created, in wheel, gamemode, lact | pass | pass |
| zypper, shadow in the target | pass | pass |
| `compress=zstd:1` on `/` (profile `storage`) | pass, fstab `compress=zstd:1` | pass |
| btrfs root on snapshot 1, snapper `root` config | pass | pass |
| MOK cert queued with the user's password, enrolled at first boot | pass | pass |
| SELinux | **disabled**, cmdline `security=` | enforcing (run 5) |
| Patterns installed | `patterns-glibc-hwcaps-x86_64_v3` only | the same (allowed, below) |
| snapper-zypp-plugin, grub2-snapper-plugin, btrfsmaintenance, purge-kernels-service, iproute2, hostname | missing (checked in run 5) | installed (run 6) |
| Tumbleweed repos in the target | **none**: only the four Varanus repos | `openSUSE` service from openSUSE-repos-Tumbleweed (run 7) |
| `zypper in` makes a pre/post snapshot pair | not possible (no Tumbleweed repos) | pass, `zypp(zypper)` (run 7) |

Run 7 (all fixes, 654 packages, install 5 min): 29 checks, 0 failures; output in
`build-out/vm/agama-test.out`.

What each fix is, and why it was needed:
- **SELinux.** Agama decides the LSM from the software selection, not from packages:
  `set_selinux_config` in `rust/agama-manager/src/actions.rs` (agama-project/agama,
  read 2026-12-10) writes the kernel argument `security=selinux` only when
  `IsPatternSelected("selinux")`, else `security=`. The journal shows `kernel_args:
  {"selinux": "security="}` in run 4. The product now has `mandatory_patterns: [selinux]`
  and the post script removes `patterns-base-selinux` and `patterns-base-minimal_base`
  afterwards (their contents are all Required by varanus-base, so they stay). Run 5:
  `security=selinux` in `GRUB_CMDLINE_LINUX_DEFAULT`, `SELINUX=enforcing`,
  `/etc/selinux/.autorelabel` set, `getenforce` Enforcing after boot, no selinux pattern left.
- **hwcaps pattern.** `patterns-glibc-hwcaps-x86_64_v3` (55 bytes, Requires glibc) is
  installed although nothing selects it. It Supplements `glibc and
  namespace:modalias(cpu:...)`, a hardware condition, and zypp applies those even with
  `onlyRequired`. Plain package Supplements are not applied: `grub2-snapper-plugin`
  Supplements `(grub2 or grub2-common) and snapper`, both installed, and stayed out.
  (Inferred from these runs; libzypp's solver flags not read.) The test allows it.
- **Snapshot and base tools.** Agama adds `snapper` itself (journal: "Selecting
  resolvable: snapper"), nothing more. Tumbleweed gets the rest from weak dependencies and
  patterns: snapper Recommends snapper-zypp-plugin, btrfsprogs Recommends btrfsmaintenance,
  patterns-base-bootloader Requires `(grub2-snapper-plugin if snapper)`,
  patterns-base-base Requires purge-kernels-service and Recommends iproute2 and hostname.
  varanus-base 0.6.0 now Requires them, the boot menu plugin as
  `(grub2-snapper-plugin if grub2-x86_64-efi)` and `(sdbootutil-snapper if sdbootutil)`.
- **Tumbleweed repos.** Agama doesn't write the product's `installation_repositories` into
  the target. Tumbleweed's product lists `openSUSE-repos-Tumbleweed` in
  `mandatory_packages`; it adds the `openSUSE` repo index service (repo-oss, repo-non-oss,
  repo-openh264, update-tumbleweed). Checked by hand on the run 6 disk: with it installed,
  `zypper in tree` works and snapper shows the pair `zypp(zypper)`. Our product now lists
  it too, and varanus-base Requires the capability `openSUSE-repos` (any flavor, e.g. the
  `-NVIDIA` one) so it can't be removed.

### Locale and default boot (2026-12-12)

Run: `tests/installer/mirror-repos.py && MIRROR=1 LOCALE=de_DE.UTF-8 KEYMAP=de
tests/installer/agama-vm-test.sh` (Secure Boot on; mirror refreshed the same day:
varanus-base 0.6.2, varanus-settings 0.6.1, kernel-cachyos 7.3.8.1-1.3, kernel-default
7.3.8-1.1). `LOCALE` adds `"l10n": {"locale": ..., "keymap": ...}` to the image profile (the
key in the ISO's config schema; `localization` is the deprecated name). Output:
`build-out/vm/agama-test-de.out` (run 8), `build-out/vm/agama-test-de2.out` (run 9).
Run 10 (2026-12-12, `build-out/vm/agama-test-de3.out`) repeats run 9 after step 5 was
restored from the trigger experiment below: 29 pass, 0 fail, same results as run 9.

| Check | Run 8 | Run 9 (post script step 5) |
|---|---|---|
| `agama config show` l10n | `de_DE.UTF-8`, keymap `de` | same |
| `/etc/locale.conf` | `LANG=de_DE.UTF-8` | same |
| `/var/lib/zypp/RequestedLocales` | `de_DE`, `de` (`zypper locales`: both "Angefordert", `en` fallback) | same |
| Translation packages installed (`-lang`, `-translations`) | 43 of 773 packages | same |
| grubenv after install | `saved_entry=openSUSE Tumbleweed` (a title) | id path of the kernel-default entry |
| First boot (MOK enrolled at this boot) | kernel-default, **by version sort** | kernel-default, set by varanus-secureboot |
| Unit at first boot | `boot entry set to 7.3.8-1-cachyos` | same |
| Second boot | kernel-cachyos (checked by hand) | kernel-cachyos |
| Checks | 1 failure (test expected kernel-cachyos at first boot) | 29 pass, 0 fail |

Findings:
- Agama sets zypp's requested locales from `l10n.locale` (closes the open point in
  lang-onlyrequires.md).
- **Default boot at install time.** varanus-secureboot's `%transfiletriggerin` starts
  `varanus-secureboot-default.service` only when systemd runs (`/run/systemd/system`), so in
  the installer nothing set the default. GRUB then booted the top entry, the kernel that
  sorts highest: on 2026-12-12 both were 7.3.8-1 and `default` sorts above `cachyos`. Run 7
  booted kernel-cachyos first only because it was newer then. Had kernel-cachyos sorted
  first and the user skipped MokManager, the first boot would have stopped at "bad shim
  loader signature" (decisions.md "Default boot kernel" exists to prevent that).
- Fix, in `tests/installer/varanus-post.sh` step 5: bind `/proc`, `/sys`, `/dev` into `/mnt`
  and run `chroot /mnt varanus-secureboot default`. With the cert pending it logs
  "7.3.8-1-cachyos needs its certificate enrolled; using 7.3.8-1-default" and sets that
  entry by id path. Its state file records `last=` that kernel, so the first boot doesn't
  count as a pick from the boot menu, and the unit moves the default to kernel-cachyos.
- A package trigger can't do this (tried 2026-12-12 with a varanus-secureboot 0.3.1 build,
  not kept): libzypp installs each package with its own `rpm --root /mnt` call and runs every
  `%posttrans` and `%transfiletriggerin` at the end (`rpm --runposttrans`). varanus-secureboot's
  trigger did run there (17:51:47), but Agama writes the bootloader config (`/etc/sysconfig/bootloader`,
  `GRUB_DEFAULT=saved`, `grub.cfg`) in its finishing step, after `software_install`
  (17:52:02), so grubenv kept the title. Decided with the user: the installer's post script
  sets it (KIWI/Agama image files, Phase 5).
- So under Secure Boot the user's first boot is always kernel-default, and kernel-cachyos
  starts from the second boot. Without Secure Boot the post script picks kernel-cachyos
  right away (not run on 2026-12-12; `SECUREBOOT=0` expects it).
- Test notes: the guest's command output follows its locale, so the test parses `zypper`
  and `id` output under `LC_ALL=C`.

Test harness notes: the first run's MOK step failed because QEMU `sendkey` needs `minus`
for `-` (fixed with `typetext` in `tests/lib/vm.sh`); MokManager then showed "Password
doesn't match", and the unenrolled kernel-cachyos stopped at "Verification failed:
Security Policy Violation" and a GRUB menu with no countdown, as in boot-default.md.

### The ISO's KIWI description and profile loading (2026-12-12, source read, not run)

Factory builds the Agama ISO itself (`openSUSE:Factory/agama-installer`, the same files as
`systemsmanagement:Agama:Release`; Tumbleweed ships `skelcd-agama-installer-openSUSE` 25.0.0
and Agama 25+727, the same Agama build as `:Release`). The package holds
`agama-installer.kiwi`, `config.sh`, `fix_bootconfig`, `config-cdroot.tar.xz` and
`live-root.tar.xz`, generated from Agama's `live/` directory (~100 files, GPLv2).
- The image is a kiosk: `gnome-kiosk` + Firefox on Agama's web UI, `agama-products-opensuse`,
  and openSUSE branding for GRUB, Plymouth and Firefox.
- Boot menu (`config-cdroot/fix_bootconfig.x86_64`): entries read "Install <profile> (<arch>)"
  with `_` in the KIWI profile name turned into spaces. The GRUB theme is `SLE` if that
  directory exists, else `openSUSE`. `config.sh` sets the volume label
  `Install-<profile>-<arch>` and the live root from it. KIWI profile names are limited to 16
  characters (a comment in the kiwi file: the ISO volume ID is at most 32).
- A `_link` package can replace a linked file with its own: `home:technicomp:benchtop:installer`
  links to Factory's `agama-installer` with its own `_multibuild` (flavor `TCBL`); `osc cat`
  of the expanded package gives theirs, Factory's says `openSUSE`. `agama-installer:TCBL`
  showed `succeeded` (`osc results`, 2026-12-12).

**Preloading a profile.** `agama-autoinstall.service` (After/BindsTo
`agama-web-server.service`) runs `agama-autoinstall`, which reads options from
`/run/agama/cmdline.d/` (the kernel command line plus the image's `/etc/cmdline.d`). With
no `inst.auto=`, it tries fixed locations: `label://OEMDRV/autoinst.{jsonnet,json,xml}`,
`/run/initramfs/live/autoinst.*` (the medium's root) and `/autoinst.*` (the image root).
**After any profile loads it starts the install** and then reboots, unless `inst.install=0`
is set. So a profile in the image root would install without asking unless every boot carries
`inst.install=0`, and that flag would also stop a user's own `inst.auto=` unattended install.
Plan instead: our own unit, ordered after `agama-web-server.service` and before
`agama-autoinstall.service`, runs `agama config load` on our profile, the same call
`agama-vm-test.sh` makes over ssh. A user's `inst.auto` profile then still loads on top.
Unverified: when the web server is ready to answer after it starts (the unit may need to wait).

### varanus-installer package (2026-12-12)

Run: `tools/local-build installer && MIRROR=1 tests/installer/agama-vm-test.sh` (Secure Boot
on, no locale; output `build-out/vm/agama-test-pkg.out`). The test installs
`varanus-installer-0.1.0` in the live ISO with `rpm -i`, restarts `agama.service` and
`agama-web-server.service`, and starts `varanus-installer-profile.service` straight after.
Container test: `tests/installer/install-test.sh` (13 checks, header has the command).

| Check | Result |
|---|---|
| `rpm -i` in the live system (its Requires are all on the stock ISO) | pass |
| Unit enabled by the preset | pass |
| Unit loads the profile right after a web server restart (load-profile's wait) | pass |
| Agama config after the unit: product Varanus, onlyRequired, 3 repos, post script | pass |
| Install (57 min, mirror) and every installed-system check of run 9/10 | 34 pass, 0 fail |

Finding: a later `agama config load` **replaces** list values rather than appending to them.
After the test's own load, `scripts.post` held its 2 scripts (not 3) and
`software.extraRepositories` its 3 mirror repos (not 6). So a user's `inst.auto` profile
that sets repos or scripts drops ours; it must repeat them if it wants them.

### Our ISO from OBS (2026-12-13)

`home:johnny_swingdice:Varanus:Images/agama-installer:Varanus_KDE` (images/, pushed with
`tools/push-images`) built on the first try: `varanus-installer.x86_64-0.1.0-Varanus_KDE-Build14.1.iso`,
908 MB, with varanus-installer 0.1.0-1.1, agama 25+727, kernel-default 7.3.8. Run:
`MIRROR=1 ISO=build-out/vm/varanus-iso/varanus-installer*.iso tests/installer/agama-vm-test.sh`
(Secure Boot on; output `build-out/vm/agama-test-iso.out`).

| Check | Result |
|---|---|
| Boot menu entry "Install Varanus KDE (x86_64)" (read from the ISO's grub.cfg) | pass |
| Boots with Secure Boot; volume label `Install-Varanus-KDE-x86_64` | pass |
| varanus-installer on the ISO, agama-products-opensuse not | pass |
| Profile unit enabled in the image, ran at boot, before agama-autoinstall (journal) | pass |
| Agama config after boot holds our whole profile | fail: the OEMDRV profile's `scripts` replaced ours (below) |
| Install and every installed-system check (MokManager, default kernel kernel-cachyos, ...) | 33 pass in all |

- The ISO's grub.cfg names the `openSUSE` theme (Factory's `fix_bootconfig.x86_64`); KIWI
  copied only `starfield` to the ISO, so the menu has no theme. A themed menu needs our own
  `fix_bootconfig.x86_64` in `config-cdroot` (or our GRUB theme under the name it expects).
- No automatic rebuild (2026-12-13): after varanus-installer 0.2.0 succeeded in `:Core`
  (09:45), the ISO stayed `succeeded` for 30 min with `_reason` still "new build", though
  the kiwi file names varanus-installer and `:Images` sets no `rebuild`/`block` mode.
  `osc rebuild home:johnny_swingdice:Varanus:Images agama-installer:Varanus_KDE x86_64_v3
  x86_64` started it. Why OBS didn't is not known; until it is, request the rebuild after a
  varanus-installer update.
- Still on the ISO through dependencies: `branding-openSUSE`, `NetworkManager-branding-openSUSE`,
  `gio-branding-openSUSE`, `systemd-{default-settings,presets}-branding-openSUSE`.
- After boot, agama-autoinstall loaded the test's OEMDRV profile (only `scripts.pre`)
  after our unit, then tried to install and stopped on "noAuth" (no user).

**A user's profile replaces our scripts (2026-12-13, boot-only runs of the ISO above).**
The same OEMDRV profile, with agama-autoinstall left to run on its own. Our unit finished,
agama-autoinstall started right after it, loaded `label://OEMDRV/autoinst.json` 1.3 s later
and called the install 1 s after that (journal). Agama's config after that load:
`product`, `software` (onlyRequired, 3 repos) and `storage` as our profile set them, but
`scripts` held only the OEMDRV `pre` script: **a profile that has a `scripts` key replaces
the whole `scripts` object, so `scripts.post` (varanus-post) is gone** even though that
profile set no post script. (Lists inside a section are replaced too: "varanus-installer
package" above.) So an unattended `inst.auto`/OEMDRV install would skip varanus-post: no
gamemode/lact groups, no MOK cert queued, no default boot kernel (under Secure Boot GRUB
may then boot kernel-cachyos, whose signature isn't enrolled), and the selinux pattern
packages stay.
- A script entry can name a file instead of carrying it: `{"name": "varanus-post",
  "chroot": false, "url": "file:///usr/libexec/varanus-installer/varanus-post.sh"}` in the
  OEMDRV profile loaded, `agama config show` kept the `url` form, and Agama copied the file
  to `/run/agama/scripts/post/varanus-post` at load time. A pre script with
  `"url": "file:///usr/bin/true"` ran (its `.exit` file was written under
  `/run/agama/scripts/pre/`).
- It runs at install time: full install on the stock ISO with the RPM built from
  `installer/` when it had only the URL change (a 0.1.1 build, before the CPU check;
  `MIRROR=1 tests/installer/agama-vm-test.sh`, Secure Boot on, output
  `build-out/vm/agama-test-url.out`, 2026-12-13). The test's settings name varanus-post by
  URL plus test-ssh inline: both ran, 46 min install, 32 pass, 0 fail (groups, MOK cert
  enrolled, kernel-default first boot then kernel-cachyos, pattern packages removed).
- Run: these two runs used the test's boot and OEMDRV steps from a scratch script
  (outputs in `build-out/vm/agama-boot{,-url}/`). The repo form is
  `BOOT_ONLY=1 MIRROR=1 ISO=build-out/vm/varanus-iso/*.iso tests/installer/agama-vm-test.sh`.
  Its OEMDRV profile carries the varanus-post URL entry, and it checks that the entry
  survives and that Agama staged the file.
- Decided: decisions.md "Installer post script"; varanus-installer 0.1.1 names it by URL
  in its own profile too.

**Build14.3, varanus-installer 0.2.1 (2026-12-13).** The ISO from the rebuild above, with
the URL form and the CPU check. Run:
`MIRROR=1 ISO=build-out/vm/varanus-iso/new/varanus-installer*.iso tests/installer/agama-vm-test.sh`
(Secure Boot on; output `build-out/vm/agama-test-iso-14.3.out`). **37 pass, 0 fail**, 34 min
install. New checks that passed: CPU check passed and gdm running, our profile with the
varanus-post URL entry, the OEMDRV profile loaded after ours, Agama fetched varanus-post
from its `file://` URL, the post script ran, MOK cert enrolled, first boot kernel-default
and then kernel-cachyos. The same ISO on a CPU below v3: cpu-check.md.

**Secure Boot off (2026-12-13).** Same ISO, `SECUREBOOT=0 MIRROR=1 ISO=... agama-vm-test.sh`
(OVMF without enrolled keys: `mokutil --sb-state` says "SecureBoot disabled, Platform is
in Setup Mode"; output `build-out/vm/agama-test-iso-14.3-nosb.out`). 35 pass, 0 fail;
first boot kernel-cachyos, no varanus-secureboot enrollment flag. But the post script
(0.2.1) queued the MOK cert anyway ("pending after: 1"), and at the first boot shim showed
"Shim UEFI key management / Press any key to perform MOK management", counted down 10 s and
booted on (serial log). After boot nothing was pending: shim dropped the unanswered
request, so the cert wasn't enrolled either. Inferred, not tested: real firmware with
Secure Boot off but keys enrolled (not Setup Mode) behaves the same, since shim acts on
the pending request either way. Fix: varanus-installer 0.2.2 queues the cert only when
`mokutil --sb-state` says Secure Boot is on (the states varanus-secureboot uses); the
test now checks the skip and screenshots the first boot (`mok-prompt.ppm`).
- 0.2.2 verified: `tools/local-build installer && SECUREBOOT=0 MIRROR=1 tests/installer/agama-vm-test.sh`
  (stock ISO with the local RPM; output `build-out/vm/agama-test-nosb-0.2.2.out`): 31 pass,
  0 fail. "mok import skipped", nothing pending, no MokManager text in the serial log, first
  boot kernel-cachyos. Secure Boot on (`MIRROR=1 tests/installer/agama-vm-test.sh`, output
  `build-out/vm/agama-test-sb-0.2.2.out`): 33 pass, 0 fail; cert queued and enrolled,
  kernel-default first boot, then kernel-cachyos.
- On our ISO: Build14.4 (varanus-installer 0.2.2-1.1, rebuild requested 2026-12-13),
  `SECUREBOOT=0 MIRROR=1 ISO=build-out/vm/varanus-iso/new/varanus-installer*.iso
  tests/installer/agama-vm-test.sh` (output `build-out/vm/agama-test-iso-14.4-nosb.out`):
  36 pass, 0 fail; MOK import skipped, no MokManager in the serial log, first boot kernel-cachyos.

**MokManager notice in the installer (2026-12-13, varanus-installer 0.2.3).** Agama has no
hook for a custom page, but `agama questions ask` (agama-cli 25+727) reads a question as
JSON on stdin, creates it, waits for the answer, prints it and deletes the question. The web
UI shows any question without a special class as a dialog: `text`, then `data.details` as a
second paragraph, one button per action, no title (source at 31ebf67f3:
`rust/agama-utils/src/api/question.rs` `QuestionSpec`, `rust/agama-cli/src/questions.rs`,
`web/src/components/questions/{Questions,GenericQuestion,QuestionDialog}.tsx`). With
`questions.policy: auto` Agama answers with `defaultAction`. varanus-post asks one
(class `varanusMokNotice`, one action `ok`) after it queued the cert, with `setsid -f`, so
the script and so the install never wait on it.

| Check (`MIRROR=1 tests/installer/agama-vm-test.sh`, stock ISO, local 0.2.3 RPM) | Result |
|---|---|
| Secure Boot on: question pending after the install (`agama questions list`) | pass |
| The dialog in the kiosk after the install (`mok-notice.png`): both paragraphs and OK | pass |
| Enter on OK: question gone, `agama questions ask` printed `{"action":"ok"}`, then "Installation complete" with Reboot (`mok-notice-ok.png`) | pass |
| Secure Boot off: no question (`SECUREBOOT=0`) | pass |
| Install and the rest | SB on 35 pass (`build-out/vm/agama-test-sb-0.2.3c.out`), SB off 32 pass, 0 fail |

- The dialog covers the page until OK is pressed, so the user reads it before the
  Reboot button shows.
- The stock-ISO path restarts `agama-web-server` after `rpm -i`, which left the kiosk on
  "Log in as root". The test now sets a throwaway root password and logs the kiosk in
  (Tab first: nothing has focus on that page).
- On our ISO: Build14.5 (varanus-installer 0.2.3), Secure Boot on, `MIRROR=1
  ISO=build-out/vm/varanus-iso/new/varanus-installer*.iso tests/installer/agama-vm-test.sh`
  (output `build-out/vm/agama-test-iso-14.5.out`): 40 pass, 0 fail. The dialog showed over
  Agama's page with the kiosk still logged in, with no login step (`mok-notice.png`); OK
  cleared it; cert enrolled; first boot kernel-default, second boot kernel-cachyos.
- Build15.1 (varanus-installer 0.2.4, the rename to Varanus OS, 2026-12-13): same test,
  output `build-out/vm/agama-test-iso-15.1.out`: 40 pass, 0 fail; the installer's header
  says "Varanus OS" (`mok-notice.png`).
- Not translated: the text is English whatever the installer language.
- "That screen may use a US keyboard layout": MokManager reads keys through the firmware;
  not tested with another layout.

### ISO rebuild fails while Factory's Agama is ahead of the snapshot (2026-12-19)
Rebuild requested 2026-12-19 (`tools/tw osc rebuild home:johnny_swingdice:Varanus:Images
agama-installer:Varanus_KDE x86_64_v3 x86_64`). It failed in `config.sh` after 129 s:
`sed: can't read /etc/brltty.conf: No such file or directory`
(`tools/tw osc remotebuildlog home:johnny_swingdice:Varanus:Images agama-installer:Varanus_KDE x86_64_v3 x86_64`).
Cause, checked with `osc log` and `osc cat -r 47|48 openSUSE:Factory agama-installer <file>`:
- Factory r48 (Agama 26.0.0, accepted 2026-12-18) changed `config.sh`, which reaches us through
  `images/_link`. It configures brltty, keeps ALSA, drops the tty workaround and the
  `live-password` label sed, and adds `rm /etc/image-janitor/module.list`, a file in r48's
  `live-root.tar.xz`.
- In the same revision, Factory's kiwi file added `brltty`, Orca, `at-spi2-core`,
  `speech-dispatcher` (+ `-module-espeak`), `alsa`, `alsa-utils` and `alsa-ucm-conf`, and
  replaced `yast2-schema` with `agama-autoyast-schema`. Our kiwi file lacks these.
- `:Images` builds from `openSUSE:Factory/snapshot`. The failed build installed
  `agama-25+727.31ebf67f3` and `yast2-schema-5.0.3`. `agama-autoyast-schema` is not in
  Tumbleweed yet (`tools/tw-pkg info`, 2026-12-19); the other new packages are.
- So between Factory accepting an Agama release and the next Tumbleweed snapshot, the link
  pairs the new image scripts with the old packages. decisions.md "ISO sources" assumed they
  always match. Factory's kiwi r45 to r47 changed only things our file already has.
- Build15.3 (2026-12-17, varanus-installer 0.2.6-5.1, the build in `:Core` now) stays
  published.

Fixed 2026-12-20 by carrying Factory r48's kiwi changes into ours, once the snapshot had
Agama 26 (`tools/tw-pkg info agama-autoyast-schema`: 26-1.1; `agama` 26+0.27cf40837-61.1). No
pin was needed: the gap lasted from 2026-12-18 to at most 2026-12-20.
- `images/agama-installer.kiwi`: `agama-autoyast-schema` for `yast2-schema`, `brltty` in the
  base list, Orca, `at-spi2-core`, `speech-dispatcher` (+ `-module-espeak`), `alsa`,
  `alsa-utils` and `alsa-ucm-conf` in the kiosk list (no `arch=`: our file is x86_64 only).
  The package names left that differ from Factory's file are the ones its header lists.
- Pushed with `tools/push-images` (`:Images` r3); ISO Build4.1 succeeded. Its `.packages`
  has agama 26+0.27cf40837, `agama-autoyast-schema` 26, `brltty` 6.9.1, `orca` 51.2, no
  `yast2-schema`, and varanus-installer 0.2.6-5.1.
- So the window repeats with each Agama release Factory accepts before the snapshot. Check:
  when an ISO rebuild fails in `config.sh`, compare `osc log openSUSE:Factory agama-installer`
  with the snapshot's `agama` version before changing anything.

### ISO boot look (2026-12-20)
The installer ISO's GRUB theme and live splash (openspec change `add-iso-branding`). Test:
`tests/branding/vm-iso-look.sh` (boot-only runs under QEMU/KVM + OVMF, a frame about every
second from GRUB until `gdm.service` is active; usage in its header).

ISO Build5.1 (task 3.1, `:Images` r4, `build-out/vm/varanus-iso/5.1/`): the build log rsyncs
`themes/varanus`; the ISO has `boot/grub2/themes/varanus/theme.txt` and `/.signature`, no
starfield; the live initrd has `Theme=varanus`, the varanus theme and `two-step.so`. Size
963,352,576 B (Build4.1: 947,380,224 B). Themed menu, splash with logo and spinner, Failsafe
in text and the plain menu after `t`: all checked by eye (`build-out/vm/varanus-iso/5.1/look-*`).

**Boot text after the splash.** Build5.1 boots its "Install" entry without `quiet`, so kernel
and systemd lines showed. With `quiet` (added in GRUB's editor, `CMDLINE=quiet`; now on the
entry, `tests/images/fix-bootconfig-test.sh`), text still showed between the splash and the
kiosk. Runs on Build5.1 with `SECUREBOOT=0`, logs `build-out/vm/iso-look-exp*.log`:

| Run | Change | Text frames after the splash |
|-----|--------|------------------------------|
| A | `quiet` only | 7 of 39 |
| B | A + `systemd.mask=getty@tty1.service` | 6 |
| C | A, without Agama's early `plymouth quit --retain-splash` (GDM quits Plymouth at 21.7 s) | 5 |
| D | A, tty1 cleared before Agama's retain-splash quit | 3 |
| E | A, tty1 cleared, then `plymouth quit` without `--retain-splash` | 1 (a cursor on black) |
| E2 | E + `setterm --cursor off` (the fix below) | 0 |

Findings:
- The text is tty1's pixels from before the splash, shown again when plymouthd lets go of
  DRM (the console has no `/dev/fb0` to wipe). It is not getty (B), and the kiosk runs on
  tty2.
- With `quiet` one line is still on tty1 before the splash: Agama's
  `initrd-kernel-check.service` (`StandardOutput=journal+console`) prints "The initrd matches
  the kernel" at 1.2 s; Plymouth starts at 1.9 s.
- Agama's `/etc/systemd/system/gdm.service.d/plymouth-workaround.conf` quits Plymouth with
  `--retain-splash` early (gh#agama-project/agama#4217, boot speed). Dropping it (C) doesn't
  help: GDM's own `plymouth deactivate` at 9.9 s shows the text all the same. Kept.
- Clearing tty1 first (D) still leaves about 1 s of the old line until getty's TTYReset
  repaints. Clearing and quitting without `--retain-splash` (E) leaves only a cursor on black.
- `setterm --cursor off` sends `ESC[?25l ESC[?1c` (`?1c`: invisible cursor shape), so
  `ESC[?25h` alone doesn't bring the cursor back at the tty1 login. `ESC[?25h ESC[?0c` from
  an issue.d file did (live test with `agetty --reload`).
- From the splash to the kiosk the screen is blank for about 15 s: the autologin session on
  tty2 at about 10.3 s, gnome-kiosk's modeset at 14.3 s, Firefox paints at about 25 s.
  Plymouth can't cover it (the session takes the screen before it draws). Black, then
  gnome-kiosk's plain gray (Build6.1 below): both accepted by the user 2026-12-20 (spec
  "Installer boot splash").
- How E2 was given to the VM: `QEMU_EXTRA="-smbios type=11,value=io.systemd.credential.binary:systemd.unit-dropin.gdm.service~NAME=<base64>"`
  (systemd 262 puts it in `/run/systemd/generator.early`).

The fix, varanus-installer 0.2.7: `/usr/lib/systemd/system/gdm.service.d/50-varanus-splash.conf`
runs `setterm --clear all --cursor off` on tty1, then `plymouth quit`. It sorts before
Agama's `plymouth-workaround.conf` (systemd sorts a unit's drop-ins by file name across
folders), so Agama's quit later finds no Plymouth. `/usr/lib/issue.d/05-varanus-cursor.issue`
holds `\e[?25h\e[?0c`. agetty from util-linux 2.42.4 reads `/etc`, `/run` and
`/usr/lib/issue.d` together, sorted by file name (a name in `/run` hides the same name in
`/usr/lib`), also when `/etc/issue` exists, and turns `\e` into ESC (checked 2026-12-20 in
the tools container with `script -qc 'agetty --show-issue' /dev/null`). Install test:
`tests/installer/install-test.sh` (50 pass).

**ISO Build6.1** (2026-12-20, `:Images` r5 with `quiet` on the Install entry, varanus-installer
0.2.7-1.1, 963,876,864 B, `build-out/vm/varanus-iso/6.1/`). Run:
`ISO=build-out/vm/varanus-iso/6.1/varanus-installer*.iso [SECUREBOOT=0] tests/branding/vm-iso-look.sh`
(results copied to `6.1/look-sb/`, `6.1/look-nosb/`):

| Check | Secure Boot on | Secure Boot off |
|-------|----------------|-----------------|
| ISO: theme in grub.cfg and on the ISO, no starfield, `/.signature`, live initrd `Theme=varanus` | pass | pass |
| Themed menu (21190 colors) | pass | pass |
| Splash frames on the default entry | 4 of 39 | 2 of 39 |
| Text frames from the splash to the kiosk | 0 | 0 |
| Text frames before the splash | 1 ("The initrd matches the kernel") | 0 |
| Failsafe: no splash, text, `nomodeset` | pass | pass |
| Plain menu after `t` (2 colors) | pass | pass |

What shows after the splash, by frame (about 1 s each): black for 5 to 6 frames with no cursor,
then plain gray (`gray(128)`, gnome-kiosk's background, the mouse pointer in the middle) for
8 to 9 frames, then the installer, its first frame faded in. The first run with Secure Boot
on (`6.1/look-sb-run1/`) failed on that faded frame (63 colors, counted as text); the test
now also needs a dark frame (mean below 0.25; boot text and Failsafe frames are at most
0.055, the faded frame 0.55) and both reruns passed. Every shot checked by eye.

Full install from Build6.1 with Secure Boot on (task 3.3, 2026-12-20):
`MIRROR=1 ISO=build-out/vm/varanus-iso/6.1/varanus-installer*.iso tests/installer/agama-vm-test.sh`,
log `build-out/vm/varanus-iso/6.1/install-sb.log`, files `build-out/vm/agama-run/` (a copy
in `6.1/install-sb/`). 180 pass, 0 fail, among them the ISO's theme checks (grub.cfg names
`themes/varanus/theme.txt`, the ISO has the theme), varanus-installer 0.2.7-1.1 on the live
system, MokManager, and the installed system's themed GRUB and splash in both boots (shots
`boot1-kernel-default-grub.png`, `boot2-grub.png`, checked by eye). The installer loaded the
Varanus product; the boot-only runs' "Product not found" didn't show up. The installed GRUB's
entries still read "openSUSE Tumbleweed" (from os-release; the roadmap's "Release package").

Real hardware (USB stick, Secure Boot on): not yet. The user accepted the change without it
2026-12-20; the boot-branding spec says "Real hardware: not yet".

**ISO Build6.2, full install (2026-12-23, add-first-boot-helper task 5.2).** `MIRROR=1` with
only the mirror's `Core` refreshed, Secure Boot on: 189 pass, 1 fail, "OEMDRV profile not
loaded". That was a race in the test: it masked `agama-autoinstall` as soon as ssh worked,
while the service was still loading the OEMDRV profile (6 s this time). It now waits for
"Configuration loaded"; a `BOOT_ONLY=1` rerun passed. Details: docs/research/firstboot.md
"Full ISO install from the published repos".

Live initrd of Build4.1 (before this change): `Theme=spinner` in `plymouthd.defaults` but only
the `details` and `text` themes in the initrd, so no graphical splash.

## Several disks (VM, 2026-12-28)
Run: `ISO=build-out/vm/varanus-iso/7.2/varanus-installer.x86_64-0.1.0-Varanus_KDE-Build7.2.iso
[KEEP=1] tests/installer/disk-choice-exp.sh` (host, QEMU, Secure Boot on; agama 26+0.27cf40837,
agama-web-ui 26). Disks: vda whole-disk btrfs "File Dump"; vdb GPT btrfs "Games"; vdc GPT ESP +
MSR + NTFS "Windows"; vdd GPT ESP + btrfs "linux-root"; vde the OEMDRV disk. The UI was driven
by hand over the QEMU monitor (sendkey) with `KEEP=1`; screenshots were in `build-out/vm/disk-choice/`
(gone: each run starts by emptying it).

| What | Seen |
|---|---|
| Proposal with our profile (drive with no `search`, `delete: true` on `*`) | erases vda, the first disk: "Delete btrfs on /dev/vda", then GPT, ESP, `/`, swap there. Overview: "Use device vda (40 GiB) · Potential data loss"; Install needs no visit to Storage |
| Storage → ⋯ on the device row | Details (partitions by hand: add, edit, reuse, boot options), Change target disk, Actions on current content |
| Change target disk | lists every disk with size and content labels (Windows spotted on vdc; vde OEMDRV listed too). Picking vdd: config gets `search.condition.name: /dev/vdd`, keeps `compress=zstd:1`; proposal touches vdd only |
| Actions on current content | Remove all data, or Keep current data (shrink). Greyed for vda: a whole-disk filesystem has no partitions to keep |
| Storage without the delete rule, vdd as target (full disk) | "The configuration cannot be applied": no free space, nothing deleted |
| A drive that matches no disk (`ifNotFound: "error"`) | "Invalid storage settings", only "Reset to the default configuration"; no picker. Stock Agama can't hold Install until a disk is picked |
| `/storage/devices/select` | a developer prototype page (placeholder text), not part of the flow |

API fields (rerun with `MEDIUM=usb`, 2026-12-28: the ISO on a USB stick, as on most real
machines; read with `curl -H "Authorization: Bearer $(cat /run/agama/token)"
http://localhost/api/...` in the live system, which has curl; the `agama` CLI has no raw API
command):

| What | Field |
|---|---|
| Disks Agama could use | `/api/system` `.storage.candidateDrives` (sids; `availableDrives` was the same), looked up in `.storage.devices[]` (all `class: "drive"`). Gave vda to vde |
| Install medium | left out by Agama: the USB stick (sda, `drive.transport: "USB"`, a partition mounted on `/run/initramfs/live`) is in `devices` but not in `candidateDrives`. The CD drive (sr0) isn't in `devices` at all |
| OEMDRV profile disk | a candidate: vde, whole-disk `filesystem: {type: "iso9660", label: "OEMDRV"}` |
| Read-only drives | no API field; `/sys/block/vde/ro` is 1 (QEMU `readonly=on`), 0 for vda to vdd. lsblk RM is 1 only for the stick and sr0 |
| What is on a drive | `.filesystem` (whole disk) or `.partitions[].filesystem` (`type`, `label`), `.block.systems` (`["Windows"]` on vdc), `.block.size` (bytes), `.drive.model` ("Disk" on virtio, "QEMU HARDDISK" with `vendor` "usb 0x46f4 QEMU" on USB) |
| Disk the proposal erases | `/api/proposal` `.storage.devices[]`: the drive whose `.partitions[].filesystem.mountPath` is `/` (vda). Settled about 20 s after the profile load; `.storage.actions` lists the deletes |
| A question's heading | Agama 26 (our ISO): `agama questions ask` takes a `title`, shown as the dialog's heading ("Question" without one). Agama 25 (the stock ISO, `agama-25+727`) drops it: no heading, the text and OK only |

So the disk notice counts `candidateDrives` minus read-only drives and OEMDRV, and names the
drive with `/` in the proposal. A plugged-in USB disk other than the install medium counts:
Agama can install to it.

Install test: `DISKS=several MIRROR=1 LOCAL_RPMS=build-out/installer
TW_MIRROR=https://ftp.fau.de/opensuse tests/installer/agama-vm-test.sh` (stock Agama ISO, Agama
25, varanus-installer 0.3.3 local build, 2026-12-28): the notice named vda of vda to vdc (vdd,
OEMDRV, not counted), OK dismissed it; storage naming `/dev/vdc` made the proposal touch vdc
only; install rc=0, `/` on `/dev/vdc2`, both data disks' sha256 unchanged after the install and
at the end, 260 PASS. Its one FAIL was the test reading the `title` Agama 25 drops (fixed in the
test, then checked against that run's `questions-disk.json`).

Published ISO (2026-12-28): release run 52328851032 (dispatched) put varanus-installer 0.3.3 in
`:Release`; OBS again didn't rebuild the ISO by itself, so `osc rebuild` built Build7.3
(published 17:04 UTC, sha256 OK). `ISO=build-out/vm/varanus-iso/7.3/...Build7.3.iso
DISKS=several tests/installer/agama-vm-test.sh`, Secure Boot on, Agama 26: live system has
varanus-installer 0.3.3-1.1; the notice, titled "Check the disk Varanus erases", named vda of
vda to vdc, its size and its btrfs "Data A" (screenshot checked); install on vdc, data disks'
sha256 unchanged after the install and at the end; 257 PASS, 0 fail.

Follow-up: openspec/changes/installer-disk-notice (a notice when there are several disks).

## Time zone (2026-12-30)

Seen on the user's machine (2026-12-28): Agama never asked for the time zone, and the installed
system got `Europe/Berlin`. Checked in Agama's source (`agama-project/agama` main, 2026-12-30)
and in today's VM install (published ISO Build7.5, Agama 26):

| Check | Result |
|---|---|
| `rust/agama-l10n/src/model.rs` `read_system_info()` | `timezone: Default::default()`; the locale and keymap come from the system, the time zone doesn't |
| `rust/agama-locale-data/src/locale.rs` `impl Default for TimezoneId` | `"Europe/Berlin"`, hardcoded |
| Code search: `resolvedOptions`, `geoip`, `geolocation` (web UI and services) | no match: Agama guesses nothing from the browser or the network |
| Upstream live image `live/src/agama-installer.kiwi` (ours is a fork) | `<timezone>Europe/Berlin</timezone>` for the live system; Agama doesn't read it (above) |
| VM, `GET /api/system` `l10n` (`build-out/vm/agama-run/api-system.json`) | `timezone: Europe/Berlin`, `locale: en_US.UTF-8`, `keymap: us` |
| VM, `agama config show` before the install (`firstboot-3.3-install.out`, "config:" line) | `l10n None`: with nothing picked, the config holds no time zone |
| VM, test post script before varanus-post: `agama config show \| jq -c .l10n` (ISO Build7.5, 2026-12-30; `test-tz.log`) | nothing picked: `"absent"`; `TIMEZONE=Europe/Berlin` (a profile load standing in for the web UI's pick): `{"timezone":"Europe/Berlin"}`. So the config after the install tells a pick of the default itself from a kept default |
| Same script: `ls -l /mnt/etc/localtime` | both runs: a relative link, `../usr/share/zoneinfo/Europe/Berlin`, already there when post scripts run |

So every install gets `Europe/Berlin` unless the user opens "Language and region". The last row
means an installer script can tell "picked by the user" from "Agama's default"; the two
post-script rows confirm it with a picked zone (openspec add-timezone-offer task 1.1). Run:
`ISO=build-out/vm/varanus-iso/7.5/varanus-installer.x86_64-0.1.0-Varanus_KDE-Build7.5.iso [PORT=2224 TIMEZONE=Europe/Berlin] tests/installer/agama-vm-test.sh`. Follow-up: decisions.md "Time zone".

The post script's step 1b (varanus-installer 0.5.0) acts on this: with no `l10n.timezone` it
writes `/var/lib/varanus-firstboot/timezone-default` (mode 0644, one line) with the zone the
target's `/etc/localtime` links to, or `Europe/Berlin` when there is no link into `zoneinfo/`.
A picked zone writes nothing. `tests/installer/post-timezone-test.sh` (2026-12-30, the local
0.5.0 RPM): 38 pass, 0 fail, over a kept default, another linked zone, an absolute link, no
link, a link outside `zoneinfo/`, `l10n` with no zone, and two picked zones. Run from the repo
root after `tools/local-build installer`:
`docker run --rm --security-opt label=disable -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/installer:/t:ro" opensuse/tumbleweed bash /t/post-timezone-test.sh`.
`post-repos-test.sh`'s stub now gives a picked zone, since its `none` case wants `/mnt` unchanged.

In the VM (2026-12-30, stock Agama ISO, local installer 0.5.0 and firstboot 0.2.0, Secure Boot on):

| Run | Result |
|---|---|
| Nothing picked (`build-out/vm/agama-tz-install.out`) | 265 pass, 0 fail; `RESULT timezone not picked: marker Europe/Berlin (from /mnt/etc/localtime)`; the marker holds `Europe/Berlin`, mode 644; the first login offers the time zone (firstboot.md "Time zone offer") |
| `TIMEZONE=America/Chicago` (`build-out/vm/agama-tz-chicago.out`, task 4.2) | 266 pass, 0 fail; `RESULT timezone picked: America/Chicago, no marker`; `timedatectl` says `America/Chicago`; no marker; Varanus Setup's `timezone_state()` is `None`, so its window has no time zone box |

The `timezone_state()` check was added to `agama-vm-test.sh` for the second run. Run:
`TIMEZONE=America/Chicago PORT=2225 MIRROR_PORT=8090 MIRROR=1 LOCAL_RPMS="build-out/firstboot build-out/installer" tests/installer/agama-vm-test.sh`
(its own ports, so it can run beside another VM test).

Published ISO (task 5.3, 2026-12-30): release run 52860646970 (0 fail) put `varanus-installer`
0.5.0 and `varanus-firstboot` 0.2.0 in `:Release`. OBS didn't rebuild the ISO again (still
Build7.5); `osc rebuild` built Build7.6 (23:57 UTC). Run, nothing picked, Secure Boot on:
`ISO=build-out/vm/varanus-iso/7.6/varanus-installer.x86_64-0.1.0-Varanus_KDE-Build7.6.iso tests/installer/agama-vm-test.sh`.

| Run | Result |
|---|---|
| ISO Build7.6, nothing picked (`build-out/vm/timezone-5.3.out`) | 262 pass, 0 fail; live system has `varanus-installer-0.5.0-1.1`, target `varanus-firstboot-0.2.0-1.1`; `RESULT timezone not picked: marker Europe/Berlin`; the marker holds `Europe/Berlin`, mode 644; `timezone_state()` is `{'default': 'Europe/Berlin', 'current': 'Europe/Berlin'}`, offered |

## Calamares

Read from `calamares-3.4.2-1.3` (Tumbleweed Oss, 2026-12-10); not run.
- No openSUSE configuration: `/etc/calamares/branding` and `/etc/calamares/modules` ship
  empty, and no `settings.conf` is included. Varanus would write and maintain the whole
  module sequence and every module config.
- The zypp backend is broken on current zypper. `packages/main.py` `PMZypp.install` runs
  `zypper --non-interactive --quiet-install install --auto-agree-with-licenses install
  <pkgs>`; zypper 2026-12-10 rejects it (`The flag --quiet-install is not known`, exit 2;
  checked in the tools container). The command would also ask for a package named
  `install`. We would need to patch it or install through `shellprocess`.
- Secure Boot: `bootloader/main.py` `install_secureboot` (`efiBootLoader: sb-shim`) only
  runs `efibootmgr -c` for an existing `shimx64.efi` ("roughly from openSUSE's install
  script"). It does not run `shim-install` or `update-bootloader`, and it has no
  sdbootutil/grub2-bls path and no MOK handling.
- No snapper or SELinux setup: no module mentions snapper or sdbootutil. SELinux appears
  only as a comment about labels when creating mount points and unpacking.
- So with Calamares, everything Tumbleweed's own installers do after partitioning
  (snapper root-on-snapshot, SELinux relabel, bootloader via `update-bootloader`, MOK) would
  be our own scripts.

## Sources
- Agama product schema: `/usr/share/agama/products.d/tumbleweed.yaml` in
  `agama-products-opensuse` (on the ISO above).
- Agama profile keys used: `agama config show` / `agama config load` on the ISO above.
- Agama SELinux switch: https://github.com/agama-project/agama/blob/master/rust/agama-manager/src/actions.rs
  (`set_selinux_config`, read 2026-12-10), consistent with the run 4 journal.
- Agama ISO description: `osc cat openSUSE:Factory agama-installer <file>` and
  https://github.com/agama-project/agama/tree/master/live (read 2026-12-12).
- Profile autoloading: https://github.com/agama-project/agama/blob/master/rust/agama-autoinstall/src/main.rs,
  `auto_loader.rs`, `rust/share/agama-autoinstall.service`,
  `rust/agama-utils/src/kernel_cmdline.rs` (read 2026-12-12).
- Pattern contents: `tools/tw-pkg info patterns-base-base patterns-base-bootloader
  patterns-base-selinux patterns-base-minimal_base` (2026-12-10).
- Calamares: the `calamares-3.4.2-1.3` RPM's `usr/lib64/calamares/modules/` (bootloader,
  packages, mount, unpackfs `main.py`).
