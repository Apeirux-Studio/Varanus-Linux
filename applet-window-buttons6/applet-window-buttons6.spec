#
# spec file for package applet-window-buttons6
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

%define plasmoid_id org.kde.windowbuttons
Name:           applet-window-buttons6
Version:        0.14.0
Release:        0
Summary:        Plasma widget that shows the active window's buttons
# Upstream master's SPDX headers (2026-12-30): most files GPL-2.0-or-later; the
# KDecoration preview code (preview*, decorationsmodel, buttonsmodel, ...) is
# "GPL-2.0-only OR GPL-3.0-only OR LicenseRef-KDE-Accepted-GPL".
License:        GPL-2.0-or-later AND (GPL-2.0-only OR GPL-3.0-only)
URL:            https://github.com/moodyhunter/applet-window-buttons6
# Created by the _service (obs_scm, then buildtime tar + recompress) from the
# v%%{version} tag.
Source0:        %{name}-%{version}.tar.zst
# Upstream pull request #31 (open, 2026-12-30), as a git format-patch series:
# the settings' decoration and color menus, broken since Plasma 6.6 (issue #30),
# and Plasma 6.8's Aurorae plugin ID org.kde.kwin.aurorae.v2 (issue #37). Reviewed
# for Varanus (openspec/changes/add-window-applets, task 1.2). Drop it when
# upstream tags a release that has it.
Patch0:         %{name}-pr31.patch
BuildRequires:  cmake
BuildRequires:  gcc-c++
BuildRequires:  kf6-extra-cmake-modules
# Generates the Requires of the widget's QML imports (qt6qmlimport(...)): with
# Recommends off, a missing QML module is a widget that doesn't load.
BuildRequires:  qml-autoreqprov
BuildRequires:  cmake(KDecoration3)
BuildRequires:  cmake(KF6ConfigWidgets)
BuildRequires:  cmake(KF6CoreAddons)
BuildRequires:  cmake(KF6Declarative)
BuildRequires:  cmake(KF6I18n)
BuildRequires:  cmake(KF6KCMUtils)
BuildRequires:  cmake(KF6Package)
BuildRequires:  cmake(KF6Service)
BuildRequires:  cmake(KF6Svg)
BuildRequires:  cmake(Plasma)
BuildRequires:  cmake(Qt6DBus)
BuildRequires:  cmake(Qt6Gui)
BuildRequires:  cmake(Qt6Qml)
BuildRequires:  cmake(Qt6Quick)
BuildRequires:  cmake(Qt6Widgets)
%ifarch %{x86_64}
# Built with x86-64-v3 Optflags: refuses older CPUs before anything is installed
# (docs/decisions.md "CPU check"). obs-build would install Requires(pre) into the
# build root; the gate isn't needed there.
#!BuildIgnore:  varanus-cpu-check
Requires(pre):  varanus-cpu-check
%endif

%description
Window Buttons is a Plasma 6 widget that shows the close, maximize and
minimize buttons of the active window in a panel, drawn in the style of
the window decoration. It includes a QML plugin, written in C++, that
draws the buttons through KDecoration.

%prep
%autosetup -p1

%build
%cmake_kf6
%{kf6_build}

%install
%{kf6_install}

%check
# The widget's QML imports the plugin as org.kde.appletdecoration.
test -f %{buildroot}%{_kf6_qmldir}/org/kde/appletdecoration/qmldir
test -f %{buildroot}%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/metadata.json
# PR #31 is applied: the Aurorae v2 plugin ID is in the plugin.
grep -q 'org.kde.kwin.aurorae.v2' libappletdecoration/decorationsmodel.cpp

%files
%license LICENSE
%doc CHANGELOG.md README.md
%dir %{_kf6_qmldir}/org/kde
%{_kf6_qmldir}/org/kde/appletdecoration/
%dir %{_kf6_plasmadir}
%dir %{_kf6_plasmadir}/plasmoids
%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/

%changelog
