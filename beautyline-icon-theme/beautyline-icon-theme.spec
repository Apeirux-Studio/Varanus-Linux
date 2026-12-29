#
# spec file for package beautyline-icon-theme
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           beautyline-icon-theme
Version:        3.0.5
Release:        0
Summary:        BeautyLine icon theme
License:        GPL-3.0-only
URL:            https://gitlab.com/garuda-linux/themes-and-settings/artwork/beautyline
# Created by the _service (obs_scm, then buildtime tar + recompress) from the
# %%{version} tag.
Source0:        %{name}-%{version}.tar.zst
Source99:       %{name}-rpmlintrc
BuildRequires:  fdupes
# %%icon_theme_cache_create_ghost
BuildRequires:  hicolor-icon-theme
# index.theme: "Inherits=hicolor,Adwaita,breeze". Icons BeautyLine lacks come from
# these themes, in that order, so they must be installed (Recommends are off).
Requires:       adwaita-icon-theme
# Adwaita's own index.theme says "Inherits=AdwaitaLegacy,hicolor", and nothing in
# Tumbleweed requires the legacy theme: without it every KDE program logs
# 'Icon theme "AdwaitaLegacy" not found.' when it loads the icon theme.
Requires:       adwaita-icon-theme-legacy
Requires:       hicolor-icon-theme
Requires:       kf6-breeze-icons
BuildArch:      noarch

%description
BeautyLine is a colorful icon theme for apps, folders, file types and
devices, maintained by Garuda Linux. It is installed as released: the
artwork and the theme name are unchanged.

%prep
%autosetup -p1

%build

%install
# Upstream's tree is the theme itself; leave out the repo files.
install -d %{buildroot}%{_datadir}/icons/BeautyLine
cp -a actions apps devices filenames mimetypes places preferences status index.theme \
  %{buildroot}%{_datadir}/icons/BeautyLine/
# 24 symlinks in 3.0.5 have absolute targets: 23 point into the authors' own
# trees (/home/oosh/clones, /home/troupal/Images, /home/tango, /git/beautyline)
# and dangle anywhere; one points to Breeze Dark's kcrash-report icon. Drop all
# of them, so the result doesn't depend on what the build root has; the Breeze
# icon still comes through Inherits (design.md D9 of add-kde-look).
find %{buildroot}%{_datadir}/icons/BeautyLine -lname '/*' -print -delete
# Upstream marks 226 SVG files executable; they are data. Modes only, the
# artwork is unchanged.
find %{buildroot}%{_datadir}/icons/BeautyLine -type f -exec chmod 0644 {} +
# Many icons are copies of each other (2 MB): link them.
%fdupes -s %{buildroot}%{_datadir}/icons/BeautyLine
# gtk3-tools' file trigger on %%{_datadir}/icons writes icon-theme.cache for every
# theme with an index.theme. Own it, so removing BeautyLine also removes the cache
# (Adwaita and Breeze do the same).
%icon_theme_cache_create_ghost BeautyLine

%check
grep -qx 'Name=BeautyLine' %{buildroot}%{_datadir}/icons/BeautyLine/index.theme
grep -qx 'Inherits=hicolor,Adwaita,breeze' %{buildroot}%{_datadir}/icons/BeautyLine/index.theme

%files
%license COPYING
%doc AUTHORS README.md
%{_datadir}/icons/BeautyLine/
%ghost %{_datadir}/icons/BeautyLine/icon-theme.cache

%changelog
