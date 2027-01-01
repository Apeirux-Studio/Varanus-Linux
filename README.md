# Varanus OS

A gaming- and performance-focused distribution based on openSUSE Tumbleweed,
built on the openSUSE Build Service (OBS).

- KDE Plasma edition first, with COSMIC and other desktops planned
- CachyOS-patched kernel (`kernel-cachyos`), rebuilt automatically on new upstream releases
- Curated packages rebuilt for x86-64-v3, tracking openSUSE:Factory automatically
  (v4 and Zen 4 builds planned)
- Preconfigured for gaming, with gaming software preinstalled
- No patterns installed and no automatic recommends, so removed software stays removed

Varanus OS is an independent project and is not affiliated with or endorsed by openSUSE.

## Layout

| Path | Contents |
|---|---|
| `obs/` | OBS project meta + prjconf, applied with `osc meta`; `testing.meta.xml` and `release.meta.xml` build nothing and receive the release flow's copies |
| `kernel-cachyos/` | Kernel spec, config, CachyOS patch handling |
| `xpadneo/` | `xpadneo-kmp-cachyos`, KMP-only copy of Factory's xpadneo (`:Kernel`) |
| `xone/` | `xone-kmp-cachyos`, KMP-only copy of Factory's xone, signed (`:Kernel`) |
| `nvidia-open-driver-G07-signed/` | `nvidia-open-driver-G07-signed-kmp-cachyos`, KMP-only copy of Factory's non-CUDA G07 (`:Kernel`) |
| `settings/` | `varanus-settings`: sysctl, udev, zypp drop-in, systemd presets |
| `base/` | `varanus-base`: meta-package with hard requires on essentials |
| `desktop-kde/` | `varanus-desktop-kde`: meta-package requiring the KDE Plasma desktop and its apps; `-settings` (KWallet, SDDM defaults) and `-look` (Varanus global theme, colors, panel layout) |
| `klassy/` | `klassy` Plasma app style and window decoration, without its Qt 5 style |
| `plasmazones/` | `plasmazones` window snapping, tiling and scrolling for KWin, for the tiling bake-off; not on OBS yet |
| `plasma-panel-colorizer/` | `plasma-panel-colorizer` Plasma widget that styles panels (the top bar's pills), with its C++ plugin |
| `applet-window-buttons6/` | `applet-window-buttons6` Window Buttons Plasma widget: the active window's buttons in a panel, with its QML plugin. Shelved 2026-12-31: not on OBS, not required by any package (`openspec/changes/archive/2026-12-31-add-window-applets/`) |
| `plasma6-window-title-applet/` | `plasma6-window-title-applet` Window Title Plasma widget: the active window's title in a panel (noarch). Shelved 2026-12-31, as above |
| `beautyline-icon-theme/` | `beautyline-icon-theme` icon theme, artwork unmodified (noarch) |
| `plasma-theme/` | `varanus-plasma-theme` Plasma panel theme: Sweet Ambar Blue recolored to the Varanus palette at build time (noarch) |
| `secureboot/` | `varanus-secureboot`: MOK enrollment helper + login notification for Secure Boot |
| `release/` | `varanus-release`: os-release, the Varanus product, login texts, Tumbleweed's vendor group and dropped-package list (from `tools/release-sync`); replaces `openSUSE-release` |
| `repos/` | `varanus-repos`: our OBS repos as the zypp repo service `varanus`, the repo directory variable and the OBS project key |
| `firstboot/` | `varanus-firstboot`: first-login window (PyQt6) and polkit root helper that offer Packman codecs and NVIDIA's driver, with the vendors' pinned keys |
| `update/` | `varanus-update`: one update command (refresh, `zypper dup`, optimized copies), `varanus-hwcaps` for the glibc-hwcaps library copies, and a zypp plugin that reminds of missing ones |
| `installer/` | `varanus-installer`: Agama product file, image profile, post script and CPU check for the ISO |
| `unpattern/` | `varanus-unpattern`: one-time pattern removal for systems moved from Tumbleweed |
| `cpu-check/` | `varanus-cpu-check`: refuses installation on CPUs below x86-64-v3 |
| `needs-x86-64-v3-cpu/` | `varanus-needs-x86-64-v3-cpu`: marker built as RPM arch `x86_64_v3`, required by meta packages |
| `nvidia/` | `varanus-nvidia`: meta-package requiring NVIDIA's G07 userspace and our KMP if kernel-cachyos (`:Kernel`) |
| `gaming/` | `varanus-gaming`: meta-package requiring our `:Gaming` packages (`:Gaming`) |
| `ananicy-cpp/` | `ananicy-cpp` auto nice daemon (`:Gaming`) |
| `ananicy-rules-cachyos/` | CachyOS rules for ananicy-cpp (`:Gaming`) |
| `bottles/` | `Bottles` Wine prefix manager, imported from games:tools (`:Gaming`) |
| `game-devices-udev/` | `game-devices-udev` controller udev rules, without the Stadia flashing rules (`:Gaming`) |
| `patterns/` | `patterns-varanus`: software patterns, the optional apps in the installer's software step (removed after the install); Tumbleweed users may keep them (`:Core`) |
| `branding/` | `varanus-branding`: GRUB theme, Plymouth splash, logos and wallpapers; `art/` holds the art layers and `render` (docs/branding/README.md) |
| `images/` | Installer ISO: `_link` to Factory's `agama-installer` plus our kiwi file, pushed with `tools/push-images` |
| `.github/workflows/` | Scheduled upstream checks, ISO boot tests; `release.yml` tests the builds and releases them to `:Testing`, then `:Release` |
| `docs/` | Design notes and decisions |
| `docs/user/` | Guides for Varanus users (Secure Boot key enrollment; codecs and the NVIDIA driver; Xbox controller drivers; saved passwords and KDE Wallet) |
| `openspec/` | OpenSpec: `specs/` = shipped, verified behavior; `changes/` = behavior changes in progress and archived |
| `tests/` | Reproducible experiments and package tests |
| `tools/` | Dev tooling: `tw` (Tumbleweed tools container), `check`, `local-build`, `tw-pkg`, `kernel-bump`, `kmp-sync`, `release-sync`, `recommends-drift`, `vendor-keys-check`, `push-images`, `push-check`, `obs-release` (the release workflow's OBS calls) |
| `.claude/` | Claude Code config: rules, skills, hooks, agents |
| `.githooks/` | Git hooks (`git config core.hooksPath .githooks`) |
| `osc/` | osc working copies (gitignored) |
| `build-out/` | Local build output (gitignored) |

## Development

Requires Docker. Everything that needs Tumbleweed tooling runs in a container:

```bash
git config core.hooksPath .githooks   # once per clone: lint on commit
tools/check                           # lint the repo
tools/local-build tests/local-build   # toolchain smoke test (builds an RPM)
tools/tw-pkg info gamemode            # query current Tumbleweed
tools/tw                              # shell in the tools container
```

### Host tools

What the host runs itself, outside the container. Varanus doesn't ship these, and with
Recommends off nothing pulls them in, so install them after a fresh install. On Varanus or
Tumbleweed:

```bash
# Building and linting: git, Docker for tools/tw, gh for GitHub
sudo zypper in git docker docker-buildx gh
sudo systemctl enable --now docker
sudo usermod -aG docker "$USER"         # then log out and back in
# OpenSpec CLI (openspec/)
sudo zypper in nodejs-default npm-default
npm install -g --prefix ~/.local @fission-ai/openspec
# VM tests (tests/installer/, tests/lib/vm.sh): QEMU/KVM, ISO and FAT images,
# the QEMU monitor, screenshots
sudo zypper in qemu-x86 qemu-tools xorriso mtools socat ImageMagick
```

The VM tests also call `mkfs.btrfs`, `mkfs.ext4` and `mkfs.vfat` from `/usr/sbin`, which
Varanus installs by default.

## License

[MIT](LICENSE), except where a file says otherwise in an SPDX header:

- Kernel patches and kernel config: `GPL-2.0-only` (derived from Linux)
- Artwork (wallpapers, themes): `CC-BY-SA-4.0`
- Packaged upstream software keeps its own license

The name and logo are covered by [TRADEMARKS.md](TRADEMARKS.md), not by the license.
