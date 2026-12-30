#!/bin/bash
# SPDX-License-Identifier: MIT
# Which installed tools name opensuse-tumbleweed or test os-release ID/ID_LIKE against (open)suse.
#   docker run --rm --security-opt label=disable -v "$PWD/tests/release:/t:ro" opensuse/tumbleweed bash /t/id-scan.sh
set -uo pipefail
zypper -nq --gpg-auto-import-keys refresh >/dev/null
pk="grub2 grub2-x86_64-efi shim dracut transactional-update opensuse-welcome sdbootutil update-bootloader kernel-default snapper zypper PackageKit PackageKit-backend-zypp discover6 fwupd flatpak systemd systemd-boot os-prober mokutil plasma6-workspace kinfocenter6 AppStream fastfetch steam lact gamemode distrobox sddm-qt6 btrfsmaintenance purge-kernels-service agama openSUSE-repos-Tumbleweed python313-distro firewalld dkms kernel-install-tools"
for p in $pk; do zypper -nq install -y --no-recommends "$p" >/dev/null 2>&1; done
zypper -nq install -y grep findutils >/dev/null 2>&1
echo "== text files reading os-release and naming opensuse/suse"
grep -rlsI -e 'os-release' -e 'os_release' /usr/bin /usr/sbin /usr/lib /usr/libexec /usr/share /etc 2>/dev/null | grep -v -e /usr/share/doc -e /usr/share/licenses -e /usr/share/man -e /usr/share/locale | while read -r f; do
  m=$(grep -nE '(ID|ID_LIKE|os_id|distro)[^=]{0,30}(==|=~|!=|case|in |\[).{0,60}(opensuse|suse)|(opensuse|"suse"|\*suse\*|opensuse\*)\)' "$f" 2>/dev/null | head -3)
  [ -n "$m" ] && { echo "## $f ($(rpm -qf --qf '%{NAME}' "$f"))"; echo "$m" | cut -c1-200; }
done
echo "== files and binaries with the string opensuse-tumbleweed"
find /usr/bin /usr/sbin /usr/lib64 /usr/libexec /etc -type f -size +1k 2>/dev/null | while read -r f; do
  case $f in */os-release) continue;; esac
  if LC_ALL=C grep -qa opensuse-tumbleweed "$f"; then echo "$f"; fi
done
