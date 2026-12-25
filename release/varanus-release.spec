#
# spec file for package varanus-release
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

# Replaces Tumbleweed's openSUSE-release, as Aeon-release does (docs/decisions.md
# "Release package"; design: openspec/changes/add-release-package/design.md D1 to D3).
# Version is the date of the Factory dropped-package list it carries: tools/release-sync
# sets it (decisions.md "Release package's dropped-package list").
Name:           varanus-release
Version:        20261225
Release:        0
Summary:        Varanus OS release files
# MIT: our files. BSD-3-Clause: weakremovers.inc, copied from openSUSE-release
# (openSUSE:Factory/000release-packages).
License:        MIT AND BSD-3-Clause
URL:            https://github.com/Apeirux-Studio/Varanus-Linux
Source0:        LICENSE
Source1:        LICENSE.BSD-3-Clause
Source2:        os-release.in
Source3:        Varanus.prod.in
Source4:        10-varanus.issue
Source5:        70-network.issue
Source6:        90-varanus.issue
Source7:        issue.net
Source8:        motd-welcome
Source9:        00-openSUSE.conf
Source10:       efi-fallback
Source100:      weakremovers.inc
# What efi-fallback runs (stat, sha256sum, cp, mv; grep; logger).
Requires:       coreutils
Requires:       grep
Requires:       util-linux
# Only one release package at a time (rpm ignores a package's conflict with itself).
# No Obsoletes: openSUSE-release: it doesn't let a plain zypper dup swap either (the installed
# product:openSUSE stays). A system with openSUSE-release switches once with
# zypper -n in --force-resolution varanus-release (docs/research/release-package.md
# "Install and swap").
Conflicts:      distribution-release
# What Tumbleweed packages need from a release package: aaa_base, the kernels and
# patterns-base-minimal_base require distribution-release; openSUSE-repos-Tumbleweed and
# libdnf-repo-config-zypp require suse-release; transactional-update wants
# product-update() = dup (docs/research/release-package.md).
Provides:       distribution-release
Provides:       suse-release = %{version}-%{release}
Provides:       suse-release-oss = %{version}-%{release}
# The product: these make zypper and Agama see a selectable product:Varanus. product(Varanus)
# alone gives none (docs/research/release-package.md, tests/release/product-solvable.sh).
Provides:       product() = Varanus
Provides:       product(Varanus) = %{version}-0
Provides:       product-label() = Varanus%%20OS
Provides:       product-cpeid() = cpe%%3A%%2Fo%%3Avaranus%%3Avaranus%%3A%{version}
Provides:       product-endoflife()
Provides:       product-update() = dup
BuildArch:      noarch
# Tumbleweed's list of dropped packages, so zypper dup removes them as on Tumbleweed.
%include %{SOURCE100}

%description
Varanus OS release files: os-release, the Varanus product, login
greetings and Tumbleweed's zypp vendor group. Provides the release
capabilities Tumbleweed packages need and Tumbleweed's list of dropped
packages, so zypper dup removes them.

%prep
cp %{SOURCE0} %{SOURCE1} .

%build

%install
install -d %{buildroot}%{_prefix}/lib %{buildroot}%{_sysconfdir}/products.d
sed -e 's/@VERSION@/%{version}/g' %{SOURCE2} > %{buildroot}%{_prefix}/lib/os-release
ln -s ..%{_prefix}/lib/os-release %{buildroot}%{_sysconfdir}/os-release
# The installed product must match the one zypper makes from this package in the repo, or
# every zypper dup stops at it: same vendor (the build's, empty in a local build) and arch.
sed -e 's/@VERSION@/%{version}/g' -e 's/@RELEASE@/%{release}/g' -e 's|@VENDOR@|%{?vendor}|g' \
  %{SOURCE3} > %{buildroot}%{_sysconfdir}/products.d/Varanus.prod
# Packaged, not made in %%post as Aeon does: rpm keeps the path while it erases
# openSUSE-release in the same transaction (tests/release/install-test.sh).
ln -s Varanus.prod %{buildroot}%{_sysconfdir}/products.d/baseproduct
install -D -m 0644 %{SOURCE4} %{buildroot}%{_prefix}/lib/issue.d/10-varanus.issue
install -D -m 0644 %{SOURCE5} %{buildroot}%{_prefix}/lib/issue.d/70-network.issue
install -D -m 0644 %{SOURCE6} %{buildroot}%{_prefix}/lib/issue.d/90-varanus.issue
install -D -m 0644 %{SOURCE7} %{buildroot}%{_sysconfdir}/issue.net
install -D -m 0644 %{SOURCE8} %{buildroot}%{_prefix}/lib/motd.d/welcome
# Same path and flags as openSUSE-release's, so the swap leaves one file (design D3).
# varanus-check: allow-etc zypp reads vendor groups only from /etc/zypp/vendors.d
install -D -m 0644 %{SOURCE9} %{buildroot}%{_sysconfdir}/zypp/vendors.d/00-openSUSE.conf
install -D -m 0755 %{SOURCE10} %{buildroot}%{_libexecdir}/varanus-release/efi-fallback

%check
# The substituted files carry this build's version and no placeholder.
grep -qx 'VERSION_ID="%{version}"' %{buildroot}%{_prefix}/lib/os-release
grep -qxF '  <vendor>%{?vendor}</vendor>' %{buildroot}%{_sysconfdir}/products.d/Varanus.prod
grep -qx '  <arch>noarch</arch>' %{buildroot}%{_sysconfdir}/products.d/Varanus.prod
! grep -q '@[A-Z]*@' %{buildroot}%{_prefix}/lib/os-release %{buildroot}%{_sysconfdir}/products.d/Varanus.prod

# Keep the firmware fallback current after a shim update (decisions.md "EFI fallback
# refresh", design D5). A transaction trigger runs after shim's %%posttrans, which reinstalls
# EFI/varanus; rpm passes the file list on stdin.
%transfiletriggerin -- %{_datadir}/efi/x86_64
cat > /dev/null || :
%{_libexecdir}/varanus-release/efi-fallback || :

%files
%license LICENSE LICENSE.BSD-3-Clause
%{_prefix}/lib/os-release
%{_sysconfdir}/os-release
%dir %{_sysconfdir}/products.d
%{_sysconfdir}/products.d/Varanus.prod
%{_sysconfdir}/products.d/baseproduct
%dir %{_prefix}/lib/issue.d
%{_prefix}/lib/issue.d/10-varanus.issue
%{_prefix}/lib/issue.d/70-network.issue
%{_prefix}/lib/issue.d/90-varanus.issue
%dir %{_prefix}/lib/motd.d
%{_prefix}/lib/motd.d/welcome
%config(noreplace) %{_sysconfdir}/issue.net
%dir %{_sysconfdir}/zypp
%dir %{_sysconfdir}/zypp/vendors.d
%config %{_sysconfdir}/zypp/vendors.d/00-openSUSE.conf
%dir %{_libexecdir}/varanus-release
%{_libexecdir}/varanus-release/efi-fallback

%changelog
