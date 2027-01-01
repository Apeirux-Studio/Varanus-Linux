#
# spec file for package plasmazones
#
# Copyright (c) 2027 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#
# Packaged for the tiling bake-off, candidate A (docs/research/tiling-desktop.md).
# Adapted from upstream's own RPM recipe (phosphorworks/packaging, plasmazones/rpm).
#
# Sources: every archive is fetched server-side through #!RemoteAsset (as xone and
# kernel-cachyos), not obs_scm: cmake/PlasmaZonesDependencies.cmake checks each
# dependency archive against the SHA-256 upstream pins, so it has to be the exact
# GitHub archive. Bump: Version, Source0's digest, and every dependency line from the
# new tag's cmake/PlasmaZonesDependencies.cmake and its phosphor-libs commit's
# cmake/PhosphorDependencies.cmake (Luau, jsoncons).

%global pz_libs_commit       02db0cfdbe3d32a66c32aeae647ce5eed6b3085d
%global pz_engine_commit     77497eb27c251fc66344a659b737a6c242f97f07
%global pz_components_commit ce69448b2273cd195530e315af8922e66114e0ca
%global pz_shaders_commit    aac7535629ba3ec84e72a2261c3ba374c84d4d21
%global pz_branding_version  0.3.1
%global pz_luau_version      0.745
%global pz_jsoncons_version  1.10.0
%global pz_forge             https://github.com/phosphorworks
# The Phosphor libraries are private (a run-path directory, found by nothing else), and
# the plugins are loaded by path: neither is a capability for other packages.
%global __provides_exclude_from ^%{_libdir}/(phosphor-works|qt6/plugins)/.*$
%global __requires_exclude ^lib(Phosphor[A-Za-z]*|plasmazones_core)\\.so.*$
Name:           plasmazones
Version:        3.7.0
Release:        0
Summary:        Window snapping, tiling and scrolling for KDE Plasma
# From upstream's recipe and the archives' license files: GPL-3.0-or-later (the app,
# daemon, effect), LGPL-2.1-or-later (the Phosphor libraries), MIT (Luau, jsoncons'
# grisu3 printer, Wayland protocols), BSL-1.0 (jsoncons), BSD-3-Clause (a block of the
# shader packs), CC0-1.0 (metainfo), HPND-sell-variant (wlroots and data-control
# protocols), CC-BY-SA-4.0 (the icons, from phosphor-branding; upstream's tag omits it).
License:        GPL-3.0-or-later AND LGPL-2.1-or-later AND MIT AND BSL-1.0 AND BSD-3-Clause AND CC0-1.0 AND HPND-sell-variant AND CC-BY-SA-4.0
URL:            https://github.com/phosphorworks/PlasmaZones
# sha256 of the GitHub archive of tag v3.7.0, downloaded 2027-01-01.
#!RemoteAsset: sha256:2a4d06ce0f2d3d8de4527f1f2f944b4ff5fa9657eebd1d386a9c65d38f2fa4c8
Source0:        %{url}/archive/refs/tags/v%{version}.tar.gz#/PlasmaZones-%{version}.tar.gz
# The digests below are upstream's pins; each #/ name is the FILE name CMake looks for.
#!RemoteAsset: sha256:bae25a594a96e0ab1f0ae01ad4f5856ec4c7a96bea89e74d0a4fad2170a7de2e
Source1:        %{pz_forge}/phosphor-libs/archive/%{pz_libs_commit}.tar.gz#/phosphor-libs-%{pz_libs_commit}.tar.gz
#!RemoteAsset: sha256:28afdd0b87bc0d88d5f606a58f72ee05c666385c331d148c363c64b118a3294f
Source2:        %{pz_forge}/phosphor-engine-libs/archive/%{pz_engine_commit}.tar.gz#/phosphor-engine-libs-%{pz_engine_commit}.tar.gz
#!RemoteAsset: sha256:291d3dd709f20cc96d8693601ab710e4b425d37cc48ef8709d14038fc141b9f4
Source3:        %{pz_forge}/phosphor-components/archive/%{pz_components_commit}.tar.gz#/phosphor-components-%{pz_components_commit}.tar.gz
#!RemoteAsset: sha256:d6ec9261d4391148f5c21dfb02be410214d42ea675f1558a826042d63f495094
Source4:        %{pz_forge}/branding/releases/download/v%{pz_branding_version}/phosphor-branding-%{pz_branding_version}.tar.gz
#!RemoteAsset: sha256:d5fe216ff0fc36aea67097337416ba656d0133bebc9095dfea377b1ea68af4df
Source5:        %{pz_forge}/phosphor-shader-packs/archive/%{pz_shaders_commit}.tar.gz#/phosphor-shader-packs-%{pz_shaders_commit}.tar.gz
#!RemoteAsset: sha256:53c22773bace6cabbabaead576fbc08d11a0317fce11a3dbf9d027dda6849248
Source6:        https://github.com/luau-lang/luau/archive/refs/tags/%{pz_luau_version}.tar.gz#/luau-%{pz_luau_version}.tar.gz
#!RemoteAsset: sha256:c829350a2eece662beb378143e2ab1c1cbb07d703687bf168626665a8a7d8bc1
Source7:        https://github.com/danielaparker/jsoncons/archive/refs/tags/v%{pz_jsoncons_version}.tar.gz#/jsoncons-%{pz_jsoncons_version}.tar.gz
Source99:       %{name}-rpmlintrc
BuildRequires:  cmake >= 3.24
BuildRequires:  fdupes
BuildRequires:  gcc-c++
BuildRequires:  kf6-extra-cmake-modules >= 6.26.0
BuildRequires:  kwin6-devel >= 6.7
BuildRequires:  ninja
BuildRequires:  pkgconfig
BuildRequires:  qt6-core-private-devel
BuildRequires:  qt6-gui-private-devel
BuildRequires:  qt6-quick-private-devel
BuildRequires:  systemd-rpm-macros
BuildRequires:  vulkan-devel
BuildRequires:  wayland-devel
BuildRequires:  cmake(KF6ColorScheme)
BuildRequires:  cmake(KF6Config)
BuildRequires:  cmake(KF6CoreAddons)
BuildRequires:  cmake(KF6GlobalAccel)
BuildRequires:  cmake(KF6KCMUtils)
BuildRequires:  cmake(KF6Kirigami)
BuildRequires:  cmake(KF6WindowSystem)
BuildRequires:  cmake(PlasmaActivities)
BuildRequires:  cmake(Qt6Concurrent)
BuildRequires:  cmake(Qt6Core) >= 6.11
BuildRequires:  cmake(Qt6DBus)
BuildRequires:  cmake(Qt6Gui)
BuildRequires:  cmake(Qt6LinguistTools)
BuildRequires:  cmake(Qt6Qml)
BuildRequires:  cmake(Qt6Quick)
BuildRequires:  cmake(Qt6QuickControls2)
BuildRequires:  cmake(Qt6ShaderTools)
BuildRequires:  cmake(Qt6ShaderToolsPrivate)
BuildRequires:  cmake(Qt6Svg)
BuildRequires:  cmake(Qt6WaylandClient)
BuildRequires:  cmake(Qt6WaylandClientPrivate)
BuildRequires:  cmake(Qt6Widgets)
BuildRequires:  pkgconfig(epoxy)
BuildRequires:  pkgconfig(libdrm)
BuildRequires:  pkgconfig(libpipewire-0.3) >= 1.0.0
BuildRequires:  pkgconfig(systemd)
BuildRequires:  pkgconfig(wayland-scanner)
# kf6-*-imports, qt6-declarative-imports: the settings app, the editor and the KCM
# pages are QML, which loads these modules at run time (no soname names them).
# kwin6: the effect's plugin IID holds KWin's exact version, and KWin skips an effect
# whose IID differs, so a KWin update leaves the effect inert until OBS rebuilds this
# package (kwin6-devel triggers that); tiling itself runs in the daemon. A minimum,
# not an exact pin, so a KWin update is never held back (upstream's recipe explains).
# libvulkan.so.1: the daemon draws its overlays through Vulkan, which Qt loads at run
# time (dlopen, so no automatic soname dependency).
Requires:       kf6-kcmutils-imports
Requires:       kf6-kirigami-imports
Requires:       kwin6 >= 6.7
Requires:       libvulkan.so.1()(64bit)
Requires:       qt6-declarative-imports
Provides:       bundled(jsoncons) = %{pz_jsoncons_version}
Provides:       bundled(luau) = %{pz_luau_version}
ExclusiveArch:  %{x86_64}
%{?systemd_requires}
%ifarch %{x86_64}
# Built with x86-64-v3 Optflags: refuses older CPUs before anything is installed
# (docs/decisions.md "CPU check"). obs-build would install Requires(pre) into the
# build root; the gate isn't needed there.
#!BuildIgnore:  varanus-cpu-check
Requires(pre):  varanus-cpu-check
%endif

%description
PlasmaZones places windows on KDE Plasma 6.7 or later. Each monitor gets
one of three modes: snapping drops windows into zones you drew, tiling
places them with a scripted (Luau) algorithm, and scrolling arranges them
as columns on an endless strip. It runs as a daemon with a KWin effect for
visual feedback, a settings app, a layout editor and System Settings pages.

%prep
%autosetup -n PlasmaZones-%{version}

%build
# PHOSPHOR_DEPS_ARCHIVES: CMake checks each archive in the source directory against
# its pin and unpacks it, so the build never reaches the network.
# BUILD_TESTING=OFF: the suite needs glslang and a session D-Bus (upstream's recipe).
%cmake \
  -DBUILD_TESTING=OFF \
  -DPHOSPHOR_DEPS_ARCHIVES=%{_sourcedir}
%cmake_build

%install
%cmake_install
%fdupes %{buildroot}%{_datadir}

%check
# The effect, the daemon, its unit and the private libraries sit where KWin,
# systemd and the run paths look for them.
test -f %{buildroot}%{_libdir}/qt6/plugins/kwin/effects/plugins/kwin_effect_plasmazones.so
test -x %{buildroot}%{_bindir}/plasmazonesd
grep -q '^ExecStart=%{_bindir}/plasmazonesd$' %{buildroot}%{_userunitdir}/plasmazones.service
test -s %{buildroot}%{_libdir}/phosphor-works/%{name}/libPhosphorControl.so.0

%pre
%systemd_user_pre plasmazones.service

%post
%systemd_user_post plasmazones.service

%preun
%systemd_user_preun plasmazones.service

%postun
%systemd_user_postun_with_restart plasmazones.service

%files
%license LICENSES/GPL-3.0-or-later.txt LICENSES/LGPL-2.1-or-later.txt
%license %{_datadir}/licenses/%{name}/
%doc README.md CHANGELOG.md
%{_bindir}/plasmazones*
%{_bindir}/phosphor-pack-validate
# Private copies of the Phosphor libraries at the pinned commits, found through run
# paths: nothing in the linker cache, no file shared with another package.
%dir %{_libdir}/phosphor-works
%{_libdir}/phosphor-works/%{name}/
%dir %{_libdir}/qt6/plugins/kwin
%dir %{_libdir}/qt6/plugins/kwin/effects
%dir %{_libdir}/qt6/plugins/kwin/effects/plugins
%{_libdir}/qt6/plugins/kwin/effects/plugins/kwin_effect_plasmazones.so
%dir %{_libdir}/qt6/plugins/phosphor-works
%dir %{_libdir}/qt6/plugins/phosphor-works/control
%{_libdir}/qt6/plugins/phosphor-works/control/placement.so
%{_libdir}/qt6/plugins/phosphor-works/control/plasmazones.so
%{_libdir}/qt6/plugins/plasma/kcms/systemsettings/kcm_plasmazones_*.so
%{_datadir}/dbus-1/interfaces/org.phosphor_works.*.xml
%{_datadir}/dbus-1/services/org.phosphor_works.Placement.service
%{_datadir}/applications/org.phosphor_works.*.desktop
%{_datadir}/applications/kcm_plasmazones_*.desktop
%{_datadir}/metainfo/org.phosphor_works.*.metainfo.xml
%{_datadir}/kglobalaccel/plasmazonesd.desktop
%dir %{_datadir}/systemsettings
%dir %{_datadir}/systemsettings/categories
%{_datadir}/systemsettings/categories/settings-windowmanagement-plasmazones.desktop
%{_datadir}/phosphor-works/
%{_datadir}/icons/hicolor/*/apps/org.phosphor_works.*
%{_datadir}/icons/hicolor-light/
%{_userunitdir}/plasmazones.service

%changelog
