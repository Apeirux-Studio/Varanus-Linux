# Planned system configuration (KDE edition)

Draft lists. Verify each item against current Tumbleweed when implementing.

## varanus-settings (desktop-agnostic; files under /usr/lib, user overrides in /etc)
Stock Tumbleweed values for each item: `docs/research/tw-defaults.md`.
- [x] sysctl: `vm.max_map_count = 1048576`, `kernel.split_lock_mitigate = 0` (0.1.0)
- [x] Writeback: `vm.dirty_ratio` 10, `vm.dirty_background_ratio` 3, per-device caps for
      USB (16 MiB) and HDD/removable/SD (256 MiB) disks (0.6.0; decisions.md "Writeback")
- [x] udev I/O scheduler: HDD `bfq` (0.1.0). NVMe `none` and SATA SSD `mq-deadline`
      are already the kernel defaults
- [x] `ntsync` in modules-load.d for Wine/Proton (0.1.0)
- [x] zypp drop-in `/usr/etc/zypp/zypp.conf.d/50-varanus.conf`: `solver.onlyRequires = true` (0.1.0)
- [x] zram via `zram-generator` (zram-size = ram, zstd) + swappiness 100, page-cluster 0
      (0.2.0; docs/research/zram.md)
- [x] sched-ext: Tumbleweed's `scx.service` with `scx_flash`, enabled by preset (0.3.0), not
      `scx_loader` (decisions.md; docs/research/sched-ext.md)
- [x] `ananicy-cpp` + CachyOS rules: packaged in `:Gaming` (2026-12-04); required by
      varanus-gaming 0.1.0, `ananicy-cpp.service` enabled by varanus-settings 0.4.0 preset
- [x] Audio stack as hard Requires in varanus-base 0.1.0: pipewire, wireplumber,
      pipewire-pulseaudio, pipewire-alsa (wireplumber only Recommends the PulseAudio
      server that Proton/winepulse uses). No global low-latency profile: Tumbleweed's
      PipeWire 1.6.12 already serves low-latency requests (min-quantum 32, PulseAudio
      clients down to 256/48000 = 5.3 ms), so lowering the default quantum would only add
      CPU wakeups and crackle risk (checked 2026-12-04)
- [x] GameMode in varanus-base 0.1.0, with the 32-bit libgamemodeauto and libgamemode.
      Its polkit rule and `limits.d` renice apply only to the `gamemode` group, so the
      installer must add the first user (`usermod -aG gamemode $USER` for existing users)
- [x] Limits: nothing to change. `nofile`: systemd's default 1024:524288 already covers
      esync. `memlock`: systemd's 8M stays; no consumer needs more, and CachyOS-Settings
      doesn't raise it either (checked 2026-12-09)
- Not settings files: Btrfs zstd compression goes in the image/installer fstab (roadmap
  Phase 5)
- [x] Fonts (decisions.md "Fonts", 2026-12-17): `varanus-base` requires Noto Sans for the major
  scripts, CJK included, `if fontconfig`; `varanus-settings` ships a fontconfig file for
  grayscale antialiasing. Shipped 2026-12-17 through `add-fonts`; evidence docs/research/fonts.md
- [x] systemd presets enabling the above (`80-varanus.preset`: scx, ananicy-cpp, lactd).
      Images still enable them explicitly in KIWI `config.sh` (roadmap Phase 2)
- Keep: SELinux, firewalld, snapper, CPU mitigations. Skip: TLP (conflicts with power-profiles-daemon)

## Preinstalled gaming software (varanus-base / gaming meta-package)
Sources and versions: decisions.md "Gaming package set" (audited 2026-12-05).
- Launchers: Steam (+ steam-devices), Lutris, Bottles (ours, `:Gaming`), ProtonPlus.
  Heroic is not preinstalled: it is an unchecked choice in the installer's software step
  (pattern `varanus_heroic`, Tumbleweed's `heroic-games-launcher`; decisions.md "Heroic",
  `openspec/changes/archive/2026-12-27-add-heroic/`)
- Compatibility: wine-staging (+ wine-gecko, wine-mono, and `selinux-policy-targeted-gaming`
  with SELinux, all Recommends upstream), winetricks, protontricks. Proton comes from
  Steam or ProtonPlus; no Proton RPM
- Tools: gamescope, MangoHud, GameMode, vkBasalt, GOverlay (64- and 32-bit where they apply)
- Graphics: Mesa, Vulkan for AMD, Intel and NVIDIA via NVK (64- and 32-bit), the AMD
  anti-lag layer, VA-API (Mesa-libva, intel-media-driver), all required by varanus-base
  0.5.0 / varanus-gaming 0.4.0 (decisions.md "GPU drivers"); LACT (`lactd.service`)
- Firmware and CPU microcode: required by varanus-base (decisions.md "Firmware")
- Controllers: steam-devices and game-devices-udev (ours, `:Gaming`, without the Stadia
  flashing rules), both required by varanus-gaming (docs/research/game-devices-udev.md);
  xpadneo/xone KMPs built for kernel-cachyos (KMP-only, Tumbleweed userspace; decisions.md "KMPs for kernel-cachyos")
- Flatpak with Flathub preconfigured. From Flathub: OBS Studio, Discord. The dock pins Discord
  only if it is installed before the user's first login (openspec `desktop-kde-look`, "Pinned
  apps"); installed later, it adds no pin of its own
- [x] Recommends audit (2026-12-09, docs/research/gaming-recommends.md): varanus-gaming
  0.4.0 adds ca-certificates-steamtricks, the AppIndicator typelib (Lutris) and vkSumi
  (GOverlay); varanus-base 0.5.0 adds libinput-udev. GTK/WebKit desktop Recommends (gvfs,
  udisks2, xdg-desktop-portal-gtk, fonts) are left to `varanus-desktop-kde`

## varanus-desktop-kde (Phase 5)
- [x] varanus-desktop-kde 0.1.0 (`:Core`, 2026-12-14). Evidence: docs/research/desktop-kde.md
- [x] GTK/desktop Requires as stock Tumbleweed KDE gets them: gvfs (+ backends, fuse),
  adwaita-fonts, cantarell-fonts, xdg-desktop-portal-gtk, gstreamer-plugins-good(-gtk),
  udisks2, plus gstreamer-plugins-bad and geoclue2 (decisions.md "Desktop Recommends",
  2026-12-13)
- [x] Package list from the Recommends audit (2026-12-12): KDE apps, SDDM, Plasma add-ons,
  KWallet PAM, Breeze, fonts and sounds for GTK apps, gvfs, ...
- [x] Flatpak with Flathub, not in the audit but needed: `flatpak`, `flatpak-remote-flathub`, `discover6-backend-flatpak`,
  `google-noto-coloremoji-fonts`
- [x] Also required (2026-12-14): VLC, plasma6-nm-openvpn, Myrlyn and the triage in
  docs/research/desktop-kde.md
- [x] Defaults in `varanus-desktop-kde-settings`: KWallet off (decisions.md "KWallet off by
  default"), the Breeze theme on the SDDM login screen
- [x] The Varanus look, default for a user who hasn't picked a theme (`varanus-desktop-kde`
  0.2.0, `:Core`, 2026-12-16; decisions.md "Desktop look"): Klassy style and title bars, the
  Varanus colors, the Varanus panel theme (Sweet Ambar Blue recolored), BeautyLine icons, a top
  bar of Panel Colorizer pills, a bottom dock, Konsole's Varanus profile. Behavior: openspec
  `desktop-kde-look`; evidence: docs/research/desktop-look.md. Login screen, splash and wallpaper
  come with branding (next item)
- [x] Branding (openspec change `add-branding`, `:Core`, 2026-12-19): the `varanus` SDDM login
  screen, the Plasma splash, lock screen and About page logo in `varanus-desktop-kde-look`
  0.4.0; the wallpaper (`varanus-wallpapers`) and logos (`varanus-logos`) from
  `varanus-branding` 0.1.0; the GRUB theme and Plymouth splash
  (`grub2-branding-varanus`, `plymouth-branding-varanus`) through `varanus-base` 0.8.0. A user's
  or admin's own pick stays across updates. Evidence: docs/research/branding.md. Hardware check
  (NVIDIA splash, real 4K screen) not yet
- [x] Baloo (`kf6-baloo-file`) with a vendor default that excludes game libraries (Steam, Lutris,
  Heroic, Bottles folders) and turns off content indexing, so installing a game doesn't
  trigger indexing I/O (user, 2026-12-12). A vendor `baloofilerc` works from `/usr/etc/xdg` in
  the session and from `/etc/xdg` always; stock Baloo already skips hidden folders, so Steam's
  and Bottles' default folders aren't indexed, but `~/Games` (Lutris, Heroic) is
  (docs/research/baloo.md, 2026-12-18). Shipped in `varanus-desktop-kde` 0.3.0
  (openspec `add-baloo-default`, 2026-12-18): `/usr/etc/xdg/baloofilerc`, names only, 11 game
  folders excluded
- [x] Browser: Brave from Brave's RPM repo (decisions.md "Browser"; openspec `add-brave`, ISO
  Build15.3, 2026-12-17). Brave finds plasma6-browser-integration's native messaging host with
  nothing shipped (docs/research/brave.md task 1.2). The dock pins Brave
  only if it is installed before the user's first login (openspec `desktop-kde-look`, "Pinned
  apps"); installed later, it adds no pin of its own
- [x] Command-line clipboard: `wl-clipboard` (`wl-copy`, `wl-paste`), so CLI tools such as
  `gh auth login` can copy (openspec `add-clipboard-cli`; `varanus-desktop-kde` 0.6.0 in
  `:Release`, 2026-12-30). Evidence: docs/research/desktop-kde.md "Command-line clipboard"

## Identity and repos (varanus-release, varanus-repos; `:Core`, 2026-12-24)
- [x] os-release, product and login texts: `varanus-release` replaces `openSUSE-release`
      (Varanus OS in `hostnamectl`, GRUB titles, the console greeting; Varanus is the base
      product). Spec `system-identity` (change add-release-package); evidence:
      docs/research/release-package.md
- [x] Our OBS repos as the zypp repo service `varanus` with our OBS key (`varanus-repos`), no
      plain Varanus repo file on an installed system. Spec `update-repos`
- [x] One repo, `:Release`, for installed systems and the installer ISO: only builds that
      passed the daily release test (`varanus-repos` 0.2.0, `varanus-installer` 0.3.0, ISO
      Build6.6, 2026-12-26). Change add-release-flow; docs/research/release-flow.md

## First-boot helper (standalone, not KDE-specific)
Neither the codecs nor the NVIDIA driver can be built or bundled on public OBS.
- [x] Opt-in codecs: Packman Essentials switch list + OpenH264 (`varanus-firstboot` 0.1.3,
      2026-12-23; `openspec/changes/archive/2026-12-23-add-first-boot-helper/`;
      docs/research/firstboot.md)
- [x] Opt-in NVIDIA repo + driver, waiting for the signing certificate under Secure Boot
      (`varanus-firstboot` 0.1.3, 2026-12-23). Real NVIDIA GPU: not yet
- [ ] Browsers: Chrome, Chromium, Firefox, Vivaldi (decisions.md "Browser")

## Left out of the KDE edition (installable later, never locked)
- Kontact/Akonadi suite (KMail, KOrganizer, …), bundled KDE games
- Remaining YaST modules (Myrlyn kept for package management)
- PackageKit (Discover uses the Flatpak backend only)
- LibreOffice, printing and scanning stacks: offered as optional
