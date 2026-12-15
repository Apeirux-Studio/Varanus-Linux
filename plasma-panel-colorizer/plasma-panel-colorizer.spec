#
# spec file for package plasma-panel-colorizer
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

%define plasmoid_id luisbocanegra.panel.colorizer
Name:           plasma-panel-colorizer
Version:        8.3.0
Release:        0
Summary:        Plasma widget to style panels and their widgets
# metadata.json and LICENSE: GPL-3.0; plugin/panelcolorizer.cpp: GPL-2.0-or-later;
# components/DoubleSpinBoxCompat.qml: LGPL-2.1-or-later.
License:        GPL-2.0-or-later AND GPL-3.0-only AND LGPL-2.1-or-later
URL:            https://github.com/luisbocanegra/plasma-panel-colorizer
# Created by the _service (obs_scm, then buildtime tar + recompress) from the
# v%%{version} tag, without upstream's screenshots directory.
Source0:        %{name}-%{version}.tar.zst
BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  gettext-tools
BuildRequires:  kf6-extra-cmake-modules
BuildRequires:  python3
BuildRequires:  cmake(LayerShellQt)
BuildRequires:  cmake(Plasma)
BuildRequires:  cmake(Qt6Gui)
BuildRequires:  cmake(Qt6Qml)
# Runtime tools the widget runs (Requires, not Recommends: solver.onlyRequires).
# - glib2-tools: gdbus, for the widget's D-Bus signal monitor (DBusSignalMonitor.qml
#   runs gdbus_get_signal.sh) and its fallback when the C++ plugin isn't used
#   (DBusFallback.qml).
# - python3-dbus-python, python3-gobject: the widget's D-Bus service
#   (tools/service.py, run with "python3"). Our layout turns the service off,
#   but a user who adds the widget again has it on (design.md D8 of add-kde-look).
#   The version-neutral names follow Tumbleweed's primary Python.
Requires:       glib2-tools
Requires:       python3-dbus-python
Requires:       python3-gobject
# Spectacle only takes the preview picture of a preset the user saves
# (configPresets.qml); without it the preset has no picture. Not a Requires:
# Spectacle is a default app, and removing it must not remove this widget and
# with it the Varanus look (design.md D2 of add-kde-look).
Recommends:     spectacle
%ifarch %{x86_64}
# Built with x86-64-v3 Optflags: refuses older CPUs before anything is installed
# (docs/decisions.md "CPU check"). obs-build would install Requires(pre) into the
# build root; the gate isn't needed there.
#!BuildIgnore:  varanus-cpu-check
Requires(pre):  varanus-cpu-check
%endif

%description
Panel Colorizer is a Plasma 6 widget that restyles the panel it sits in:
backgrounds, colors, borders, shadows and spacing for the panel and for
each widget on it, for example to draw every widget on its own floating
"pill". Styles can be saved and switched as presets. It includes a QML
plugin, written in C++, that the widget uses to read and change the panel.

%prep
%autosetup -p1
# Upstream's scripts start with "#!/usr/bin/env"; use the absolute interpreter.
sed -i '1s|^#!%{_bindir}/env bash$|#!%{_bindir}/bash|' package/contents/ui/tools/*.sh
sed -i '1s|^#!%{_bindir}/env python$|#!%{_bindir}/python3|' package/contents/ui/tools/service.py

%build
# Compile the translations into package/contents/locale, as upstream's install.sh does;
# Plasma loads a widget's translations from there.
python3 ./kpac i18n --no-merge
# BUILD_PLUGIN: the C++ QML plugin. INSTALL_PLASMOID: the widget itself.
%cmake_kf6 \
  -DBUILD_PLUGIN=ON \
  -DINSTALL_PLASMOID=ON
%{kf6_build}

%install
%{kf6_install}
# The translation sources; Plasma reads the compiled files in contents/locale.
rm -r %{buildroot}%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/translate
# plasma_install_package doesn't keep the execute bit (upstream's install.sh
# sets it by hand).
chmod 0755 %{buildroot}%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/contents/ui/tools/*
# Tag the widget's own translations (contents/locale/*/LC_MESSAGES) with %%lang.
# They stay in this package: a -lang subpackage would never be installed, as
# Varanus ignores Recommends and Supplements (solver.onlyRequires).
%find_lang plasma_applet_%{plasmoid_id} %{name}.lang

%check
# The widget's QML imports the plugin as org.kde.plasma.panelcolorizer.
test -f %{buildroot}%{_kf6_qmldir}/org/kde/plasma/panelcolorizer/qmldir
test -f %{buildroot}%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/metadata.json

%files -f %{name}.lang
%license LICENSE
%doc CHANGELOG.md README.md
%dir %{_kf6_qmldir}/org/kde/plasma
%{_kf6_qmldir}/org/kde/plasma/panelcolorizer/
%dir %{_kf6_plasmadir}
%dir %{_kf6_plasmadir}/plasmoids
%dir %{_kf6_plasmadir}/plasmoids/%{plasmoid_id}
%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/metadata.json
%dir %{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/contents
%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/contents/config/
%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/contents/icons/
%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/contents/ui/
# The .mo files come from %%{name}.lang; find_lang lists no directories.
%dir %{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/contents/locale
%dir %{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/contents/locale/*
%dir %{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/contents/locale/*/LC_MESSAGES

%changelog
