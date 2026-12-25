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
# installs nothing there.
# Each pattern provides what libsolv and Agama read: pattern() (the name),
# pattern-category() (URL-encoded heading), pattern-order(), pattern-icon() and
# pattern-visible(), as Tumbleweed's patterns-* packages do.
Name:           patterns-varanus
Version:        0.1.0
Release:        0
Summary:        Varanus OS software patterns
License:        MIT
Group:          Metapackages
URL:            https://github.com/Apeirux-Studio/Varanus-Linux
Source0:        LICENSE
Source1:        varanus_brave.txt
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
# No Requires: a marker for the installer's choice. brave-browser is in Brave's
# own repo, which Agama never loads, so that Brave's server can't stop an
# install. The installer's post script sees this package on the new system,
# adds Brave's repo and keys, and installs brave-browser
# (openspec/changes/add-brave/design.md D1, D10).

%description brave
Brave, a web browser that blocks ads and trackers, from Brave's own
repository. It updates with the rest of the system. Uncheck it to install
no web browser; you can install any browser later.

This pattern is a choice in the Varanus installer; outside the installer
it installs nothing. To add Brave to an installed system, add Brave's
repository as Brave's instructions say, then run:
sudo zypper install brave-browser

%prep
cp %{SOURCE0} .

%build

%install
install -Dpm 0644 %{SOURCE1} %{buildroot}%{_docdir}/patterns/varanus_brave.txt

%check
test -s %{buildroot}%{_docdir}/patterns/varanus_brave.txt

%files brave
%license LICENSE
%dir %{_docdir}/patterns
%{_docdir}/patterns/varanus_brave.txt

%changelog
