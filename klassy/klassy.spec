#
# spec file for package klassy
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           klassy
Version:        6.7.3
Release:        0
Summary:        Customizable app style and window decoration for KDE Plasma
# From the source files' SPDX headers: Breeze-derived code is GPL-2.0-or-later or
# "GPL-2.0-only OR GPL-3.0-only", the rest GPL-2.0-or-later or MIT. The installed
# color schemes are LGPL-2.0-or-later (SPDX headers), and so are the layout
# templates ("LGPLv2+" in their metadata). The global themes' metadata says "LGPL 2.1"
# with no "or later", and the Plasma themes' says "LGPL", read as LGPL-2.0-or-later.
License:        (GPL-2.0-only OR GPL-3.0-only) AND GPL-2.0-or-later AND LGPL-2.0-or-later AND LGPL-2.1-only AND MIT
URL:            https://github.com/paulmcauley/klassy
# Created by the _service (obs_scm, then buildtime tar + recompress) from the
# v%%{version} tag, without upstream's screenshots directory.
Source0:        %{name}-%{version}.tar.zst
Source99:       %{name}-rpmlintrc
# kstyle/config includes the header klassycommon6 generates but has no
# dependency on it, so a parallel build may compile it first (fails at random).
# Not fixed upstream as of v6.7.4 (docs/research/desktop-look.md "klassy build race").
Patch0:         klassy-styleconfig-build-order.patch
BuildRequires:  cmake
BuildRequires:  fdupes
BuildRequires:  gcc-c++
# %%icon_theme_cache_create_ghost
BuildRequires:  hicolor-icon-theme
BuildRequires:  kf6-extra-cmake-modules
BuildRequires:  cmake(KDecoration3)
BuildRequires:  cmake(KF6ColorScheme)
BuildRequires:  cmake(KF6Config)
BuildRequires:  cmake(KF6ConfigWidgets)
BuildRequires:  cmake(KF6CoreAddons)
BuildRequires:  cmake(KF6FrameworkIntegration)
BuildRequires:  cmake(KF6GuiAddons)
BuildRequires:  cmake(KF6I18n)
BuildRequires:  cmake(KF6IconThemes)
BuildRequires:  cmake(KF6KCMUtils)
BuildRequires:  cmake(KF6WindowSystem)
BuildRequires:  cmake(Qt6Core)
BuildRequires:  cmake(Qt6DBus)
BuildRequires:  cmake(Qt6Quick)
BuildRequires:  cmake(Qt6Svg)
BuildRequires:  cmake(Qt6Widgets)
BuildRequires:  cmake(Qt6Xml)
# Inside System Settings, the style and decoration settings pages open
# themselves in kcmshell6 (breezestyleconfig.cpp, breezeconfigwidget.cpp).
Requires:       kf6-kcmutils
%ifarch %{x86_64}
# Built with x86-64-v3 Optflags: refuses older CPUs before anything is installed
# (docs/decisions.md "CPU check"). obs-build would install Requires(pre) into the
# build root; the gate isn't needed there.
#!BuildIgnore:  varanus-cpu-check
Requires(pre):  varanus-cpu-check
%endif

%description
Klassy is a fork of Breeze with more settings: an app style for Qt 6
programs and a KWin window decoration with configurable title bar buttons,
shapes, outlines and translucency. It also ships its own color schemes,
Plasma themes, icon themes and global themes. Settings are kept in
klassy/klassyrc.

%prep
%autosetup -p1

%build
# BUILD_QT5=OFF: no default app uses Qt 5, and the Qt 5 style would pull
# about 60 Qt 5 and KF5 packages (docs/research/desktop-look.md).
# BUILD_TESTING=OFF: upstream's only tests run kcmshell6 against the installed
# plugins, which the build root doesn't have.
%cmake_kf6 \
  -DBUILD_QT5=OFF \
  -DBUILD_QT6=ON \
  -DBUILD_TESTING=OFF
%{kf6_build}

%install
%{kf6_install}
# Upstream's desktop file starts with "#!/usr/bin/env xdg-open"; a non-executable
# file with a shebang is an error for the package checks.
sed -i '1{/^#!/d}' %{buildroot}%{_kf6_applicationsdir}/klassy-settings.desktop
# Icon aliases and Klassy's four global themes share many files (3.3 MB).
%fdupes %{buildroot}%{_kf6_sharedir}
# gtk3-tools' file trigger on %%{_datadir}/icons writes icon-theme.cache for every
# theme with an index.theme. Own them, so removing Klassy also removes the caches.
%icon_theme_cache_create_ghost klassy
%icon_theme_cache_create_ghost klassy-dark
%find_lang klassy_kwin_deco
%find_lang klassy_style_config
cat klassy_kwin_deco.lang klassy_style_config.lang > %{name}.lang

%check
# Upstream's tests need the installed plugins (see %%build). Instead, check that the
# plugins sit where Plasma 6 loads them and use the names the look's defaults name
# (widgetStyle=Klassy, library=org.kde.klassy).
test -f %{buildroot}%{_kf6_plugindir}/org.kde.kdecoration3/org.kde.klassy.so
test -f %{buildroot}%{_kf6_plugindir}/styles/klassy6.so
grep -qx 'WidgetStyle=Klassy' %{buildroot}%{_kf6_sharedir}/kstyle/themes/klassy.themerc

%ldconfig_scriptlets

%files -f %{name}.lang
%license LICENSES/*
%doc AUTHORS README.md
%{_kf6_bindir}/klassy-settings
%{_kf6_applicationsdir}/klassy-settings.desktop
%{_kf6_applicationsdir}/kcm_klassydecoration.desktop
%{_kf6_applicationsdir}/klassystyleconfig.desktop
%{_kf6_libdir}/libklassycommon6.so.*
# Shared with Breeze, KWin and Plasma; no build dependency owns them.
%dir %{_kf6_plugindir}/kstyle_config
%dir %{_kf6_plugindir}/org.kde.kdecoration3
%dir %{_kf6_plugindir}/org.kde.kdecoration3.kcm
%dir %{_kf6_plugindir}/styles
%dir %{_kf6_sharedir}/color-schemes
%dir %{_kf6_sharedir}/kstyle
%dir %{_kf6_sharedir}/kstyle/themes
%dir %{_kf6_sharedir}/plasma
%dir %{_kf6_sharedir}/plasma/desktoptheme
%dir %{_kf6_sharedir}/plasma/layout-templates
%dir %{_kf6_sharedir}/plasma/look-and-feel
%{_kf6_plugindir}/org.kde.kdecoration3/org.kde.klassy.so
%{_kf6_plugindir}/org.kde.kdecoration3.kcm/kcm_klassydecoration.so
%{_kf6_plugindir}/org.kde.kdecoration3.kcm/klassydecoration/
%{_kf6_plugindir}/kstyle_config/klassystyleconfig.so
%{_kf6_plugindir}/styles/klassy6.so
%{_kf6_sharedir}/kstyle/themes/klassy.themerc
%{_kf6_sharedir}/color-schemes/KlassyDark.colors
%{_kf6_sharedir}/color-schemes/KlassyLight.colors
%{_kf6_sharedir}/color-schemes/OpalFruitsDark.colors
%{_kf6_sharedir}/color-schemes/OpalFruitsLight.colors
%{_kf6_sharedir}/icons/klassy/
%{_kf6_sharedir}/icons/klassy-dark/
%ghost %{_kf6_sharedir}/icons/klassy/icon-theme.cache
%ghost %{_kf6_sharedir}/icons/klassy-dark/icon-theme.cache
%{_kf6_iconsdir}/hicolor/*/apps/klassy-settings.*
%{_kf6_sharedir}/plasma/desktoptheme/klassy-dark/
%{_kf6_sharedir}/plasma/desktoptheme/klassy-light/
%{_kf6_sharedir}/plasma/layout-templates/org.kde.klassy.plasma.desktop.bottomPanel/
%{_kf6_sharedir}/plasma/layout-templates/org.kde.klassy.plasma.desktop.leftPanel/
%{_kf6_sharedir}/plasma/look-and-feel/org.kde.klassy*.desktop/
%{_kf6_sharedir}/config.kcfg/klassy.kcfg
%{_kf6_sharedir}/config.kcfg/klassy-decoration.kcfg
%{_kf6_cmakedir}/Klassy/

%changelog
