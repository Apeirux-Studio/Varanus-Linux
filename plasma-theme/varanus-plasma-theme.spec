#
# spec file for package varanus-plasma-theme
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

%define theme_dir %{_datadir}/plasma/desktoptheme/Varanus
Name:           varanus-plasma-theme
Version:        1.0.0+git20250425.e8865ce
Release:        0
Summary:        Varanus OS panel theme for Plasma
License:        CC-BY-SA-4.0
URL:            https://github.com/EliverLara/Sweet-kde
# Created by the _service (obs_scm, then buildtime tar + recompress) from the
# pinned commit of Sweet's Ambar-Blue branch.
Source0:        %{name}-%{version}.tar.zst
# Sweet's colors to the Varanus palette, and the script that applies the map. It fails
# on a color the map lacks (design.md D6 of the OpenSpec change add-kde-look).
Source1:        colormap
Source2:        recolor.py
Source3:        metadata.json
Source4:        CREDITS.md
# Upstream ships only a summary of the license (LICENSE/*.md).
Source5:        CC-BY-SA-4.0.txt
Source99:       %{name}-rpmlintrc
BuildRequires:  python3-base
# The default theme, which Plasma uses for any element this theme lacks.
Requires:       libplasma6-desktoptheme
BuildArch:      noarch

%description
The Varanus OS panel and widget theme for KDE Plasma: Sweet Ambar Blue by
Eliver Lara, which is based on Helium, with its colors changed to the
Varanus OS palette. It follows the system color scheme for text.
The credits and the list of changes are in CREDITS.md.

%prep
%autosetup -p1
cp %{SOURCE4} %{SOURCE5} .

%build
mkdir theme
cp -a dialogs widgets icons theme/
python3 -I %{SOURCE2} %{SOURCE1} theme

%install
install -d %{buildroot}%{theme_dir}
cp -a theme/. %{buildroot}%{theme_dir}/
install -m 0644 %{SOURCE3} %{buildroot}%{theme_dir}/metadata.json
find %{buildroot}%{theme_dir} -type f -exec chmod 0644 {} +

%check
# Only grays, palette colors and kept colors are left; the same check finds Sweet's
# colors in the source, so it can see them.
python3 -I %{SOURCE2} --verify %{SOURCE1} %{buildroot}%{theme_dir}
# Not "! cmd": bash -e ignores a negated command, so that line could never fail.
if python3 -I %{SOURCE2} --verify %{SOURCE1} widgets >/dev/null 2>&1; then
  echo "recolor.py --verify finds none of Sweet's colors in the source" >&2
  exit 1
fi
grep -q '"Id": "Varanus"' %{buildroot}%{theme_dir}/metadata.json
test ! -e %{buildroot}%{theme_dir}/colors

%files
%license CC-BY-SA-4.0.txt
%doc CREDITS.md
# Shared with Breeze, Klassy and Plasma; no build dependency owns them.
%dir %{_datadir}/plasma
%dir %{_datadir}/plasma/desktoptheme
%{theme_dir}/

%changelog
