# Release package: what Tumbleweed's openSUSE-release does (2026-12-23)

Question: what does a Varanus release package have to replace or keep, so os-release and the
GRUB titles can say Varanus OS (roadmap order item 2)? Only metadata was read so far; nothing
built or installed.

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

Not checked yet: how `/etc/os-release` is packaged (symlink, `%config`?); where GRUB's titles
come from on Varanus (`GRUB_DISTRIBUTOR` in `/etc/default/grub` or os-release `NAME`;
docs/research/boot-default.md); which Tumbleweed tools read `/etc/products.d/baseproduct` or
`product(openSUSE)` (zypper, Agama, `zypper dup` checks); how other Tumbleweed derivatives on
OBS handle this.

Options to weigh before a proposal (the user's call, with the `varanus-repos` question):
1. `varanus-release` replacing `openSUSE-release` (Provides/Obsoletes), with a copy of its
   `weakremover()` list taken at build time from Tumbleweed's package.
2. A `_link` to Tumbleweed's `openSUSE-release` source with a patch for the os-release text,
   rebuilt in `:Core` for each snapshot (keeps the list; needs a vendor and priority setup).
3. Keep `openSUSE-release`; set only the visible names elsewhere (`GRUB_DISTRIBUTOR`, issue,
   Plymouth, About page), leaving os-release as Tumbleweed's.
