#
# spec file for package varanus-desktop-kde
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

%define lnf_id io.github.nwyfre.varanus.desktop
%define lnf_dir %{_datadir}/plasma/look-and-feel/%{lnf_id}
Name:           varanus-desktop-kde
Version:        0.3.0
Release:        0
Summary:        Varanus OS KDE Plasma desktop
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
Source0:        LICENSE
Source1:        kwalletrc
Source2:        50-varanus-theme.conf
Source3:        Varanus.colors
Source4:        look-and-feel-metadata.json
Source5:        look-and-feel-defaults
Source6:        look-and-feel-layout.js
Source7:        look-and-feel-preview.png
Source8:        kdeglobals
Source9:        klassyrc
Source10:       CC-BY-SA-4.0.txt
Source11:       Varanus.colorscheme
Source12:       Varanus.profile
Source13:       konsolerc
Source14:       varanus-launcher.svg
Source15:       baloofilerc
# Owns the launcher icon's directories, for the build's file list check.
BuildRequires:  hicolor-icon-theme
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true and installs
# no patterns (docs/decisions.md "Patterns and recommends"). spec-cleaner sorts the list
# below, so the reasons are collected here. Sources and triage: docs/research/desktop-kde.md.
# - Plasma, SDDM and the default apps: what Tumbleweed's KDE patterns Require, and what
#   they and the KDE packages only Recommend (Recommends audit, snapshot 20261210). What
#   is left out has a reason in docs/recommends-baseline.txt.
# - xf86-input-libinput: Tumbleweed's SDDM greeter runs on X11, and this driver only
#   Supplements the X server. Without it the server has no input driver for the login
#   screen's keyboard and mouse. Plasma itself runs on Wayland.
# - GTK apps on Plasma (docs/decisions.md "Desktop Recommends"): gvfs with its backends
#   and fuse, the GTK portal, the Breeze GTK themes, Adwaita and Cantarell fonts, sounds.
#   adwaita-icon-theme: GTK 3 only Recommends it, for icons the Breeze theme lacks.
# - Not desktop-data, which the KDE pattern requires: it brings the openSUSE wallpapers and
#   a menu file Plasma doesn't read (docs/research/desktop-kde.md "desktop-data").
# - Media: GStreamer's good and bad plugins (Tumbleweed's redistributable builds). VLC is
#   the player; phonon-vlc-qt6 is the Phonon backend Okular uses.
# - geoclue2 gives no location until the user turns it on: varanus-settings ships the
#   drop-in (docs/decisions.md "Location service off by default").
# - Flatpak with Flathub as a system remote. Discover gets its Flatpak and fwupd backends
#   and no PackageKit backend; Myrlyn is the graphical tool for RPM packages and repos
#   (docs/decisions.md "Graphical package manager"). p11-kit-server lets Flatpak apps see
#   the system's CA certificates.
# - Helpers that their users only Recommend: unar and 7zip (RAR and 7z in Ark), bluez-obexd
#   (Bluetooth file transfer), kio-fuse (network files in non-KDE apps), markdownpart and
#   svgpart (previews in Kate and Ark), urw-base35-fonts-D050000L (Zapf Dingbats in PDFs),
#   udisks2 (removable drives).
# - kImageAnnotator-lang (Gwenview's annotation tools) provides no locale(), so with
#   Recommends off it would be missing in every language.
# - "(X if Y)": add-ons that only make sense with Y: the network and volume applets, the
#   KWallet link for signond, and the tools that laptop and USB-stick modems need.
# - varanus-desktop-kde-look: the Varanus theme and panel layout (subpackage below).
# - Klassy, the look's app style and title bars, is required here like a default app, so
#   removing it keeps the rest of the look; Plasma falls back to Breeze for those two
#   (docs/decisions.md "Desktop look"). Built for x86-64-v3, so it comes through the CPU
#   marker (docs/decisions.md "CPU check").
Requires:       (klassy if varanus-needs-x86-64-v3-cpu)
Requires:       (libmbim if ModemManager)
Requires:       (plasma6-nm if NetworkManager)
Requires:       (plasma6-nm-openvpn if NetworkManager)
Requires:       (plasma6-pa if (pulseaudio or pipewire-alsa))
Requires:       (signon-kwallet-extension if signond)
Requires:       (usb_modeswitch if ModemManager)
Requires:       7zip
Requires:       Mesa-demo-egl
Requires:       adobe-sourcecodepro-fonts
Requires:       adwaita-fonts
Requires:       adwaita-icon-theme
Requires:       ark
Requires:       aurorae6
Requires:       bluedevil6
Requires:       bluez-obexd
Requires:       breeze6-wallpapers
Requires:       cantarell-fonts
Requires:       ddcutil-i2c-udev-rules
Requires:       discover6
Requires:       discover6-backend-flatpak
Requires:       discover6-backend-fwupd
Requires:       discover6-notifier
Requires:       dolphin
Requires:       ffmpegthumbs
Requires:       flatpak
Requires:       flatpak-kcm6
Requires:       flatpak-remote-flathub
Requires:       geoclue2
Requires:       google-noto-coloremoji-fonts
Requires:       gstreamer-plugins-bad
Requires:       gstreamer-plugins-good
Requires:       gstreamer-plugins-good-gtk
Requires:       gtk3-metatheme-breeze6
Requires:       gtk4-metatheme-breeze6
Requires:       gvfs
Requires:       gvfs-backends
Requires:       gvfs-fuse
Requires:       gwenview
Requires:       kImageAnnotator-lang
Requires:       kate
Requires:       kcalc
Requires:       kde-gtk-config6-gtk3
Requires:       kdegraphics-thumbnailers
Requires:       kdeplasma6-addons
Requires:       kf6-baloo-file
Requires:       kf6-qqc2-desktop-style
Requires:       kio-fuse
Requires:       konsole
Requires:       ksshaskpass6
Requires:       kwalletmanager
Requires:       libcanberra-gtk3-module
Requires:       libdisplay-info-tools
Requires:       libksysguard6-plugins
Requires:       markdownpart
Requires:       mobile-broadband-provider-info
Requires:       myrlyn
Requires:       ocean-sound-theme6
Requires:       okular
Requires:       p11-kit-server
Requires:       pam_kwallet6
Requires:       phonon-vlc-qt6
Requires:       pinentry-qt6
Requires:       plasma6-browser-integration
Requires:       plasma6-desktop-emojier
Requires:       plasma6-disks
Requires:       plasma6-session
Requires:       plasma6-systemmonitor
Requires:       plasma6-thunderbolt
Requires:       polkit-default-privs
Requires:       poppler-data
Requires:       qalculate-data
Requires:       qca-qt6-plugins
Requires:       sddm-kcm6
Requires:       sddm-qt6
Requires:       sensors
Requires:       sound-theme-freedesktop
Requires:       spectacle
Requires:       svgpart
Requires:       udisks2
Requires:       unar
Requires:       urw-base35-fonts-D050000L
Requires:       varanus-base
Requires:       varanus-desktop-kde-look = %{version}
Requires:       varanus-desktop-kde-settings = %{version}
Requires:       varanus-needs-x86-64-v3-cpu
Requires:       vlc
Requires:       xdg-desktop-portal-gtk
Requires:       xf86-input-libinput
Requires:       xwaylandvideobridge
BuildArch:      noarch

%description
Metapackage that hard-requires the KDE Plasma desktop of Varanus OS, on top of
varanus-base, since Varanus ignores Recommends and installs no patterns:
- Plasma on Wayland with the SDDM login screen
- Dolphin, Konsole, Kate, Ark, Gwenview, Okular, Spectacle, KCalc and System
  Monitor, and VLC as the media player
- Discover for Flatpak apps (with Flathub) and firmware updates, and Myrlyn for
  RPM packages and repositories
- Network, volume, Bluetooth, disk and Thunderbolt settings, and OpenVPN
- What GTK apps expect: gvfs, the GTK portal, Breeze GTK themes, fonts
- GStreamer plugins for open media formats
- GeoClue for apps that use a location, off until the user turns it on
- The Varanus look (varanus-desktop-kde-look) and its app style and title
  bars, Klassy

Removing a default app also removes this metapackage and the app's own add-ons,
but no other default app.

%package settings
Summary:        Varanus OS defaults for the KDE Plasma desktop
License:        MIT

%description settings
System-wide defaults for KDE Plasma on Varanus OS:
- KWallet is off. Each user can turn it on in System Settings.
- File search indexes file names only, and never the folders games are
  installed in. Each user can change both in System Settings > File Search.
- The SDDM login screen uses the Breeze theme.

This is separate from varanus-desktop-kde, which goes away when a default app is
removed. The defaults stay.

%package look
Summary:        Varanus OS look for the KDE Plasma desktop
# The theme's preview picture is artwork: CC-BY-SA-4.0 (docs/decisions.md "License").
License:        MIT AND CC-BY-SA-4.0
# Panel Colorizer is built for x86-64-v3, so it comes through the CPU marker
# (docs/decisions.md "CPU check"). The look requires the parts it can't do without, so
# removing one removes the look, and Plasma goes back to Breeze at the next login
# (openspec add-kde-look, design.md D2). Not Klassy: the meta-package requires it, and
# without it only the app style and title bars fall back to Breeze. Also what the theme
# and the layout name: the bar's widgets (plasma6-workspace and plasma6-desktop), the
# CPU, GPU and memory sensors (ksystemstats6) and the cursors. Not plasma6-systemmonitor,
# the System Monitor app: removing a default app must leave the look in place.
Requires:       (plasma-panel-colorizer if varanus-needs-x86-64-v3-cpu)
Requires:       beautyline-icon-theme
Requires:       breeze6-cursors
# The launcher icon's directories.
Requires:       hicolor-icon-theme
Requires:       ksystemstats6
Requires:       plasma6-desktop
Requires:       plasma6-workspace
Requires:       varanus-needs-x86-64-v3-cpu
Requires:       varanus-plasma-theme

%description look
The default look of KDE Plasma on Varanus OS, as a global theme named Varanus:
- Klassy app style and title bars, with rounded corners
- The Varanus color scheme (navy, teal and amber) and panel theme
- BeautyLine icons
- Konsole in the Varanus colors
- A plain desktop with no icons
- A top bar of floating pills: app launcher, clock, CPU, GPU and memory use,
  and the system tray
- A dock at the bottom that moves out of the way of windows, with pins for
  Brave, Steam, Lutris, Discord, Konsole and Dolphin, if installed

It is the default for users who haven't picked a global theme, and only a new
user's first login sets up the panels. Users can pick another theme in System
Settings.

%prep
cp %{SOURCE0} %{SOURCE10} .

%build

%install
install -Dpm 0644 %{SOURCE1} %{buildroot}%{_sysconfdir}/xdg/kwalletrc
install -Dpm 0644 %{SOURCE15} %{buildroot}%{_distconfdir}/xdg/baloofilerc
install -Dpm 0644 %{SOURCE2} %{buildroot}%{_prefix}/lib/sddm/sddm.conf.d/50-varanus-theme.conf
install -Dpm 0644 %{SOURCE3} %{buildroot}%{_datadir}/color-schemes/Varanus.colors
install -Dpm 0644 %{SOURCE4} %{buildroot}%{lnf_dir}/metadata.json
install -Dpm 0644 %{SOURCE5} %{buildroot}%{lnf_dir}/contents/defaults
install -Dpm 0644 %{SOURCE6} %{buildroot}%{lnf_dir}/contents/layouts/org.kde.plasma.desktop-layout.js
install -Dpm 0644 %{SOURCE7} %{buildroot}%{lnf_dir}/contents/previews/preview.png
install -Dpm 0644 %{SOURCE8} %{buildroot}%{_distconfdir}/xdg/kdeglobals
install -Dpm 0644 %{SOURCE9} %{buildroot}%{_distconfdir}/xdg/klassy/klassyrc
install -Dpm 0644 %{SOURCE11} %{buildroot}%{_datadir}/konsole/Varanus.colorscheme
install -Dpm 0644 %{SOURCE12} %{buildroot}%{_datadir}/konsole/Varanus.profile
install -Dpm 0644 %{SOURCE13} %{buildroot}%{_distconfdir}/xdg/konsolerc
install -Dpm 0644 %{SOURCE14} %{buildroot}%{_datadir}/icons/hicolor/scalable/apps/varanus-launcher.svg

%check
# The vendor file, the theme's Id and its directory name must agree, the theme's
# version must follow the package's, and the defaults must name the parts this
# package requires. The install test checks that each of them is on disk.
grep -qx 'LookAndFeelPackage=%{lnf_id}' %{buildroot}%{_distconfdir}/xdg/kdeglobals
grep -q '"Id": "%{lnf_id}"' %{buildroot}%{lnf_dir}/metadata.json
grep -q '"Version": "%{version}"' %{buildroot}%{lnf_dir}/metadata.json
for line in widgetStyle=Klassy ColorScheme=Varanus Theme=BeautyLine name=Varanus \
            library=org.kde.klassy; do
  grep -qx "$line" %{buildroot}%{lnf_dir}/contents/defaults
done
grep -qx 'Name=Varanus' %{buildroot}%{_datadir}/color-schemes/Varanus.colors
# konsolerc names the profile, and the profile names the color scheme.
grep -qx 'DefaultProfile=Varanus.profile' %{buildroot}%{_distconfdir}/xdg/konsolerc
grep -qx 'ColorScheme=Varanus' %{buildroot}%{_datadir}/konsole/Varanus.profile
# File search: names only, and ~/Games among the excluded folders.
grep -qx 'only basic indexing=true' %{buildroot}%{_distconfdir}/xdg/baloofilerc
grep -q '^exclude folders\[\$e\]=\$HOME/Games/,' %{buildroot}%{_distconfdir}/xdg/baloofilerc

%files
%license LICENSE

%files look
%license LICENSE CC-BY-SA-4.0.txt
%dir %{_datadir}/color-schemes
%{_datadir}/color-schemes/Varanus.colors
%dir %{_datadir}/plasma
%dir %{_datadir}/plasma/look-and-feel
%{lnf_dir}/
# Vendor defaults in /usr/etc/xdg: Plasma reads them there, after /etc/xdg (design.md D3).
%dir %{_distconfdir}/xdg
%{_distconfdir}/xdg/kdeglobals
%dir %{_distconfdir}/xdg/klassy
%{_distconfdir}/xdg/klassy/klassyrc
%{_distconfdir}/xdg/konsolerc
# Owned here too: the look doesn't require Konsole, a default app the user may remove.
%dir %{_datadir}/konsole
%{_datadir}/konsole/Varanus.colorscheme
%{_datadir}/konsole/Varanus.profile
%{_datadir}/icons/hicolor/scalable/apps/varanus-launcher.svg

%files settings
%license LICENSE
# In /etc/xdg, not /usr/etc/xdg: PAM starts ksecretd before XDG_CONFIG_DIRS is sure to be
# set, and then only /etc/xdg is read (docs/research/kwallet.md).
# varanus-check: allow-etc ksecretd may read only /etc/xdg at login (docs/decisions.md "KWallet off by default").
%config(noreplace) %{_sysconfdir}/xdg/kwalletrc
# Baloo starts in the session, where XDG_CONFIG_DIRS names /usr/etc/xdg
# (docs/decisions.md "Baloo default"). The directory is co-owned with the look.
%dir %{_distconfdir}/xdg
%{_distconfdir}/xdg/baloofilerc
# SDDM's vendor directory, owned here too because this package doesn't require sddm-qt6.
# The theme itself is in plasma6-desktop.
%dir %{_prefix}/lib/sddm
%dir %{_prefix}/lib/sddm/sddm.conf.d
%{_prefix}/lib/sddm/sddm.conf.d/50-varanus-theme.conf

%changelog
