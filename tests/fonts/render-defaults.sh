#!/bin/bash
# SPDX-License-Identifier: MIT
# Tumbleweed's font rendering defaults: what fonts-config writes from its sysconfig template
# and what fontconfig then resolves for sans-serif. docs/research/fonts.md. Needs network.
# Run from the repo root:
#   docker run --rm -v "$PWD/tests/fonts:/t:ro" opensuse/tumbleweed bash /t/render-defaults.sh
set -uo pipefail
zypper -n -q refresh >/dev/null 2>&1
zypper -n -q install fonts-config fontconfig google-noto-sans-fonts >/dev/null 2>&1
rpm -q fonts-config fontconfig
echo "== /etc/sysconfig/fonts-config (filled from fonts-config's template)"
grep -vE '^\s*(#|$)' /etc/sysconfig/fonts-config
echo "== fonts-config's files in /etc/fonts/conf.d"
rpm -ql fonts-config | grep '^/etc/fonts/conf.d/' | sed 's/^/  /'
echo "== /etc/fonts/conf.d/10-rendering-options.conf (generated)"
cat /etc/fonts/conf.d/10-rendering-options.conf
echo "== resolved for sans-serif (first value wins)"
fc-match -v sans-serif | grep -E '^\s*(family|antialias|hinting|hintstyle|autohint|rgba|lcdfilter|embeddedbitmap):'
