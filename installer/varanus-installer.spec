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
Version:        0.5.0
Release:        0
Summary:        Agama installer configuration for the Varanus OS ISO
License:        MIT
URL:            https://github.com/Apeirux-Studio/Varanus-Linux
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
Source10:       50-varanus-splash.conf
Source11:       05-varanus-cursor.issue
Source12:       grub-menu
# disk-notice: openspec/changes/archive/2026-12-28-installer-disk-notice (design.md D1 to D5).
Source13:       disk-notice
# vendor-repos/ (a folder, so no Source tag): one folder per vendor repo the post script
# can add (openspec/changes/archive/2026-12-17-add-brave/design.md D3). OBS's scm bridge
# packs it as vendor-repos.obscpio and obs-build unpacks it into the sources, then deletes it
# (obs-scm-bridge cpio_directories, obs-build's build); tools/local-build does the same.
# So the source RPM lacks it: rebuild from git or OBS, not from the source RPM.
# gpg2: %%check reads the vendor keys' fingerprints.
BuildRequires:  gpg2
BuildRequires:  jq
BuildRequires:  pkgconfig
BuildRequires:  pkgconfig(systemd)
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true.
# - agama: reads the product file and runs the web server the unit waits for.
# - coreutils, gawk, grep: the post script (chroot, timeout, seq, readlink, mktemp; awk;
#   grep).
# - bash: the post script, and the gdm drop-in that ends the splash.
# - agama-cli: `agama config show` / `agama config load` (load-profile, post script),
#   `agama questions ask` (disk-notice, post script).
# - curl: disk-notice reads Agama's storage proposal and device list from its HTTP API.
# - jq: the post script reads Agama's config; disk-notice reads the API's answers.
# - mokutil: the post script queues the kernel-cachyos certificate.
# - rpm, zypper: the post script imports a picked vendor's keys into the target and
#   installs its apps there with --root.
# - shadow: the post script's `usermod -R /mnt` (the target may have no usermod).
# - util-linux: mount, umount and mountpoint in the post script; setterm in the gdm
#   drop-in; agetty reads the issue file (and owns /usr/lib/issue.d).
Requires:       agama
Requires:       agama-cli
Requires:       bash
Requires:       coreutils
Requires:       curl
Requires:       gawk
Requires:       grep
Requires:       jq
Requires:       mokutil
Requires:       rpm
Requires:       sed
Requires:       shadow
Requires:       systemd
Requires:       util-linux
Requires:       zypper
BuildArch:      noarch

%description
Configuration for the Agama installer on the Varanus OS installer ISO. It
is meant for the ISO only, not for installed systems.

- The Varanus product (varanus.yaml in Agama's products.d): SELinux as the
  only pattern, an explicit package list headed by varanus-base and both
  kernels, the Brave browser as a choice in the software step (checked by
  default), classic GRUB, and Tumbleweed's btrfs snapshot layout.
- An image profile, loaded at boot by varanus-installer-profile.service before
  the user reaches the web UI: the Varanus product, onlyRequired (no
  Recommends, as on Varanus), the Varanus repositories with their signing key
  fingerprint, and / mounted with compress=zstd:1 (Agama ignores a product's
  mount options). It only loads the settings; nothing is installed until the
  user starts the installation. No vendor repository is in it, so no
  vendor's server can stop an installation.
- A disk notice at startup: on a machine with more than one disk, a dialog
  names the disk the installer will erase (model, size, what is on it) and
  where on the Storage page to pick another disk or keep its data.
- A post-install script: adds the first user to the gamemode and lact groups,
  queues the kernel-cachyos Secure Boot certificate with that user's password
  for MokManager, makes the new system's GRUB menu a flat list of every kernel
  with recovery entries that start without the GPU driver (nomodeset), sets
  the default boot kernel with varanus-secureboot, and
  removes the SELinux pattern packages (their contents stay, required by
  varanus-base). If the user picked a vendor's app in the software step
  (Brave), it adds that vendor's repository to the new system with the
  vendor's keys shipped here and installs the app; if that fails, Varanus
  still installs and a notice names the command that adds the app later.
  Then it removes the Varanus pattern packages. Its log is
  %{_localstatedir}/log/varanus-post.log in the installer.
- Vendor repositories (vendor-repos/, under %{_datadir}/varanus-installer):
  for each, the vendor's own .repo file, its public keys, their pinned
  fingerprints, the pattern that picks it and the packages to install.
- A CPU check at boot: on a CPU below x86-64-v3 the installer doesn't start
  (gdm and agama-autoinstall are skipped) and the text console explains why.
- The end of the boot splash: before the installer's display session starts,
  the text console is cleared and the splash quits, so no boot text shows
  between the splash and the installer. The console's cursor comes back with
  its login prompt.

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
install -Dpm 0755 %{SOURCE12} %{buildroot}%{_libexecdir}/varanus-installer/grub-menu
install -Dpm 0755 %{SOURCE13} %{buildroot}%{_libexecdir}/varanus-installer/disk-notice
install -Dpm 0644 %{SOURCE8} %{buildroot}%{_unitdir}/varanus-installer-cpu-check.service
# The same drop-in for both: skip the unit when cpu-check flagged the CPU. One file,
# and a symlink to it (systemd reads drop-ins through symlinks; rpmlint files-duplicate).
install -Dpm 0644 %{SOURCE9} %{buildroot}%{_unitdir}/gdm.service.d/50-varanus-cpu-check.conf
mkdir -p %{buildroot}%{_unitdir}/agama-autoinstall.service.d
ln -s ../gdm.service.d/50-varanus-cpu-check.conf \
  %{buildroot}%{_unitdir}/agama-autoinstall.service.d/50-varanus-cpu-check.conf
# Sorts before Agama's /etc/systemd/system/gdm.service.d/plymouth-workaround.conf, so its
# plymouth quit runs first (comments in the file).
install -Dpm 0644 %{SOURCE10} %{buildroot}%{_unitdir}/gdm.service.d/50-varanus-splash.conf
# Escape codes only (show the cursor, default cursor shape), no newline: agetty prints it
# with its issue text. No comment possible, agetty would print it.
install -Dpm 0644 %{SOURCE11} %{buildroot}%{_prefix}/lib/issue.d/05-varanus-cursor.issue

# Vendor folders: files 0644, folders 0755, whatever the checkout's modes.
cp -r %{_sourcedir}/vendor-repos %{buildroot}%{_datadir}/varanus-installer/
find %{buildroot}%{_datadir}/varanus-installer/vendor-repos -type d -exec chmod 0755 {} +
find %{buildroot}%{_datadir}/varanus-installer/vendor-repos -type f -exec chmod 0644 {} +

%check
bash -n %{buildroot}%{_libexecdir}/varanus-installer/varanus-post.sh
bash -n %{buildroot}%{_libexecdir}/varanus-installer/load-profile
bash -n %{buildroot}%{_libexecdir}/varanus-installer/cpu-check
bash -n %{buildroot}%{_libexecdir}/varanus-installer/grub-menu
bash -n %{buildroot}%{_libexecdir}/varanus-installer/disk-notice
# The issue file is exactly the two escape codes in agetty's \e notation, nothing printable.
[ "$(cat %{SOURCE11})" = '\e[?25h\e[?0c' ] || { echo "05-varanus-cursor.issue changed"; exit 1; }
# The profile load-profile sends to Agama: valid JSON, and the post script named by a
# file:// URL to where this package installs it. By URL, not inlined: a user's inst.auto
# profile that sets any scripts replaces ours, and then needs only this one entry to keep
# it (docs/research/installer.md "A user's profile replaces our scripts").
jq -e '.product.id == "Varanus" and .software.onlyRequired
       and ([.software.extraRepositories[].alias]
            == ["varanus-release"])
       and .scripts.post == [{"name": "varanus-post", "chroot": false,
         "url": "file://%{_libexecdir}/varanus-installer/varanus-post.sh"}]' \
  %{SOURCE2} >/dev/null

# Vendor folders (design.md D3): the keys shipped and the fingerprints pinned are the same
# set, one key per file (the post script imports every key in keys/), and each folder has
# what the post script reads: one .repo file named and sectioned as the folder, a pattern
# and packages.
export GNUPGHOME=$(mktemp -d)
trap 'rm -rf "$GNUPGHOME"' EXIT
n=0
for d in %{buildroot}%{_datadir}/varanus-installer/vendor-repos/*/; do
  a=$(basename "$d")
  bad() { echo "vendor-repos/$a: $*"; exit 1; }
  [ "$(ls "$d" | grep '\.repo$')" = "$a.repo" ] || bad "needs exactly one .repo file, $a.repo"
  grep -qx "\[$a\]" "$d$a.repo" || bad "$a.repo has no [$a] section"
  grep -Eqx '[a-z0-9_]+' "$d/pattern" || bad "pattern is not one pattern name"
  grep -Eq '^[a-z0-9]' "$d/packages" || bad "packages names no package"
  : >"$GNUPGHOME/shipped"
  for k in "$d"keys/*.asc; do
    [ -f "$k" ] || bad "no key files"
    [ "$(gpg --show-keys --with-colons "$k" | grep -c '^pub:')" = 1 ] || bad "$k: not one key"
    gpg --show-keys --with-colons "$k" |
      awk -F: '$1 == "pub" {p = 1} $1 == "fpr" && p {print $10; exit}' >>"$GNUPGHOME/shipped"
  done
  shipped=$(sort "$GNUPGHOME/shipped")
  pinned=$(sort "$d/fingerprints")
  [ "$shipped" = "$pinned" ] || bad "key files ($(echo $shipped)) and fingerprints ($(echo $pinned)) differ"
  n=$((n + 1))
done
[ "$n" -ge 1 ] || { echo "no vendor folders"; exit 1; }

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
%{_unitdir}/gdm.service.d/50-varanus-splash.conf
%{_unitdir}/agama-autoinstall.service.d/50-varanus-cpu-check.conf
%{_presetdir}/80-varanus-installer.preset
%{_prefix}/lib/issue.d/05-varanus-cursor.issue

%changelog
