#!/bin/bash
# SPDX-License-Identifier: MIT
# Does a package providing product() = Varanus in a plain createrepo_c repo give zypper a
# product:Varanus? (design add-release-package; docs/research/release-package.md)
#   docker run --rm -v "$PWD/tests/release:/t:ro" opensuse/tumbleweed bash /t/product-solvable.sh
set -euo pipefail
zypper -nq --gpg-auto-import-keys refresh >/dev/null
zypper -nq install -y rpm-build createrepo_c >/dev/null
mkdir -p /r/SPECS /repo
cat > /r/SPECS/vr.spec <<'S'
Name: varanus-release
Version: 20261223
Release: 0
Summary: test
License: MIT
BuildArch: noarch
Provides: product(Varanus) = 20261223-0
Provides: product-label() = Varanus%20OS
Provides: product() = Varanus
Provides: product-cpeid() = cpe%3A%2Fo%3Avaranus%3Avaranus%3A20261223
Provides: product-update() = dup
Provides: product-endoflife()
%description
test
%files
S
rpmbuild -bb --define "_topdir /r" /r/SPECS/vr.spec >/dev/null 2>&1
cp /r/RPMS/noarch/*.rpm /repo/; createrepo_c -q /repo
zypper -nq ar -G /repo test
zypper -nq refresh test >/dev/null
echo "== products from repo test"; zypper -n se -t product -r test || echo "exit $?"
echo "== info"; zypper -n info -t product Varanus || true
echo "== solvables"; zypper -n se -s -t product Varanus; echo "== select"; zypper -n --non-interactive install -D -t product Varanus 2>&1 | tail -8
