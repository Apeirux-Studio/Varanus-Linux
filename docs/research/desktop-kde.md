# varanus-desktop-kde: package list and Requires-only findings (2026-12-14)

For OpenSpec change `add-desktop-kde`, tasks 2.1 and 2.5. Tumbleweed snapshot 20261210 for the
solves; the container install used the repos of 2026-12-14.

Method: (1) `tools/recommends-drift-solve` with the installer's packages, varanus-gaming and the
draft list in place of `pattern:kde`, triaged with `tools/recommends-drift --from`; (2) the
draft list installed with `--no-recommends` in a throwaway `opensuse/tumbleweed` container.
The package is now `desktop-kde/` 0.1.0 (2026-12-14); its spec has the final list. Nothing here
is tested on a booted system except in "VM run" below.

## Results with the built package (2026-12-14)
- Container: `tests/varanus-desktop-kde/install-test.sh` passes 65/65 (1522 packages without gaming;
  repro command in its header). `tests/varanus-base/install-test.sh` passes 45/45 with 0.6.3.
- Drift solve with the local RPMs (snapshot 20261210): 1971 packages against 2216 on stock, nothing
  untriaged. 63 baseline entries turn stale; tasks 4.1 and 4.2 remove them.
- `tools/tw-pkg plan` on our RPMs lists 267 more packages on stock. Baseline skips and what they
  pull cover most. The rest, found by matching the installed packages' Recommends and the extras'
  Supplements, isn't in the baseline because the drift job doesn't report it:

| Package | Pulled in stock by | Outcome |
|---|---|---|
| xdg-utils | myrlyn | **required** (base): `xdg-open` was missing, and Wine's winebrowser, Lutris and Myrlyn call it |
| mokutil-bash-completion | mokutil | **required** (base) if mokutil, like the other completions |
| gvfs-backend-gphoto | gvfs and libgphoto2 | skipped, like the gvfs AFC and Samba backends |
| nss-mdns | libKF6DNSSD6 | skipped: needs avahi, which is skipped |
| gstreamer-libnice | libnice10 and gstreamer | skipped: WebRTC in GStreamer, no default app found that needs it |
| ghostscript, cifs-utils | ImageMagick, samba-client | skipped: installable later |
| Mesa-demo, ntsync-autoload, 32-bit extras | gaming set | gaming-recommends.md |

  The drift job misses a package that stock *requires* through something Varanus leaves out, even
  if a package on Varanus also recommends it (inferred from the solver output). Run the plan too.
- Plasma links `libpackagekitqt6-2`, a client library. The PackageKit daemon isn't installed.
- `zypper rm kate` also removes `kate-plugins`, Kate's own subpackage, and no other app.

## VM run with Secure Boot on (2026-12-14, task 3.2)
Stock Agama ISO, varanus-installer 0.2.5, local RPMs (varanus-desktop-kde from before the review
follow-up below): `tests/installer/agama-vm-test.sh`, command in docs/roadmap.md. 10 minutes to
install, 1986 packages, 1 failure (the test's own USB image path, fixed since).

- On kernel-default (first boot) and kernel-cachyos (second boot): graphical.target, SDDM
  greeter, login by keyboard, a Wayland session with plasmashell on standard VGA, KWallet off.
- The greeter preselects "Plasma (Wayland)", although `DefaultSession` names a missing file.
- All 13 default apps start and keep running; no core dumps.
- `udisksctl` mounts a hot-plugged USB disk as the first user with no password. Checked by the
  script on the second boot, by hand on the first.
- Agama asks nothing about Steam's license.
- **The password field is hidden.** With no `[Theme] Current`, SDDM loads its built-in theme, and
  that opens an on-screen keyboard over the password field. Typing still works, so the checks
  pass. Stock Tumbleweed gets its theme from `plasma6-sddm-theme-openSUSE`, which Varanus skips as
  branding. Tried by hand before the second boot: `Current=breeze` in
  `/usr/lib/sddm/sddm.conf.d/50-varanus.conf` shows KDE's Breeze login (from plasma6-desktop,
  already installed) with the password field visible and focused. The greeter's journal line
  `Loading theme configuration from` tells the two apart: `qrc:/theme/theme.conf` is the built-in
  one. Packaged the same day in `varanus-desktop-kde-settings` (`50-varanus-theme.conf`), and the
  VM test now checks that line.

### Rerun with the final RPMs (2026-12-14)
Local RPMs with the review follow-up and the Breeze login theme, same script and stock Agama ISO,
1984 packages. No core dumps in either run.

| Secure Boot | Kernels | Result |
|---|---|---|
| on | kernel-default, then kernel-cachyos after the enrollment | 65 pass, 0 fail |
| off (`SECUREBOOT=0`) | kernel-cachyos | 56 pass, 0 fail |

The screenshots show the Breeze login with the password field visible and focused in both runs.

### Our ISO, Build15.2 (2026-12-14, task 3.4)
varanus-installer 0.2.5-1.1 on the ISO, packages from `:Core` only (no local RPMs):
`MIRROR=1 ISO=build-out/vm/varanus-iso/15.2/varanus-installer*.iso tests/installer/agama-vm-test.sh`.

| Secure Boot | Kernels | Result |
|---|---|---|
| on | kernel-default, then kernel-cachyos | 69 pass, 0 fail |
| off (`SECUREBOOT=0`) | kernel-cachyos | 60 pass, 0 fail |

1984 packages, no patterns but the hwcaps one, no core dumps. Not checked:
clicking a USB drive in Dolphin, a search in Discover, real hardware. GTK file dialogs: next section.

## GTK file dialogs (2026-12-14, task 3.5)
Claude drove the Secure Boot off install from Build15.2 (an overlay of its disk) and read the
screenshots: a mounted USB disk, one file in the trash, small PyGObject scripts that open a file
chooser as the first user. GTK 3.24.52 and 4.24.2, xdg-desktop-portal-kde6 6.8.4.

| Dialog | Which one opens | USB disk | Trash in the sidebar |
|---|---|---|---|
| GTK 4 `FileDialog`; GTK 3 `FileChooserNative` with `GTK_USE_PORTAL=1` | KDE's own, through the portal | yes | yes |
| GTK 3 `FileChooserDialog`, `FileChooserNative` | GTK's, Breeze GTK theme | yes | only if the app sets `local-only` to false (GTK's default is true) |
| GTK 4 `FileChooserDialog` | GTK's, Breeze GTK theme | yes | no: GTK sets `show-trash` to false |

- The portal dialog is KDE's because `/usr/share/xdg-desktop-portal/kde-portals.conf` has
  `default=kde`. Varanus ships no portal setting. The GTK portal isn't used for file dialogs.
- gvfs works: both GTK versions open `trash:///` and list the trashed file.
- Lutris (GTK 3) starts in the Breeze GTK theme, with Breeze icons and Noto Sans. Its own file
  dialog wasn't opened.

## Location off
What it means for Night Light, weather widgets and browsers, and how to turn it on:
docs/research/geoclue.md (Night Light's fallback is read from the source, not tested).

## Review follow-up (2026-12-14, task 2.6)
Solved and tested in an `opensuse/tumbleweed` container with the repos of 2026-12-14.

| Package | Outcome |
|---|---|
| desktop-data | **dropped**. The KDE pattern requires it, but it is only a capability of `desktop-data-openSUSE`. Without it the solve loses that package and `wallpaper-branding-openSUSE`, and no openSUSE desktop branding is left |
| adwaita-icon-theme | **required**: libgtk-3-0 only Recommends it. The gaming set already brings it (libgtk-4-1 requires it) |
| openal-soft-data | not required: the HRTF data is built into libopenal1, and steam requires the package anyway |
| xdg-utils-screensaver | skipped: needs Perl modules. VLC and Lutris inhibit the screensaver over D-Bus; Wine calls `xdg-screensaver` only to start it (`start_screensaver` in winex11.drv/window.c, 12.0-rc1) |

**desktop-data.** It ships `/etc/xdg/menus/applications.menu`, a YaST menu and a cursor theme
script. Plasma sets `XDG_MENU_PREFIX=plasma-` and reads its own `plasma-applications.menu`:
`kbuildsycoca6 --menutest` lists the apps in their categories without desktop-data. KService has
a built-in fallback menu when the prefix isn't set (a string in libKF6Service, not tested).

## Draft Requires
`desktop-data` in this list was dropped later ("Review follow-up" above).

The draft of 2.1. The spec adds the "Require" rows below, VLC, plasma6-nm-openvpn and Myrlyn.

Against the `pattern:kde` stand-in the list loses only the three pattern packages
(1704 packages become 1892; stock has 2216).

- Conditional: `(plasma6-nm if NetworkManager)`, `(plasma6-pa if (pulseaudio or pipewire-alsa))`,
  `(signon-kwallet-extension if signond)`. Also `varanus-base`, `varanus-needs-x86-64-v3-cpu`.
- Planned list (KDE pattern Requires, baseline `(planned)`, "Desktop Recommends"):
adobe-sourcecodepro-fonts, adwaita-fonts, ark, aurorae6, bluedevil6, breeze6-wallpapers,
cantarell-fonts, ddcutil-i2c-udev-rules, desktop-data, discover6, discover6-backend-flatpak,
discover6-notifier, dolphin, ffmpegthumbs, flatpak, flatpak-kcm6, flatpak-remote-flathub,
geoclue2, google-noto-coloremoji-fonts, gstreamer-plugins-bad, gstreamer-plugins-good,
gstreamer-plugins-good-gtk, gtk3-metatheme-breeze6, gtk4-metatheme-breeze6, gvfs,
gvfs-backends, gvfs-fuse, gwenview, kate, kcalc, kdegraphics-thumbnailers,
kde-gtk-config6-gtk3, kdeplasma6-addons, kf6-baloo-file, kf6-qqc2-desktop-style, konsole,
ksshaskpass6, kwalletmanager, libcanberra-gtk3-module, libdisplay-info-tools,
libksysguard6-plugins, Mesa-demo-egl, mobile-broadband-provider-info, ocean-sound-theme6,
okular, pam_kwallet6, pinentry-qt6, plasma6-browser-integration, plasma6-desktop-emojier,
plasma6-disks, plasma6-session, plasma6-systemmonitor, plasma6-thunderbolt,
polkit-default-privs, poppler-data, qalculate-data, qca-qt6-plugins, sddm-kcm6, sddm-qt6,
sensors, sound-theme-freedesktop, spectacle, udisks2, xdg-desktop-portal-gtk,
xwaylandvideobridge

## Triage of the 36 new Recommends and 2 hwcaps libraries
Applied 2026-12-14: in `desktop-kde/`, `base/` (0.6.3) and docs/recommends-baseline.txt.
`phonon-vlc-lang` came up with VLC: skipped, installed through `locale()`.

| Package | Proposal |
|---|---|
| xf86-input-libinput | Require: see "Login screen" |
| unar | Require: Ark opens RAR files (game mods) through it |
| bluez-obexd | Require: Bluetooth file transfer in bluedevil6 |
| kio-fuse | Require: network files opened from Dolphin in non-KDE apps |
| discover6-backend-fwupd | Require: firmware updates in Discover |
| libmbim, usb_modeswitch | Require if ModemManager: laptop and USB-stick modems |
| markdownpart, svgpart | Require: previews in Kate and Ark (under 250 KB together) |
| p11-kit-server | Require: Flatpak apps see the host's CA certificates |
| urw-base35-fonts-D050000L | Require: Zapf Dingbats symbols in PDFs (33 KB) |
| kImageAnnotator-lang | Require: no `locale()` provides, so it is lost in every language |
| phonon-vlc-qt6 | Require: comes with VLC (below); Okular is the only Phonon user |
| pkexec | Require in **varanus-base**: see "GameMode" |
| libtesseract5-x86-64-v3, libwavpack1-x86-64-v3 | `(X-x86-64-v3 if X)` in **varanus-base** |
| xf86-input-evdev, xf86-input-joystick, xf86-input-wacom, xf86-video-vesa, xorg-x11-driver-video | Skip: legacy X11 drivers; libinput and the server's modesetting driver cover the login screen |
| feh, xdmbgrd, xinit | Skip: for xdm, which SDDM only pulls in |
| bluez-cups, sbc | Skip: printing; command-line codec tools |
| gcr-ssh-agent, gcr-viewer | Skip: GNOME helpers; ksshaskpass6 instead |
| discover6-backend-packagekit | Skip: no PackageKit (decisions.md) |
| kuiviewer, lrzip, lzop, phononsettings-qt6 | Skip: installable later |
| konsole-part-lang, phonon4qt5-lang | Skip: installed through `locale()` |
| plymouth-dracut | Skip for now: Plymouth comes with the branding change |

## Findings
- **Login screen.** Tumbleweed's SDDM greeter runs on X11 (`/usr/lib/sddm/sddm.conf.d/00-general.conf`
  has only an `[XDisplay]` section). With Requires only, the sole X input driver installed is
  `inputtest_drv.so`: `xf86-input-libinput` only Supplements xorg-x11-server. Inferred: without
  it the login screen has no keyboard or mouse. Check it in the ISO test.
- **Display manager.** `display-manager.service` is enabled as an alias of
  `display-manager-legacy.service` (preset `95-default-SUSE.preset`), `sddm` is the default
  alternative and `systemctl get-default` says graphical.target. So design.md D4's fallback
  (task 2.4) isn't needed in the container test; the ISO test still has to confirm it.
- **Session.** Only `plasmawayland.desktop` exists, but SDDM's `DefaultSession` is
  `/usr/share/xsessions/default.desktop`, which doesn't. Unverified: which session the
  greeter preselects. Check it in the ISO test.
- **Flathub.** flatpak-remote-flathub configures it: `flatpak remotes --system` lists flathub.
- **GameMode.** `gamemoded` calls `pkexec` for its CPU, GPU and sysctl helpers, but nothing
  requires the `pkexec` package and it wasn't installed. Read from the binary, not tested at runtime.
- `gst-inspect-1.0` is in `gstreamer-utils`, which the container test installs itself.

## Gaps the drift audit can't see
Stock gets these from patterns, and the drift job only flags what a package on Varanus recommends.

- Player: **VLC** (`vlc`, with phonon-vlc-qt6), chosen by the user 2026-12-14. About 50 packages.
- VPN: **plasma6-nm-openvpn** (6 packages, 5 MB), chosen by the user 2026-12-14. Not
  OpenConnect or PPTP. WireGuard needs no plugin.
- Graphical package manager: **Myrlyn**, chosen by the user 2026-12-14 (decisions.md). Its
  `myrlyn-sudo` launcher uses `sudo -A` with its own password prompt; its only Recommends is
  xdg-utils. Compared with YaST:

| | Myrlyn 1.1.2 | YaST software module (yast2-packager 5.0.13, control center, Qt selector) |
|---|---|---|
| Adds to the draft list | 1 package, 1.6 MB | 112 packages, 170 MB (Qt 5, KF5, Ruby) |
| Toolkit | Qt 6 | Qt 5 |
| Updates | updates view with a dist-upgrade (`zypper dup`) mode | not checked |
| Without root | read-only browsing | no, per Myrlyn's README |
| Scope | packages, patterns, repos | one of many YaST modules (bootloader, disks, services, ...) |
| Last release seen | 2026-11-22 | yast2 5.0.21, 2026-05-12 |

  Sources: RPM changelogs and dry-run installs, 2026-12-14; https://github.com/shundhammer/myrlyn
  (same author as YaST's Qt package selector; its README says YaST will be phased out in favor
  of Agama and Cockpit). No official removal date for YaST in Tumbleweed was found.

## Command-line clipboard (2026-12-29, openspec add-clipboard-cli)

On the user's machine `gh auth login` couldn't copy its one-time code: the KDE edition had no
clipboard tool. `varanus-desktop-kde` 0.6.0 requires `wl-clipboard` (`wl-copy`, `wl-paste`).

| Check | Result |
|---|---|
| `tools/tw-pkg info wl-clipboard` (snapshot 20261227) | 2.3.0-1.5, 174.6 KiB; Requires glibc and `libwayland-client.so.0`; Recommends `shared-mime-info`, `xdg-utils`, `mailcap` |
| `tools/tw-pkg rdeps wl-clipboard` | recommended by deskflow, ibus-typing-booster, neovim, password-store, pi-coding-agent, waynergy, the sway and hyprland patterns; no KDE package or pattern |
| gh's clipboard (cli/cli trunk 19a8e684264c, 2026-12-29; Tumbleweed ships gh 2.108.0) | `gh auth login --clipboard` (or config `clipboard: enabled`) copies through `github.com/atotto/clipboard` v0.1.4. Its `clipboard_unix.go`: with `WAYLAND_DISPLAY` set it uses `wl-copy` when `wl-copy` and `wl-paste` are both on PATH, else `xclip`, `xsel`, then Termux; with none, "No clipboard utilities available" |
| `tests/varanus-desktop-kde/install-test.sh` (container, Requires only, local 0.6.0, 2026-12-29) | 154 PASS, 0 FAIL. `wl-clipboard` installed, `wl-copy` and `wl-paste --version` run. Of its Recommends, `shared-mime-info` and `xdg-utils` come anyway; `mailcap` doesn't, and isn't needed for text (see the VM row) |
| `MIRROR=1 LOCAL_RPMS=build-out/desktop-kde TW_MIRROR=https://ftp.fau.de/opensuse tests/installer/agama-vm-test.sh` (stock Agama ISO, Secure Boot on, local 0.6.0, 2026-12-29) | 263 PASS, 0 FAIL. On both boots (kernel-default, then kernel-cachyos): the user manager has `WAYLAND_DISPLAY=wayland-1`; `printf %s <random> \| wl-copy`, then `wl-paste -n` in the same unit gives it back, and Klipper's `getClipboardContents` (D-Bus `org.kde.klipper`) returns it. No focused window was needed, and `mailcap` wasn't installed |
| `ISO=build-out/vm/varanus-iso/7.5/varanus-installer.x86_64-0.1.0-Varanus_KDE-Build7.5.iso tests/installer/agama-vm-test.sh` (published ISO Build7.5, Secure Boot on, packages from `:Release` after release run 52740755098, 2026-12-30) | 259 PASS, 0 FAIL. `varanus-desktop-kde-0.6.0-1.1` installed; on both boots `WAYLAND_DISPLAY=wayland-1` and the `wl-copy`/`wl-paste` round-trip passes. Log `build-out/vm/clipboard-3.2.out` |
