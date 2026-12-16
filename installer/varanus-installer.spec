#
# spec file for package varanus-installer
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           varanus-installer
Version:        0.2.6
Release:        0
Summary:        Agama installer configuration for the Varanus OS ISO
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
Source0:        LICENSE
Source1:        varanus.yaml
Source2:        profile.json
Source3:        varanus-post.sh
Source4:        load-profile
Source5:        varanus-installer-profile.service
Source6:        80-varanus-installer.preset
Source7:        cpu-check
Source8:        varanus-installer-cpu-check.service
Source9:        50-varanus-cpu-check.conf
BuildRequires:  jq
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(systemd)
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true.
# - agama: reads the product file and runs the web server the unit waits for.
# - agama-cli: `agama config show` / `agama config load` (load-profile, post script).
# - jq: the post script reads Agama's config.
# - mokutil: the post script queues the kernel-cachyos certificate.
# - shadow: the post script's `usermod -R /mnt` (the target may have no usermod).
# - util-linux: mount, umount and mountpoint in the post script.
Requires:       agama
Requires:       agama-cli
Requires:       jq
Requires:       mokutil
Requires:       shadow
Requires:       systemd
Requires:       util-linux
BuildArch:      noarch

%description
Configuration for the Agama installer on the Varanus OS installer ISO. It
is meant for the ISO only, not for installed systems.

- The Varanus product (varanus.yaml in Agama's products.d): SELinux as the
  only pattern, an explicit package list headed by varanus-base and both
  kernels, the Brave browser, classic GRUB, and Tumbleweed's btrfs snapshot
  layout.
- An image profile, loaded at boot by varanus-installer-profile.service before
  the user reaches the web UI: the Varanus product, onlyRequired (no
  Recommends, as on Varanus), the Varanus repositories with their signing key
  fingerprint, Brave's repository as Brave's own instructions add it (alias
  brave-browser) with the fingerprints of the three keys Brave publishes, and
  / mounted with compress=zstd:1 (Agama ignores a product's
  mount options). It only loads the settings; nothing is installed until the
  user starts the installation.
- A post-install script: adds the first user to the gamemode and lact groups,
  queues the kernel-cachyos Secure Boot certificate with that user's password
  for MokManager, sets the default boot kernel with varanus-secureboot, and
  removes the SELinux pattern packages (their contents stay, required by
  varanus-base). Its log is %{_localstatedir}/log/varanus-post.log in the installer.
- A CPU check at boot: on a CPU below x86-64-v3 the installer doesn't start
  (gdm and agama-autoinstall are skipped) and the text console explains why.

%prep
cp %{SOURCE0} .

%build

%install
install -Dpm 0644 %{SOURCE1} %{buildroot}%{_datadir}/agama/products.d/varanus.yaml
install -Dpm 0644 %{SOURCE2} %{buildroot}%{_datadir}/varanus-installer/profile.json
install -Dpm 0755 %{SOURCE3} %{buildroot}%{_libexecdir}/varanus-installer/varanus-post.sh
install -Dpm 0755 %{SOURCE4} %{buildroot}%{_libexecdir}/varanus-installer/load-profile
install -Dpm 0644 %{SOURCE5} %{buildroot}%{_unitdir}/varanus-installer-profile.service
install -Dpm 0644 %{SOURCE6} %{buildroot}%{_presetdir}/80-varanus-installer.preset
install -Dpm 0755 %{SOURCE7} %{buildroot}%{_libexecdir}/varanus-installer/cpu-check
install -Dpm 0644 %{SOURCE8} %{buildroot}%{_unitdir}/varanus-installer-cpu-check.service
# The same drop-in for both: skip the unit when cpu-check flagged the CPU. One file,
# and a symlink to it (systemd reads drop-ins through symlinks; rpmlint files-duplicate).
install -Dpm 0644 %{SOURCE9} %{buildroot}%{_unitdir}/gdm.service.d/50-varanus-cpu-check.conf
mkdir -p %{buildroot}%{_unitdir}/agama-autoinstall.service.d
ln -s ../gdm.service.d/50-varanus-cpu-check.conf \
  %{buildroot}%{_unitdir}/agama-autoinstall.service.d/50-varanus-cpu-check.conf

%check
bash -n %{buildroot}%{_libexecdir}/varanus-installer/varanus-post.sh
bash -n %{buildroot}%{_libexecdir}/varanus-installer/load-profile
bash -n %{buildroot}%{_libexecdir}/varanus-installer/cpu-check
# The profile load-profile sends to Agama: valid JSON, and the post script named by a
# file:// URL to where this package installs it. By URL, not inlined: a user's inst.auto
# profile that sets any scripts replaces ours, and then needs only this one entry to keep
# it (docs/research/installer.md "A user's profile replaces our scripts").
jq -e '.product.id == "Varanus" and .software.onlyRequired
       and (.software.extraRepositories | length) == 4
       and ([.software.extraRepositories[] | select(.alias == "brave-browser")
             | .gpgFingerprints | length] == [3])
       and .scripts.post == [{"name": "varanus-post", "chroot": false,
         "url": "file://%{_libexecdir}/varanus-installer/varanus-post.sh"}]' \
  %{SOURCE2} >/dev/null

%pre
%service_add_pre varanus-installer-profile.service varanus-installer-cpu-check.service

%post
%service_add_post varanus-installer-profile.service varanus-installer-cpu-check.service

%preun
%service_del_preun varanus-installer-profile.service varanus-installer-cpu-check.service

%postun
%service_del_postun_without_restart varanus-installer-profile.service varanus-installer-cpu-check.service

%files
%license LICENSE
%dir %{_datadir}/agama
%dir %{_datadir}/agama/products.d
%{_datadir}/agama/products.d/varanus.yaml
%{_datadir}/varanus-installer
%{_libexecdir}/varanus-installer
%{_unitdir}/varanus-installer-profile.service
%{_unitdir}/varanus-installer-cpu-check.service
# Shared with gdm and agama, which own them too; not required, so owned here as well.
%dir %{_unitdir}/gdm.service.d
%dir %{_unitdir}/agama-autoinstall.service.d
%{_unitdir}/gdm.service.d/50-varanus-cpu-check.conf
%{_unitdir}/agama-autoinstall.service.d/50-varanus-cpu-check.conf
%{_presetdir}/80-varanus-installer.preset

%changelog
