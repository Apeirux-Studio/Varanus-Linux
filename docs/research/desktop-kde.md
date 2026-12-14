# varanus-desktop-kde: package list and Requires-only findings (2026-12-14)

For OpenSpec change `add-desktop-kde`, tasks 2.1 and 2.5. Tumbleweed snapshot 20261210 for the
solves; the container install used the repos of 2026-12-14.

Method: (1) `tools/recommends-drift-solve` with the installer's packages, varanus-gaming and the
draft list in place of `pattern:kde`, triaged with `tools/recommends-drift --from`; (2) the
draft list installed with `--no-recommends` in a throwaway `opensuse/tumbleweed` container.
The package and its test don't exist yet, so nothing here is tested on a booted system.

## Draft Requires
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
Proposed, not yet in a spec or the baseline.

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
  (task 2.4) looks unneeded; the 2.3 test and the ISO test still have to confirm it.
- **Session.** Only `plasmawayland.desktop` exists, but SDDM's `DefaultSession` is
  `/usr/share/xsessions/default.desktop`, which doesn't. Unverified: which session the
  greeter preselects. Check it in the ISO test.
- **Flathub.** flatpak-remote-flathub configures it: `flatpak remotes --system` lists flathub.
- **GameMode.** `gamemoded` calls `pkexec` for its CPU, GPU and sysctl helpers, but nothing
  requires the `pkexec` package and it wasn't installed. Read from the binary, not tested at runtime.
- `gst-inspect-1.0` wasn't installed by the list, so the container test has to install it itself.

## Gaps the drift audit can't see
Stock gets these from patterns, and the drift job only flags what a package on Varanus recommends.

- Player: **VLC** (`vlc`, with phonon-vlc-qt6), chosen by the user 2026-12-14. About 50 packages.
- VPN: **plasma6-nm-openvpn** (6 packages, 5 MB), chosen by the user 2026-12-14. Not
  OpenConnect or PPTP. WireGuard needs no plugin.
- Graphical package manager: **open**, the user asked how Myrlyn compares with YaST:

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
