#
# spec file for package plasma6-window-title-applet
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

%define plasmoid_id org.kde.windowtitle
Name:           plasma6-window-title-applet
Version:        0.9.0
Release:        0
Summary:        Plasma widget that shows the active window's title
# LICENSE is the GPL 2 text and metadata.json says "GPLv2"; no file has a
# header that allows later versions.
License:        GPL-2.0-only
URL:            https://github.com/dhruv8sh/plasma6-window-title-applet
# Created by the _service (obs_scm, then buildtime tar + recompress) from the
# v%%{version} tag, without upstream's .github directory.
Source0:        %{name}-%{version}.tar.zst
# Upstream pull request #41 (open, 2026-12-30): drops the unused import of
# org.kde.plasma.private.appmenu, a module Plasma 6.6 removed; with it the
# widget doesn't load (issue #40). Drop it when upstream tags a release that
# has it.
Patch0:         %{name}-pr41.patch
# The %%{_kf6_plasmadir} macro.
BuildRequires:  kf6-filesystem
# Generates the Requires of the widget's QML imports (qt6qmlimport(...)): with
# Recommends off, a missing QML module is a widget that doesn't load.
BuildRequires:  qml-autoreqprov
# qml-autoreqprov's scanner (qmlimportscanner). It only comes with
# libQt6Qml6, which nothing else puts in this noarch build root: without it the
# RPM gets no QML Requires.
BuildRequires:  qt6-declarative-tools
BuildArch:      noarch

%description
Window Title is a Plasma 6 widget that shows the title or the application
name of the active window in a panel, with its icon. It can shorten titles
and replace application names.

%prep
%autosetup -p1

%build

%install
# What upstream's install.sh copies into ~/.local, at the system location.
install -d %{buildroot}%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}
install -m 0644 metadata.json %{buildroot}%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/
cp -r contents %{buildroot}%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/
find %{buildroot}%{_kf6_plasmadir}/plasmoids/%{plasmoid_id} -type f -exec chmod 0644 {} +

%check
test -f %{buildroot}%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/contents/ui/main.qml
# PR #41 is applied.
! grep -rq 'org.kde.plasma.private.appmenu' %{buildroot}%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}

%files
%license LICENSE
%doc README.md
%dir %{_kf6_plasmadir}
%dir %{_kf6_plasmadir}/plasmoids
%{_kf6_plasmadir}/plasmoids/%{plasmoid_id}/

%changelog
