#
# spec file for package varanus-settings
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           varanus-settings
Version:        0.9.0
Release:        0
Summary:        Varanus OS system defaults for gaming and performance
License:        MIT
URL:            https://github.com/Apeirux-Studio/Varanus-Linux
Source0:        LICENSE
Source1:        50-varanus.conf
Source2:        60-varanus-gaming.conf
Source3:        59-varanus-io-scheduler.rules
Source4:        60-varanus-ntsync.conf
Source5:        60-varanus-zram.conf
Source6:        60-varanus-swap.conf
Source7:        80-varanus.preset
Source8:        60-varanus-writeback.conf
Source9:        61-varanus-writeback.rules
Source10:       20-varanus-location.conf
Source11:       11-varanus-grayscale.conf
Source12:       59-varanus-sans.conf
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(systemd)
BuildRequires:  pkgconfig(udev)
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true.
# Each one reads a config directory this package installs into.
Requires:       libzypp(econf)
Requires:       systemd
Requires:       udev
Requires:       zram-generator
BuildArch:      noarch

%description
Desktop-agnostic vendor defaults for Varanus OS:
- libzypp installs only hard dependencies (no Recommends).
- Higher vm.max_map_count, and no split-lock slowdown, for games.
- BFQ I/O scheduler for rotational disks.
- ntsync driver loaded at boot for Wine and Proton.
- Compressed swap in RAM (zram, zstd) with matching swap tuning.
- Less unwritten data buffered in RAM, with small caps for USB disks,
  HDDs and SD cards, so unmounting or suspending doesn't stall.
- sched-ext CPU scheduler service (scx.service) enabled by preset.
- ananicy-cpp auto nice daemon (ananicy-cpp.service) enabled by preset.
- LACT GPU control daemon (lactd.service) enabled by preset.
- btrfsmaintenance's trim and defrag timers disabled by preset: fstrim.timer
  already trims every filesystem weekly, and defrag has nothing configured.
- GeoClue location sources off: apps get no location and no network
  location service is asked, until the user turns them on.
- Text antialiased in grayscale instead of with RGB subpixels, so there are
  no color fringes on OLED, BGR or rotated screens. A choice in
  %{_sysconfdir}/fonts/local.conf or the user's own fontconfig file still
  wins.
- Noto Sans as the default sans-serif font, also when an app brings Roboto,
  which Tumbleweed's fonts-config lists first.

Every file lives under /usr, except the GeoClue drop-in in %{_sysconfdir}/geoclue/conf.d/
(the only place GeoClue reads one) and the fontconfig links in %{_sysconfdir}/fonts/conf.d/.
Override any of them from /etc.

%prep
cp %{SOURCE0} .

%build

%install
install -Dpm 0644 %{SOURCE1} %{buildroot}%{_distconfdir}/zypp/zypp.conf.d/50-varanus.conf
install -Dpm 0644 %{SOURCE2} %{buildroot}%{_sysctldir}/60-varanus-gaming.conf
install -Dpm 0644 %{SOURCE3} %{buildroot}%{_udevrulesdir}/59-varanus-io-scheduler.rules
install -Dpm 0644 %{SOURCE4} %{buildroot}%{_modulesloaddir}/60-varanus-ntsync.conf
install -Dpm 0644 %{SOURCE5} %{buildroot}%{_systemd_util_dir}/zram-generator.conf.d/60-varanus-zram.conf
install -Dpm 0644 %{SOURCE6} %{buildroot}%{_sysctldir}/60-varanus-swap.conf
install -Dpm 0644 %{SOURCE7} %{buildroot}%{_presetdir}/80-varanus.preset
install -Dpm 0644 %{SOURCE8} %{buildroot}%{_sysctldir}/60-varanus-writeback.conf
install -Dpm 0644 %{SOURCE9} %{buildroot}%{_udevrulesdir}/61-varanus-writeback.rules
install -Dpm 0644 %{SOURCE10} %{buildroot}%{_sysconfdir}/geoclue/conf.d/20-varanus-location.conf
install -Dpm 0644 %{SOURCE11} %{buildroot}%{_datadir}/fontconfig/conf.avail/11-varanus-grayscale.conf
# Linked the way fontconfig links its own snippets (docs/research/fonts.md).
install -dm 0755 %{buildroot}%{_sysconfdir}/fonts/conf.d
ln -s ../../..%{_datadir}/fontconfig/conf.avail/11-varanus-grayscale.conf \
  %{buildroot}%{_sysconfdir}/fonts/conf.d/11-varanus-grayscale.conf
install -Dpm 0644 %{SOURCE12} %{buildroot}%{_datadir}/fontconfig/conf.avail/59-varanus-sans.conf
ln -s ../../..%{_datadir}/fontconfig/conf.avail/59-varanus-sans.conf \
  %{buildroot}%{_sysconfdir}/fonts/conf.d/59-varanus-sans.conf

%check
# Syntax and semantics check of the udev rules (systemd >= 254).
udevadm verify --resolve-names=never %{buildroot}%{_udevrulesdir}/59-varanus-io-scheduler.rules \
  %{buildroot}%{_udevrulesdir}/61-varanus-writeback.rules

# scx's own post-install scriptlet applies presets only if 80-varanus.preset is
# already on disk, and rpm may install scx first in the same transaction. Re-apply it
# when scx and this package are both fresh installs ($1 and $2 are 1), never on
# upgrades, so a user's "systemctl disable scx.service" sticks. Tested: docs/research/sched-ext.md
%triggerin -- scx
if [ "$1" -eq 1 ] && [ "$2" -eq 1 ]; then
  systemctl preset scx.service >/dev/null 2>&1 || :
fi

%triggerin -- ananicy-cpp
# Same as for scx: ananicy-cpp (from :Gaming, pulled in by varanus-gaming).
if [ "$1" -eq 1 ] && [ "$2" -eq 1 ]; then
  systemctl preset ananicy-cpp.service >/dev/null 2>&1 || :
fi

%triggerin -- lact
# Same as for scx: lact (from Tumbleweed, pulled in by varanus-gaming).
if [ "$1" -eq 1 ] && [ "$2" -eq 1 ]; then
  systemctl preset lactd.service >/dev/null 2>&1 || :
fi

%triggerin -- btrfsmaintenance
# Same as for scx: btrfsmaintenance (from Tumbleweed, required by varanus-base).
if [ "$1" -eq 1 ] && [ "$2" -eq 1 ]; then
  systemctl preset btrfs-trim.timer btrfs-defrag.timer >/dev/null 2>&1 || :
fi

%files
%license LICENSE
# Co-owned with libzypp (as zypp-no-recommends does), so the build root doesn't need it.
%dir %{_distconfdir}/zypp
%dir %{_distconfdir}/zypp/zypp.conf.d
%{_distconfdir}/zypp/zypp.conf.d/50-varanus.conf
%{_sysctldir}/60-varanus-gaming.conf
%{_udevrulesdir}/59-varanus-io-scheduler.rules
%{_modulesloaddir}/60-varanus-ntsync.conf
# zram-generator reads this directory but doesn't own it.
%dir %{_systemd_util_dir}/zram-generator.conf.d
%{_systemd_util_dir}/zram-generator.conf.d/60-varanus-zram.conf
%{_sysctldir}/60-varanus-swap.conf
%{_presetdir}/80-varanus.preset
%{_sysctldir}/60-varanus-writeback.conf
%{_udevrulesdir}/61-varanus-writeback.rules
# geoclue reads drop-ins only from /etc/geoclue/conf.d/ (docs/research/geoclue.md). Co-owned
# with geoclue2, which this package doesn't require: the file does nothing without it.
%dir %{_sysconfdir}/geoclue
%dir %{_sysconfdir}/geoclue/conf.d
%config(noreplace) %{_sysconfdir}/geoclue/conf.d/20-varanus-location.conf
# Grayscale antialiasing (decisions.md "Fonts"). At 11 it reads after fonts-config's
# 10-rendering-options.conf (which assigns rgb) and before 55-local.conf and 56-user.conf, so
# an admin's /etc/fonts/local.conf and the user's own file win (docs/research/fonts.md).
# Co-owned with fontconfig, which this package doesn't require: the file does nothing
# without it. The link is %%config, as fontconfig's and fonts-config's are.
%dir %{_datadir}/fontconfig
%dir %{_datadir}/fontconfig/conf.avail
%{_datadir}/fontconfig/conf.avail/11-varanus-grayscale.conf
%dir %{_sysconfdir}/fonts
%dir %{_sysconfdir}/fonts/conf.d
%config %{_sysconfdir}/fonts/conf.d/11-varanus-grayscale.conf
# Noto Sans first for sans-serif (decisions.md "Fonts"). At 59 it reads after fonts-config's
# 59-family-prefer-lang-specific*.conf (text tagged with a language keeps its font) and
# before its 60-family-prefer.conf, which lists Roboto first; 55-local.conf and 56-user.conf
# read earlier, so their preference wins (docs/research/fonts.md "Roboto").
%{_datadir}/fontconfig/conf.avail/59-varanus-sans.conf
%config %{_sysconfdir}/fonts/conf.d/59-varanus-sans.conf

%changelog
