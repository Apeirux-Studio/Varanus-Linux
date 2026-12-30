#!/bin/bash
# SPDX-License-Identifier: MIT
# Branding facts for add-branding task 1.2 (docs/research/branding.md):
#  (a) does Plymouth treat `splash=silent` as `splash`?
#  (b) do grub2-branding-openSUSE and -upstream share a provide or conflict?
#  (c) what does plymouth-dracut copy into the initrd for a two-step theme, and which font?
# Run: docker run --rm --security-opt label=disable -v "$PWD/tests/branding:/t:ro" opensuse/tumbleweed bash /t/test.sh
set -uo pipefail
zypper -n -q refresh >/dev/null 2>&1
zypper -n -q in -y findutils diffutils >/dev/null 2>&1

echo "== (b) grub2-branding provides / conflicts / obsoletes"
mkdir -p /tmp/rpms && cd /tmp/rpms || exit 1
zypper -n -q --pkg-cache-dir /tmp/rpms download grub2-branding-openSUSE grub2-branding-upstream \
  plymouth-branding-openSUSE plymouth-branding-upstream >/dev/null 2>&1
for f in $(find /tmp/rpms -name '*.rpm' | sort); do
  echo "-- $(rpm -qp --qf '%{NAME}-%{VERSION}-%{RELEASE}' "$f" 2>/dev/null)"
  for t in provides conflicts obsoletes supplements; do
    rpm -qp --"$t" "$f" 2>/dev/null | sed "s/^/   $t: /"
  done
done
echo "-- solver: grub2-branding-openSUSE installed, then install -upstream:"
zypper -n -q in -y grub2-branding-openSUSE >/dev/null 2>&1
zypper -n in -y grub2-branding-upstream 2>&1 | grep -iE 'REMOVED|NEW|conflict|^ +grub2-branding' | sed 's/^/   /'
rpm -q grub2-branding-openSUSE grub2-branding-upstream | sed 's/^/   installed: /'
grep -E '^GRUB_(THEME|BACKGROUND)' /etc/default/grub 2>/dev/null | sed 's/^/   \/etc\/default\/grub: /'

echo "== (a) Plymouth splash argument match"
zypper -n -q in -y plymouth plymouth-dracut plymouth-theme-spinner dracut \
  kernel-default-base >/dev/null 2>&1
rpm -q plymouth plymouth-dracut plymouth-theme-spinner kernel-default-base | sed 's/^/   /'
zypper -n -q mr -e repo-source >/dev/null 2>&1 || zypper -n -q ar -f \
  http://download.opensuse.org/tumbleweed/repo/src-oss repo-source >/dev/null 2>&1
zypper -n -q --gpg-auto-import-keys refresh repo-source >/dev/null 2>&1
zypper -n -q si -D -r repo-source plymouth >/dev/null 2>&1 ||
  zypper -n -q si -d plymouth >/dev/null 2>&1
src=$(find /usr/src/packages/SOURCES -name 'plymouth-*.tar.*' | head -1)
echo "   source: ${src##*/}"
mkdir -p /tmp/src && tar -xf "$src" -C /tmp/src
d=$(find /tmp/src -maxdepth 1 -mindepth 1 -type d | head -1)
echo "-- ply_kernel_command_line_has_argument (src/libply/ply-utils.c):"
awk '/^ply_kernel_command_line_has_argument/,/^}/' "$d"/src/libply/ply-utils.c | sed 's/^/   | /'
echo "-- \"splash\" checks in src/main.c:"
grep -n '"splash' "$d"/src/main.c | sed 's/^/   | /'
echo "-- patches in the source RPM touching splash:"
grep -l 'splash' /usr/src/packages/SOURCES/*.patch 2>/dev/null | sed 's/^/   /' || echo "   (none)"

echo "-- plymouthd behavior with fake command lines (no DRM in a container):"
for cl in "quiet" "quiet splash" "splash=silent quiet" "splash=verbose quiet" "rhgb quiet"; do
  rm -f /tmp/ply.log
  timeout 5 plymouthd --no-daemon --debug-file=/tmp/ply.log --tty=/dev/null \
    --kernel-command-line="$cl" >/dev/null 2>&1 &
  sleep 1; plymouth show-splash >/dev/null 2>&1; sleep 1
  plymouth quit >/dev/null 2>&1; wait
  r=$(grep -oE '(no|using) default splash because .*' /tmp/ply.log 2>/dev/null | sort -u | tr '\n' ';')
  echo "   [$cl] -> ${r:-no matching debug line}"
done

echo "== (c) plymouth-dracut with the spinner theme"
plymouth-set-default-theme spinner
echo "   default theme: $(plymouth-set-default-theme)"
echo "-- spinner.plymouth:"; sed 's/^/   | /' /usr/share/plymouth/themes/spinner/spinner.plymouth
echo "-- plymouthd.defaults:"; sed 's/^/   | /' /usr/share/plymouth/plymouthd.defaults
kver=$(find /lib/modules -mindepth 1 -maxdepth 1 -printf "%f\n" | head -1)
dracut -q -f --kver "$kver" /tmp/initrd-ply.img >/dev/null 2>&1
dracut -q -f --kver "$kver" --omit plymouth /tmp/initrd-noply.img >/dev/null 2>&1
echo "-- initrd size: with plymouth $(stat -c %s /tmp/initrd-ply.img) B, without $(stat -c %s /tmp/initrd-noply.img) B"
echo "-- lsinitrd: plymouth, theme, font, label, renderer files (no console fonts):"
lsinitrd /tmp/initrd-ply.img 2>/dev/null | awk '{print $NF}' | grep -v consolefonts |
  grep -E 'plymouth|fonts|\.ttf|\.otf|label|renderers' | sort -u | sed 's/^/   /'
echo "-- files only in the plymouth initrd (count):"
diff <(lsinitrd /tmp/initrd-noply.img | awk '{print $NF}' | sort) \
     <(lsinitrd /tmp/initrd-ply.img | awk '{print $NF}' | sort) | grep -c '^>'
zypper -n -q in -y noto-sans-fonts >/dev/null 2>&1
echo "-- spinner theme, Noto Sans installed (fc-match sans-serif = $(fc-match sans-serif 2>/dev/null)):"
dracut -q -f --kver "$kver" /tmp/initrd-noto.img >/dev/null 2>&1
lsinitrd /tmp/initrd-noto.img 2>/dev/null | awk '{print $NF}' | grep -E '\.ttf|\.otf' | sort -u | sed 's/^/   /'
echo "-- copy of spinner as 'vtest' with Font=Noto Sans 12, TitleFont=Noto Sans Light 30:"
cp -a /usr/share/plymouth/themes/spinner /usr/share/plymouth/themes/vtest
mv /usr/share/plymouth/themes/vtest/spinner.plymouth /usr/share/plymouth/themes/vtest/vtest.plymouth
sed -i -e 's|^Font=.*|Font=Noto Sans 12|' -e 's|^TitleFont=.*|TitleFont=Noto Sans Light 30|' \
  -e 's|themes/spinner|themes/vtest|' /usr/share/plymouth/themes/vtest/vtest.plymouth
plymouth-set-default-theme vtest
dracut -q -f --kver "$kver" /tmp/initrd-vtest.img >/dev/null 2>&1
lsinitrd /tmp/initrd-vtest.img 2>/dev/null | awk '{print $NF}' |
  grep -E '\.ttf|\.otf|themes/vtest/vtest' | sort -u | sed 's/^/   /'
echo "-- vtest: Cantarell uninstallable? rpm -q --whatrequires cantarell-fonts:"
rpm -q --whatrequires cantarell-fonts | sed 's/^/   /'
