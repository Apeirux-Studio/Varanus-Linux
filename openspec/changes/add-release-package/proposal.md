# Proposal: add-release-package

## Why

An installed Varanus system still calls itself openSUSE Tumbleweed: GRUB titles,
`/etc/os-release`, `hostnamectl` and the About page all come from Tumbleweed's
`openSUSE-release`. Our own repos are plain files Agama writes at install time. No package
owns them, so an update can't move installed systems to `:Release` later. This is roadmap
order item 2; both choices were made 2026-12-23 (decisions.md "Release package", "Our repos on
installed systems").

## What Changes

- New package `varanus-release` (`:Core`) takes the place of `openSUSE-release`, the way
  Tumbleweed's own Aeon-release does:
  - its own `/usr/lib/os-release` (`NAME="Varanus OS"`, `ID="varanus"`, `ID_LIKE` starting
    with `opensuse-tumbleweed`) with the `/etc/os-release` symlink;
  - its own `/etc/products.d/Varanus.prod`, the `baseproduct` link and the product provides,
    so zypper and Agama see a `Varanus` product;
  - the provides Tumbleweed packages need from a release package: `distribution-release`,
    `suse-release`, `product-update() = dup`;
  - Tumbleweed's `weakremover()` list by `%include` of Factory's `weakremovers.inc`;
  - Tumbleweed's zypp vendor equivalence, and login texts (`issue`, `motd`) that say Varanus OS.
- New tool `tools/release-sync` and a daily workflow `.github/workflows/release-sync.yml`:
  copy Factory's newest `weakremovers.inc` into `release/`, bump the version, commit to main
  (as `kmp-sync.yml` does for data-only syncs).
- Bootloader under the new name: new installs put shim and GRUB in `/EFI/varanus`, and the
  firmware's boot entry is `varanus-secureboot`. Because shim-install stops refreshing the
  fallback `EFI/boot/bootx64.efi` under a name that isn't openSUSE's, `varanus-release` ships
  a trigger that refreshes it after each shim update when it holds our shim.
- New package `varanus-repos` (`:Core`): `:Core`, `:Gaming` and `:Kernel` as a zypp repo
  service (`varanus`), keys shipped in the package, the repo directory (`x86_64_v3`) in a zypp
  variable so later targets can change it. It moves Agama's plain `varanus-*.repo` files out
  of the way, as `openSUSE-repos-Tumbleweed` does with Tumbleweed's.
- `varanus-base` Requires `varanus-release` and `varanus-repos`.
- Installer (`varanus-installer`, `:Core`): the product file's `base_product` becomes
  `Varanus`. The post script removes the plain repo files Agama writes from the profile's
  `extraRepositories`. The profile keeps them for the install itself.
- Not in this change: the ISO's live system keeps `openSUSE-release`. Moving existing installs'
  `/EFI/opensuse` isn't covered: no Varanus install has been released, and test VMs are
  reinstalled. `DEFAULT_HOSTNAME` in os-release waits for the kernel hostname check (roadmap
  item 5 under kernel-cachyos). The `:Release` project itself is order item 3.

## Capabilities

### New Capabilities
- `system-identity`: what an installed system reports as its name and product (os-release,
  zypper product, login texts). Also covers what Tumbleweed tools still see (`ID_LIKE`,
  release provides), how `zypper dup` keeps dropping packages Tumbleweed removed, and the
  bootloader's EFI directory and fallback.
- `update-repos`: how an installed system gets Varanus's own repos. They come as one service
  owned by a package, with no duplicate plain repo files. A package update can change them,
  and their keys come from the package.

### Modified Capabilities
- `boot-menu`: new requirement that GRUB's kernel entries are titled with the Varanus name, not
  openSUSE Tumbleweed.

## Impact

- Packages: new `varanus-release` (`release/`) and `varanus-repos` (`repos/`), both noarch in
  `:Core`; `varanus-base` (new Requires); `varanus-installer` (product file, post script,
  profile comment). All in `home:johnny_swingdice:Varanus:Core`. New OBS package meta in
  `obs/packages/` (user OK to apply).
- Replaced on installed systems: `openSUSE-release`. Kept: `openSUSE-repos-Tumbleweed` (it
  needs `suse-release`, which `varanus-release` provides), `openSUSE-build-key`.
- Bootloader: EFI directory `/EFI/varanus`, boot entry `varanus-secureboot` on new installs,
  Secure Boot on and off. Shim stays openSUSE's signed shim (decisions.md "Secure Boot").
- Tooling: `tools/release-sync`, `.github/workflows/release-sync.yml` (daily commit to main,
  user OK before enabling), tests under `tests/release/`, and updates to
  `tests/installer/agama-vm-test.sh`, `install-test.sh` and the VM mirror setup, which
  expect the old repo aliases.
- Decisions relied on: "Release package", "Our repos on installed systems", "Installer",
  "KMPs for kernel-cachyos" (the sync-to-main pattern), "Patterns and recommends". Recorded
  for this change (2026-12-23): "Release package's dropped-package list" (design D4) and "EFI
  fallback refresh" (design D5). The License tag, `MIT AND BSD-3-Clause`, was the user's
  choice (design Open Questions).
