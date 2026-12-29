#!/bin/bash
# SPDX-License-Identifier: MIT
# BeautyLine's fallback chain (BeautyLine -> Adwaita -> AdwaitaLegacy, then breeze) is
# installed whole with Recommends off: KIconThemes builds the chain when a KDE program first
# loads an icon, and logs 'Icon theme "AdwaitaLegacy" not found.' for a missing link.
# First the built RPM without the new Requires (rpm --nodeps), then through zypper.
# kiconfinder6 (kf6-kiconthemes-devel) is the KDE program that loads the theme.
# Mutates the container. The built RPM comes in on stdin as a tar:
#   tar -cC build-out/beautyline-icon-theme . | tools/tw bash -c "$(cat tests/beautyline-icon-theme/chain-test.sh)"
set -uo pipefail
cd /tmp || exit 1
mkdir -p in && tar -xC in
mkdir -p /etc/zypp/zypp.conf.d
printf '[main]\nsolver.onlyRequires = true\n' > /etc/zypp/zypp.conf.d/50-test.conf
zypper -q ref >/dev/null
zypper -n -q in adwaita-icon-theme hicolor-icon-theme kf6-breeze-icons kf6-kiconthemes-devel \
  >/dev/null 2>&1 || { echo "FAIL: install of the old Requires"; exit 1; }
mkdir -p ~/.config
printf '[Icons]\nTheme=BeautyLine\n' > ~/.config/kdeglobals
# Qt logs to the journal when stderr isn't a terminal; force stderr. LC_ALL: no locale note.
lookup() { LC_ALL=C.UTF-8 QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen kiconfinder6 folder 2>&1; }

# Before: BeautyLine with only the Requires it had (rpm --nodeps leaves out the new one).
rpm -i --nodeps in/beautyline-icon-theme-*.noarch.rpm || { echo "FAIL: rpm -i"; exit 1; }
echo "[before: legacy theme installed] -> $(rpm -q adwaita-icon-theme-legacy >/dev/null && echo yes || echo no)"
echo "[before: AdwaitaLegacy warning] -> $(lookup | grep -c 'AdwaitaLegacy" not found')"

# After: the same RPM through zypper, which installs its Requires.
rpm -e --nodeps beautyline-icon-theme
zypper -n -q --no-gpg-checks in in/beautyline-icon-theme-*.noarch.rpm >/dev/null \
  || { echo "FAIL: install of the built RPM"; exit 1; }
echo "[after: legacy theme installed] -> $(rpm -q adwaita-icon-theme-legacy >/dev/null && echo yes || echo no)"
echo "[after: AdwaitaLegacy index.theme] -> $(test -f /usr/share/icons/AdwaitaLegacy/index.theme && echo present || echo missing)"
out=$(lookup)
echo "[after: AdwaitaLegacy warning] -> $(grep -c 'AdwaitaLegacy" not found' <<<"$out")"
echo "[after: any theme-not-found warning] -> $(grep -c 'not found' <<<"$out")"
echo "[after: folder icon] -> $out"
