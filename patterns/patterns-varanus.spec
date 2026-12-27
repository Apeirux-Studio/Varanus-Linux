#
# spec file for package patterns-varanus
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

# Varanus software patterns. On a new install they are the choices in the
# installer's software step (Agama user_patterns); the installer's post script
# removes them after the install, so an installed Varanus system has no patterns
# (docs/decisions.md "Patterns and recommends", "Brave install"). Tumbleweed users
# may install them and keep them (varanus-unpattern leaves patterns-varanus-*); a
# pattern for a vendor's app (varanus_brave) is a marker for the installer and
# installs only the app's Tumbleweed dependencies there; a pattern for a
# Tumbleweed app (varanus_heroic) requires the app, so Agama's solver installs
# it with the system.
# Each pattern provides what libsolv and Agama read: pattern() (the name),
# pattern-category() (URL-encoded heading), pattern-order(), pattern-icon() and
# pattern-visible(), as Tumbleweed's patterns-* packages do.
Name:           patterns-varanus
Version:        0.2.1
Release:        0
Summary:        Varanus OS software patterns
License:        MIT
Group:          Metapackages
URL:            https://github.com/Apeirux-Studio/Varanus-Linux
Source0:        LICENSE
Source1:        varanus_brave.txt
Source2:        varanus_heroic.txt
BuildArch:      noarch

%description
Software patterns for Varanus OS: the optional apps offered in the
installer's software step.

%package brave
Summary:        Brave web browser
Group:          Metapackages
Provides:       pattern() = varanus_brave
Provides:       pattern-category() = Internet
Provides:       pattern-icon() = brave-browser
Provides:       pattern-order() = 1000
Provides:       pattern-visible()
# A marker for the installer's choice: it never requires brave-browser, which is
# in Brave's own repo. Agama never loads that repo, so that Brave's server can't
# stop an install. The installer's post script sees this package on the new
# system, adds Brave's repo and keys, and installs brave-browser
# (openspec/changes/archive/2026-12-17-add-brave/design.md D1, D10).
# It requires what brave-browser requires by name from Tumbleweed, so Agama
# installs those with the system and the post script needs only Brave's repo
# (openspec/changes/retry-vendor-install/design.md D3). tools/vendor-keys-check
# (daily) fails when the newest brave-browser names one this list lacks.
Requires:       ca-certificates
Requires:       liberation-fonts
Requires:       wget
Requires:       xdg-utils

%description brave
Brave, a web browser that blocks ads and trackers, from Brave's own
repository. It updates with the rest of the system. Uncheck it to install
no web browser; you can install any browser later.

This pattern is a choice in the Varanus installer; outside the installer
it installs only Brave's dependencies from Tumbleweed, not Brave. To add
Brave to an installed system, add Brave's repository as Brave's
instructions say, then run:
sudo zypper install brave-browser

%package heroic
Summary:        Heroic Games Launcher
Group:          Metapackages
Provides:       pattern() = varanus_heroic
Provides:       pattern-category() = Gaming
Provides:       pattern-icon() = applications-games
Provides:       pattern-order() = 1100
Provides:       pattern-visible()
# Tumbleweed's own package: Agama's solver installs it with the system, and the
# installer's post script keeps it as installed by the user when it removes
# this pattern (openspec/changes/archive/2026-12-27-add-heroic/design.md D1, D2).
Requires:       heroic-games-launcher

%description heroic
Heroic, a launcher for games from GOG, the Epic Games Store and Amazon
Prime Gaming. It runs Windows games with Wine or Proton. About 600 MiB
installed.

To add Heroic to an installed system later, run:
sudo zypper install heroic-games-launcher

%prep
cp %{SOURCE0} .

%build

%install
install -Dpm 0644 %{SOURCE1} %{buildroot}%{_docdir}/patterns/varanus_brave.txt
install -Dpm 0644 %{SOURCE2} %{buildroot}%{_docdir}/patterns/varanus_heroic.txt

%check
test -s %{buildroot}%{_docdir}/patterns/varanus_brave.txt
test -s %{buildroot}%{_docdir}/patterns/varanus_heroic.txt

%files brave
%license LICENSE
%dir %{_docdir}/patterns
%{_docdir}/patterns/varanus_brave.txt

%files heroic
%license LICENSE
%dir %{_docdir}/patterns
%{_docdir}/patterns/varanus_heroic.txt

%changelog
