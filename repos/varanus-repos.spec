#
# spec file for package varanus-repos
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

# Varanus's OBS repos as a zypp repo service, the way openSUSE-repos-Tumbleweed ships
# Tumbleweed's (docs/decisions.md "Our repos on installed systems"; design:
# openspec/changes/archive/2026-12-24-add-release-package/design.md D6; one repo since
# openspec/changes/add-release-flow/design.md D6).
# The CPU target's repo directory. A later target's project sets it in its prjconf
# (Macros: %%varanus_repo_dir x86_64_v4) and builds this same spec.
%{!?varanus_repo_dir:%global varanus_repo_dir x86_64_v3}
%global service_dir %{_datadir}/zypp/local/service/varanus
%global obs_key gpg-pubkey-017f0948-6b11fde0
Name:           varanus-repos
Version:        0.2.0
Release:        0
Summary:        Varanus OS repositories
License:        MIT
URL:            https://github.com/Apeirux-Studio/Varanus-Linux
Source0:        LICENSE
Source1:        repoindex.xml
# The home:johnny_swingdice OBS project key (fingerprint
# 0D985E0046888A1368D57B7092F2ED99017F0948), as OBS publishes it in repomd.xml.key. Named
# as rpm names the key, so openSUSE-build-key's importer skips it once it is in the rpm database.
Source2:        %{obs_key}.asc
# %%post arms openSUSE-build-key's importer, %%posttrans and %%preun run zypper.
Requires:       openSUSE-build-key
Requires:       zypper
Requires(post): coreutils
Requires(post): openSUSE-build-key
Requires(posttrans): zypper
Requires(preun): zypper
BuildArch:      noarch

%description
The Varanus OS repository (Release on the openSUSE Build Service,
which holds only tested builds) as the zypp repo service "varanus",
with the key its metadata is signed with. A package update can move
the repositories.

%prep
cp %{SOURCE0} .

%build

%install
install -D -m 0644 %{SOURCE1} %{buildroot}%{service_dir}/repo/repoindex.xml
# libzypp reads repo variables only from /etc/zypp/vars.d (17.38.19, not /usr/etc).
# varanus-check: allow-etc zypp reads repo variables only from /etc/zypp/vars.d
install -d %{buildroot}%{_sysconfdir}/zypp/vars.d %{buildroot}%{_sysconfdir}/zypp/services.d
echo %{varanus_repo_dir} > %{buildroot}%{_sysconfdir}/zypp/vars.d/varanus_repo_dir
# zypper addservice writes the service file in %%posttrans; owned here so erase removes it.
touch %{buildroot}%{_sysconfdir}/zypp/services.d/varanus.service
install -D -m 0644 %{SOURCE2} %{buildroot}%{_prefix}/lib/rpm/gnupg/keys/%{obs_key}.asc

%check
test "$(cat %{buildroot}%{_sysconfdir}/zypp/vars.d/varanus_repo_dir)" = %{varanus_repo_dir}
test "$(grep -c '<repo ' %{buildroot}%{service_dir}/repo/repoindex.xml)" = 1
grep -q 'alias="release"' %{buildroot}%{service_dir}/repo/repoindex.xml
grep -q 'gpg-pubkey-017f0948-6b11fde0.asc' %{buildroot}%{service_dir}/repo/repoindex.xml

%post
# The plain repo files Agama writes from the image profile (one, varanus-release, since
# varanus-installer moved to :Release; the three older ones before): the service takes them over.
for f in varanus-release varanus-core varanus-gaming varanus-kernel; do
  if [ -f %{_sysconfdir}/zypp/repos.d/$f.repo ]; then
    echo "The varanus service now manages repository $f."
    echo "Storing the old copy as %{_sysconfdir}/zypp/repos.d/$f.repo.rpmsave"
    mv %{_sysconfdir}/zypp/repos.d/$f.repo %{_sysconfdir}/zypp/repos.d/$f.repo.rpmsave
  fi
done
# rpm holds its lock during the transaction, so no scriptlet can import our key
# (docs/research/release-package.md "varanus-repos"). openSUSE-build-key's importer does it
# once zypper has finished; arm it as that package's own %%post does. Its timer has only
# OnUnitActiveSec=5min, counted from the service's last run: while the service hasn't run
# since boot the timer never fires (seen in the VM, 2026-12-24). So start the service as well.
# This run aborts (zypper running) or fails on rpm's lock, and the timer then retries every
# 5 minutes until the import works and the importer stops it.
: > %{_localstatedir}/lib/openSUSE-build-key/imported
test -x %{_bindir}/systemctl && systemctl enable openSUSE-build-key-import.timer &&
  systemctl start openSUSE-build-key-import.timer &&
  systemctl start --no-block openSUSE-build-key-import.service || :

%posttrans
# As openSUSE-repos-Tumbleweed: these zypper runs don't touch the running transaction.
# The service refresh also applies a changed repoindex.xml on update.
if [ ! -s %{_sysconfdir}/zypp/services.d/varanus.service ]; then
  ZYPP_READONLY_HACK=1 zypper -n addservice %{service_dir} varanus || :
fi
ZYPP_READONLY_HACK=1 zypper -n refresh-services varanus || :

# In %%preun, not %%postun as openSUSE-repos-Tumbleweed: by %%postun rpm has removed the
# service file (%%ghost), and zypper would no longer find the service whose repos it removes.
%preun
if [ "$1" = 0 ]; then
  ZYPP_READONLY_HACK=1 zypper -n removeservice varanus || :
fi

%files
%license LICENSE
%dir %{_datadir}/zypp
%dir %{_datadir}/zypp/local
%dir %{_datadir}/zypp/local/service
%dir %{service_dir}
%dir %{service_dir}/repo
%{service_dir}/repo/repoindex.xml
%dir %{_sysconfdir}/zypp
%dir %{_sysconfdir}/zypp/vars.d
# The build decides the value: an update replaces it, a local edit is kept as .rpmsave.
%config %{_sysconfdir}/zypp/vars.d/varanus_repo_dir
%dir %{_sysconfdir}/zypp/services.d
%ghost %{_sysconfdir}/zypp/services.d/varanus.service
%{_prefix}/lib/rpm/gnupg/keys/%{obs_key}.asc

%changelog
