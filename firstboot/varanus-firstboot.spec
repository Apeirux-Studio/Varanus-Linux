#
# spec file for package varanus-firstboot
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           varanus-firstboot
Version:        0.2.0
Release:        0
Summary:        First-login helper for codecs, the NVIDIA driver and the time zone
License:        MIT
URL:            https://github.com/Apeirux-Studio/Varanus-Linux
Source0:        LICENSE
Source1:        varanus-firstboot
Source2:        root
Source3:        varanus_firstboot.py
Source4:        codecs
Source5:        org.varanus.firstboot.policy
Source6:        varanus-firstboot.desktop
Source7:        varanus-firstboot-autostart.desktop
# vendor-repos/ (a folder, so no Source tag): the Packman and NVIDIA keys and their pinned
# fingerprints (openspec/changes/add-first-boot-helper/design.md D6). OBS's scm bridge packs
# it as vendor-repos.obscpio and obs-build unpacks it into the sources; tools/local-build
# does the same. So the source RPM lacks it: rebuild from git or OBS, not from the source RPM.
# gpg2, python3-base: %%check runs the root helper's own key check on the shipped keys.
# desktop-file-utils: %%check validates the desktop entries. It also brings glib, which
# rpmlint-mini's bundled desktop-file-validate needs (without it every .desktop file shows
# as invalid-desktopfile).
BuildRequires:  desktop-file-utils
BuildRequires:  gpg2
BuildRequires:  python3-base
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true.
# - python3-base, python3-PyQt6: the window (PyQt6 Qt Widgets) and the root helper run
#   /usr/bin/python3. Both are the primary Python's provides, so the PyQt6 module always
#   matches the interpreter.
# - pkexec: the window starts the root helper with it. By name: run0-wrappers also has a
#   /usr/bin/pkexec, which doesn't read polkit actions.
# - polkit: reads the action and owns its folder.
# - zypper, rpm: the root helper's repo, key and package work; the window reads repos and
#   vendors without root.
# - gpg2: reads the shipped keys' fingerprints before rpm imports them, and checks the
#   signature of NVIDIA's repo metadata before the window shows the license text.
# - ca-certificates-mozilla: the window downloads NVIDIA's license text over HTTPS.
# - varanus-secureboot >= 0.3.1: writes the list of queued certificates the window reads
#   (shim's MokNew is root-only while it waits); the flag is older.
# - systemd: the root helper sets the time zone with timedatectl (timedated).
# - timezone: the window and the root helper read tzdata's tzdata.zi (the zone list),
#   zone.tab and iso3166.tab (the zones of a country). varanus-base brings it today, but
#   this package must not rely on that.
Requires:       ca-certificates-mozilla
Requires:       gpg2
Requires:       pkexec
Requires:       polkit
Requires:       python3-PyQt6
Requires:       python3-base
Requires:       rpm
Requires:       systemd
Requires:       timezone
Requires:       varanus-secureboot >= 0.3.1
Requires:       zypper
BuildArch:      noarch

%description
Varanus OS can't ship media codecs or NVIDIA's driver itself. This helper
offers them in a small window that opens at login, in any freedesktop
session, and that is also in the app menu (Varanus Setup). It also asks for
the time zone when the installer's default was kept.

- Time zone, offered only when the installer left a marker saying no zone
  was picked, and while the system's zone is still the one it kept: Set
  (with timedatectl) or Keep. Detect asks download.opensuse.org for the
  country, only when clicked, and preselects one of its zones.

- Media codecs: adds Packman Essentials with Packman's key as Varanus pins
  it, switches only the installed codec packages Packman builds (FFmpeg
  libraries, VLC, libheif, libfdk-aac) plus the GStreamer codec plugins, and
  installs OpenH264 from Tumbleweed's repo-openh264 and Tumbleweed's
  GStreamer FFmpeg plugin (H.264 in GStreamer apps).
- NVIDIA driver, offered only for an NVIDIA GPU the open G07 module supports:
  adds NVIDIA's repo through Tumbleweed's openSUSE-repos-Tumbleweed-NVIDIA
  with NVIDIA's key as Varanus pins it, shows NVIDIA's license, and installs
  varanus-nvidia once the user accepts it.

At login it opens only for members of wheel, only while something it
offers isn't set up, and not after the user turned "Show at login" off.
Changes need an admin's password (polkit action org.varanus.firstboot.setup);
the window shows every command it runs, so each step can be done again by
hand.

%prep
cp %{SOURCE0} .

%build

%install
install -Dpm 0755 %{SOURCE1} %{buildroot}%{_bindir}/varanus-firstboot
install -Dpm 0755 %{SOURCE2} %{buildroot}%{_libexecdir}/varanus-firstboot/root
install -Dpm 0644 %{SOURCE3} %{buildroot}%{_datadir}/varanus-firstboot/varanus_firstboot.py
install -Dpm 0644 %{SOURCE4} %{buildroot}%{_datadir}/varanus-firstboot/codecs
# rpmlint reports polkit-untracked-privilege (badness 10, under the build's threshold): only
# actions in SUSE's polkit-default-privs are tracked, and openSUSE's rpmlint lets no
# rpmlintrc filter it. The action's own defaults apply (task 3.4's install test).
install -Dpm 0644 %{SOURCE5} %{buildroot}%{_datadir}/polkit-1/actions/org.varanus.firstboot.policy
install -Dpm 0644 %{SOURCE6} %{buildroot}%{_datadir}/applications/varanus-firstboot.desktop
# varanus-check: allow-etc XDG autostart's default folder; /usr/etc/xdg is seen only where the session's XDG_CONFIG_DIRS names it (docs/decisions.md "First-boot helper").
install -Dpm 0644 %{SOURCE7} %{buildroot}%{_sysconfdir}/xdg/autostart/varanus-firstboot.desktop
# The installer's time zone marker (add-timezone-offer design D1): written by
# varanus-installer's post script, removed by the root helper's timezone verb. rpmlint warns
# ghost-files-without-postin: on purpose, nothing creates it in %%post, since its presence
# means the installer kept its default zone. It also warns dir-or-file-outside-snapshot: the
# marker is the installer's one-time note, and /var/lib keeps it across a rollback.
install -d -m 0755 %{buildroot}%{_localstatedir}/lib/varanus-firstboot
touch %{buildroot}%{_localstatedir}/lib/varanus-firstboot/timezone-default

# Vendor folders: files 0644, folders 0755, whatever the checkout's modes.
cp -r %{_sourcedir}/vendor-repos %{buildroot}%{_datadir}/varanus-firstboot/
find %{buildroot}%{_datadir}/varanus-firstboot/vendor-repos -type d -exec chmod 0755 {} +
find %{buildroot}%{_datadir}/varanus-firstboot/vendor-repos -type f -exec chmod 0644 {} +

%check
data=%{buildroot}%{_datadir}/varanus-firstboot
desktop-file-validate %{buildroot}%{_datadir}/applications/varanus-firstboot.desktop
desktop-file-validate %{buildroot}%{_sysconfdir}/xdg/autostart/varanus-firstboot.desktop
# The Python files parse (no bytecode written).
python3 -I -B -c 'import ast, sys; [ast.parse(open(f).read(), f) for f in sys.argv[1:]]' \
  %{buildroot}%{_bindir}/varanus-firstboot %{buildroot}%{_libexecdir}/varanus-firstboot/root \
  "$data/varanus_firstboot.py"
# Keys and pins (design D6), with the root helper's own check: every pinned fingerprint has
# its key file holding just that key, and every key file is pinned. Exactly the two vendor
# folders the helper uses.
[ "$(cd "$data/vendor-repos" && echo *)" = "nvidia packman" ] \
  || { echo "vendor-repos: want nvidia and packman, have $(ls "$data/vendor-repos")"; exit 1; }
python3 -I -B -c '
import sys
sys.path.insert(0, sys.argv[1])
import varanus_firstboot as vf
try:
    for v in ("packman", "nvidia"):
        for fpr, path in vf.pinned_keys(v, data=sys.argv[1]):
            print(f"{v}: {fpr} {path.name}")
except vf.PinError as e:
    sys.exit(f"vendor-repos: {e}")
if not vf.codec_globs(data=sys.argv[1]):
    sys.exit("codecs: no globs")
' "$data"

%files
%license LICENSE
%{_bindir}/varanus-firstboot
%{_libexecdir}/varanus-firstboot
%{_datadir}/varanus-firstboot
%{_datadir}/polkit-1/actions/org.varanus.firstboot.policy
%{_datadir}/applications/varanus-firstboot.desktop
%dir %{_localstatedir}/lib/varanus-firstboot
%ghost %attr(0644,root,root) %{_localstatedir}/lib/varanus-firstboot/timezone-default
%dir %{_sysconfdir}/xdg/autostart
%config(noreplace) %{_sysconfdir}/xdg/autostart/varanus-firstboot.desktop

%changelog
