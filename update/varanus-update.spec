#
# spec file for package varanus-update
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus OS contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           varanus-update
Version:        0.1.0
Release:        0
Summary:        System update command and optimized library copies for Varanus OS
License:        MIT
URL:            https://github.com/Apeirux-Studio/Varanus-Linux
Source0:        LICENSE
Source1:        varanus-update
Source2:        varanus-hwcaps
Source3:        varanus_hwcaps.py
Source4:        varanus-hwcaps-reminder
# libzypp: owns the commit plugin folder, which the build's file list check wants owned.
# python3-base, python3-solv: %%check runs the finder's parsers on sample input.
BuildRequires:  libzypp
BuildRequires:  python3-base
BuildRequires:  python3-solv
# Requires, not Recommends: Varanus runs with solver.onlyRequires = true.
# - /usr/bin/python3, python3-solv: the finder reads zypp's cache and the rpm database with
#   libsolv's bindings. python3-solv is the primary Python's provide, so the module always
#   matches the interpreter.
# - zypper: refresh, dup and install; it also brings libzypp, which runs the commit plugin
#   and owns its folder.
# - sudo: varanus-update re-runs itself through sudo for a user other than root.
Requires:       %{_bindir}/python3
Requires:       python3-solv
Requires:       sudo
Requires:       zypper
BuildArch:      noarch

%description
varanus-update updates the whole system in one command: it refreshes the
repos, runs zypper dup, then installs the CPU-optimized library copies.

Tumbleweed builds some libraries a second time for newer x86-64 levels
(packages named <library>-x86-64-v3, loaded by glibc on CPUs that support
it) and delivers them only through Supplements, which Varanus turns off
with Recommends. varanus-hwcaps lists the copies this system could use:
those of installed packages, for the levels glibc says the CPU supports,
from the enabled repos, skipping any a zypper lock covers. Run as root,
"varanus-hwcaps install" installs them in one transaction.

After each zypper transaction, a zypp commit plugin writes to the
terminal how many copies are missing. It installs nothing.

%prep
cp %{SOURCE0} .

%build

%install
install -Dpm 0755 %{SOURCE1} %{buildroot}%{_bindir}/varanus-update
install -Dpm 0755 %{SOURCE2} %{buildroot}%{_bindir}/varanus-hwcaps
install -Dpm 0644 %{SOURCE3} %{buildroot}%{_datadir}/varanus-update/varanus_hwcaps.py
# rpmlint reports zypperplugin-file-unauthorized (badness 10, under the build's threshold):
# only plugins on SUSE's zypper-plugins whitelist pass, and no rpmlintrc filters it.
install -Dpm 0755 %{SOURCE4} %{buildroot}%{_prefix}/lib/zypp/plugins/commit/varanus-hwcaps-reminder

%check
# The parsers on sample input: the loader's level list (design D4) and zypp's lock file
# as `zypper addlock` writes it (D5; docs/research/hwcaps.md "For the finder").
python3 -I -B - %{buildroot}%{_datadir}/varanus-update <<'PY'
import sys
sys.path.insert(0, sys.argv[1])
import varanus_hwcaps as h
help_text = """Subdirectories of glibc-hwcaps directories, in priority order:
  x86-64-v4
  x86-64-v3 (supported, searched)
  x86-64-v2 (supported, searched)
"""
assert h.cpu_levels(help_text) == {2, 3}, h.cpu_levels(help_text)
assert h.cpu_levels("no such section\n") == set()
import tempfile
with tempfile.NamedTemporaryFile("w", delete=False) as f:
    f.write("type: package\nmatch_type: glob\ncase_sensitive: on\nsolvable_name: libzstd1-x86-64-v3\n\n"
            "repo: repo-oss\ntype: package\nmatch_type: glob\ncase_sensitive: on\nsolvable_name: *-x86-64-v4\n")
locks = h.read_locks(f.name)
assert [m("libzstd1-x86-64-v3") for m in locks] == [True, False]
assert [m("libfoo-x86-64-v4") for m in locks] == [False, True]
assert not any(m("libzstd1") for m in locks)
PY
python3 -I -B -c 'import ast, sys; [ast.parse(open(f).read(), f) for f in sys.argv[1:]]' \
  %{buildroot}%{_bindir}/varanus-hwcaps \
  %{buildroot}%{_prefix}/lib/zypp/plugins/commit/varanus-hwcaps-reminder
bash -n %{buildroot}%{_bindir}/varanus-update

%files
%license LICENSE
%{_bindir}/varanus-update
%{_bindir}/varanus-hwcaps
%{_datadir}/varanus-update
%{_prefix}/lib/zypp/plugins/commit/varanus-hwcaps-reminder

%changelog
