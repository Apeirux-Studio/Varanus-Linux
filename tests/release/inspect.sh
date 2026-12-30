#!/bin/bash
# SPDX-License-Identifier: MIT
# Inspect how Tumbleweed's openSUSE-release is packaged: file modes and flags,
# scripts, the os-release text, and which installed tools read the product files.
# Read-only, in a throwaway Tumbleweed container:
#   docker run --rm --security-opt label=disable -v "$PWD/tests/release:/t:ro" opensuse/tumbleweed bash /t/inspect.sh
set -euo pipefail

zypper -nq --gpg-auto-import-keys refresh >/dev/null
zypper -nq install -y gawk findutils >/dev/null
echo "== snapshot"; grep VERSION_ID /usr/lib/os-release
cd /tmp
zypper -nq download openSUSE-release >/dev/null
rpm=$(find /var/cache/zypp/packages -name 'openSUSE-release-[0-9]*.rpm' | head -1)
echo "== package: $(rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}' "$rpm")"

echo "== files (mode, flags, link target), license texts left out"
rpm -qp --qf '[%{FILEMODES:perms} %{FILEFLAGS:fflags} %{FILENAMES} %{FILELINKTOS}\n]' "$rpm" \
  | grep -v '/usr/share/licenses'

echo "== scripts"; rpm -qp --scripts "$rpm" || true
echo "== triggers"; rpm -qp --triggers "$rpm" || true
echo "== obsoletes/conflicts"; rpm -qp --obsoletes --conflicts "$rpm" || true

echo "== /usr/lib/os-release"; cat /usr/lib/os-release
echo "== /etc/os-release"; ls -l /etc/os-release
echo "== /etc/products.d"; ls -l /etc/products.d/
echo "== /etc/zypp/vendors.d/00-openSUSE.conf"; cat /etc/zypp/vendors.d/00-openSUSE.conf

echo "== installed files that name products.d or baseproduct"
zypper -nq install -y zypper grub2 >/dev/null 2>&1 || true
for f in $(rpm -ql zypper libzypp grub2 2>/dev/null | grep -E '/(bin|sbin|lib64|libexec)/|\.so' || true); do
  [[ -f $f ]] || continue
  if grep -qa -E 'products\.d|baseproduct' "$f" 2>/dev/null; then echo "$f"; fi
done

echo "== grub2-mkconfig: where the title name comes from"
grep -n -E 'GRUB_DISTRIBUTOR|os-release|OS=' /usr/sbin/grub2-mkconfig /etc/grub.d/10_linux 2>/dev/null \
  | head -30
echo "== /etc/default/grub GRUB_DISTRIBUTOR"
grep -n GRUB_DISTRIBUTOR /etc/default/grub 2>/dev/null || echo "(no /etc/default/grub or no line)"
echo "== who ships /etc/default/grub"; rpm -qf /etc/default/grub 2>/dev/null || true
echo "== grub2-mkconfig grub_os_id (reads /etc/SUSE-brand)"
sed -n '/^grub_os_id ()/,/^)/p' /usr/sbin/grub2-mkconfig
echo "== who ships SUSE-brand"; rpm -qf /usr/etc/SUSE-brand 2>/dev/null; cat /usr/etc/SUSE-brand 2>/dev/null

echo "== EFI directory and fallback: shim-install and update-bootloader"
zypper -nq install -y shim update-bootloader >/dev/null 2>&1 || true
grep -n -E 'os-release|GRUB_DISTRIBUTOR=|bootloader_id=|efi_distributor=|"opensuse"\*|ca_string=' /usr/sbin/shim-install
grep -n -E 'os-release|NAME|ca_string=' /usr/lib/bootloader/grub2-efi/install
grep -n -E 'efi_distro_dir=' /usr/lib/bootloader/include/library

echo "== packages whose dependencies name product(...), product_flavor(...), suse-release or distribution-release"
zypper -nq install -y libsolv-tools >/dev/null 2>&1
for s in /var/cache/zypp/solv/*/solv; do dumpsolv "$s"; done | awk '
  /^solvable:name:/ {name=$2; sect=""; next}
  /^solvable:(requires|recommends|supplements|conflicts|suggests|enhances):/ {sect=$1; next}
  /^[^ ]/ {sect=""; next}
  sect != "" && /product\(|product_flavor\(|suse-release|distribution-release/ {print name, sect, $0}
' | grep -v -E '^[A-Za-z-]*-release(-[a-z0-9-]+)? ' | sort -u
