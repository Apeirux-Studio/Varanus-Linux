#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-branding's subpackages in a throwaway Tumbleweed container
# (openspec/changes/add-branding/tasks.md 3.5, design.md D1, D3, D4, D8).
# Run from the repo root after tools/local-build branding:
#   docker run --rm --security-opt label=disable -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/varanus-branding:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
# The image already sets solver.onlyRequires (no-recommends.conf), as Varanus does.
# Not checked here (no bootloader, no display): grub.cfg, the drawn splash (task 5.1, VM).
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
not() { ! "$@"; }
# shellcheck disable=SC2329  # called indirectly via check
installed() { rpm -q "$1" >/dev/null; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null 2>&1; }
# shellcheck disable=SC2329  # called indirectly via check
same() { test "$1" = "$2"; }
zin() { zypper -n -q --no-gpg-checks in -y "$@" >/dev/null 2>&1; }

R=/rpms/branding
CONF=/etc/default/grub
OURS=/boot/grub2/themes/varanus/theme.txt
TW=/boot/grub2/themes/openSUSE/theme.txt
MINE=/boot/grub2/themes/mine/theme.txt

zypper -n -q ref >/dev/null
# A container has no /etc/fstab, and regenerate-initrd-posttrans takes a system without one
# for a build chroot and skips dracut. With an empty one the scriptlets rebuild the initrd
# as on an installed system.
touch /etc/fstab
# The image has no awk (activate-theme needs it) and no diff. kernel-default-base: an
# initrd to look into; gtk3-tools: the icon cache trigger. grub2 and plymouth bring
# Tumbleweed's branding first, as on a Tumbleweed install (plymouth Requires a
# plymouth-branding).
zin gawk kernel-default-base dracut plymouth plymouth-dracut grub2 grub2-branding-openSUSE \
  grub2-branding-upstream gtk3-tools diffutils || { echo "FAIL: install the base"; exit 1; }
kver=$(ls /usr/lib/modules)
initrd=/boot/initrd-$kver
check "control: plymouth-branding-openSUSE came with plymouth" installed plymouth-branding-openSUSE
check "control: GRUB_THEME names Tumbleweed's theme" grep -qx "GRUB_THEME=\"\?$TW\"\?" "$CONF"
check "control: the kernel's initrd exists" test -f "$initrd"
cp "$CONF" /root/grub.tw

# The GRUB_THEME lines, and everything else in /etc/default/grub.
theme_lines() { grep -E '^[[:space:]]*#?[[:space:]]*GRUB_THEME=' "$CONF"; }
rest() { grep -Ev '^[[:space:]]*#?[[:space:]]*GRUB_THEME=' "$1"; }
rest /root/grub.tw > /root/grub.rest

echo "== Replacing Tumbleweed's branding unattended (Obsoletes, design.md D1)"
# From a repo, by name, as varanus-base's Requires brings them (task 4.1).
zypper -n -q ar -t plaindir "$R" varanus >/dev/null && zypper -n -q ref varanus >/dev/null 2>&1
plan=$(zypper -n --no-gpg-checks in -D plymouth-branding-varanus grub2-branding-varanus 2>&1)
check "zypper -n in: no problem to solve" not grep -q '^Problem' <<<"$plan"
r=$(sed -n '/going to be REMOVED/,/^$/p' <<<"$plan" | tail -n +2 | xargs)
check "zypper -n in: removes Tumbleweed's two branding packages ($r)" \
  same "$r" "grub2-branding-openSUSE plymouth-branding-openSUSE"
# The Obsoletes act only when something asks for ours: an update alone keeps Tumbleweed's.
plan=$(zypper -n --no-gpg-checks dup -D 2>&1)
check "zypper -n dup alone keeps Tumbleweed's branding" not grep -q 'branding-varanus' <<<"$plan"
zypper -n -q rr varanus >/dev/null

touch /root/marker
sleep 1
zin "$R"/plymouth-branding-varanus-*.noarch.rpm "$R"/grub2-branding-varanus-*.noarch.rpm \
  "$R"/varanus-wallpapers-*.noarch.rpm "$R"/varanus-logos-*.noarch.rpm ||
  { echo "FAIL: install varanus-branding's packages"; exit 1; }
echo "PASS: installed $(rpm -q plymouth-branding-varanus grub2-branding-varanus \
  varanus-wallpapers varanus-logos | tr '\n' ' ')"

echo "== Provides and conflicts (docs/research/branding.md, task 1.2)"
check "plymouth-branding-openSUSE replaced" not installed plymouth-branding-openSUSE
check "grub2-branding-openSUSE replaced" not installed grub2-branding-openSUSE
check "grub2-branding-upstream stays (not part of the scheme)" installed grub2-branding-upstream
check "only plymouth-branding-varanus provides plymouth-branding" \
  same "$(rpm -q --qf '%{NAME}\n' --whatprovides plymouth-branding)" plymouth-branding-varanus
check "only grub2-branding-varanus provides grub2-branding" \
  same "$(rpm -q --qf '%{NAME}\n' --whatprovides grub2-branding)" grub2-branding-varanus
# Dry runs: each other provider and ours can't both be installed. zypper asks which to keep;
# --force-resolution takes its first answer, removing ours.
removed() {
  zypper -n in -D --force-resolution "$1" 2>&1 | sed -n '/going to be REMOVED/,/^$/p' |
    tail -n +2 | xargs
}
for p in plymouth-branding-openSUSE plymouth-branding-upstream; do
  r=$(removed "$p")
  check "installing $p would remove plymouth-branding-varanus ($r)" same "$r" plymouth-branding-varanus
done
r=$(removed grub2-branding-openSUSE)
check "installing grub2-branding-openSUSE would remove grub2-branding-varanus ($r)" \
  same "$r" grub2-branding-varanus

echo "== Plymouth (design.md D3)"
check "plymouth-set-default-theme prints varanus" same "$(plymouth-set-default-theme)" varanus
check "%posttrans rebuilt the initrd" test "$initrd" -nt /root/marker
list=$(lsinitrd "$initrd" 2>/dev/null)
for f in varanus.plymouth watermark.png throbber-0001.png animation-0036.png entry.png \
         keymap-render.png; do
  check "initrd has the theme's $f" grep -q "usr/share/plymouth/themes/varanus/$f\$" <<<"$list"
done
check "initrd has the theme's font, NotoSans-Regular.ttf" grep -q 'NotoSans-Regular\.ttf$' <<<"$list"
check "initrd has no other theme's folder" \
  not grep -Eq 'usr/share/plymouth/themes/(openSUSE|spinner|bgrt)/' <<<"$list"
check "initrd's plymouthd.defaults names varanus" \
  grep -qx 'Theme=varanus' <<<"$(lsinitrd -f usr/share/plymouth/plymouthd.defaults "$initrd" 2>/dev/null)"

echo "== GRUB: replacing Tumbleweed's theme (design.md D4)"
check "GRUB_THEME names ours" same "$(theme_lines)" "GRUB_THEME=\"$OURS\""
check "the rest of $CONF is unchanged" same "$(rest "$CONF")" "$(cat /root/grub.rest)"
check "the theme is copied to /boot" quiet diff -r /usr/share/grub2/themes/varanus "${OURS%/*}"
check "Tumbleweed's theme folder is gone" not test -e "${TW%/*}"

echo "== Wallpapers and logos (design.md D5, task 3.4)"
check "wallpaper metadata names Varanus" grep -q '"Id": "Varanus"' /usr/share/wallpapers/Varanus/metadata.json
check "full logo installed" test -f /usr/share/varanus/logos/varanus-logo-full.png
check "the icon cache was updated (gtk3-tools' file trigger)" \
  test /usr/share/icons/hicolor/icon-theme.cache -nt /root/marker
for n in distributor-logo-varanus varanus-logo; do
  check "the icon cache lists $n" grep -qa "$n" /usr/share/icons/hicolor/icon-theme.cache
done

echo "== GRUB_THEME cases, after install and after update"
# set_case LINE: /etc/default/grub as Tumbleweed's, with LINE (empty: none) as its only
# GRUB_THEME line.
set_case() { { cat /root/grub.rest; [ -z "$1" ] || echo "$1"; } > "$CONF"; }
mkdir -p "${MINE%/*}" && echo '# the admin own theme' > "$MINE"
cases=(
  "missing||GRUB_THEME=\"$OURS\""
  "commented|#GRUB_THEME=$MINE|GRUB_THEME=\"$OURS\""
  "ours|GRUB_THEME=\"$OURS\"|GRUB_THEME=\"$OURS\""
  "Tumbleweed's|GRUB_THEME=$TW|GRUB_THEME=\"$OURS\""
  "admin's own|GRUB_THEME=$MINE|GRUB_THEME=$MINE"
)
for c in "${cases[@]}"; do
  IFS='|' read -r name line want <<<"$c"
  zypper -n -q rm grub2-branding-varanus >/dev/null 2>&1
  set_case "$line"
  zin "$R"/grub2-branding-varanus-*.noarch.rpm || { echo "FAIL: install ($name)"; fail=1; }
  check "install, $name: GRUB_THEME is ${want:-gone}" same "$(theme_lines)" "$want"
  check "install, $name: the rest is unchanged" same "$(rest "$CONF")" "$(cat /root/grub.rest)"
  check "install, $name: the theme is in /boot" test -f "$OURS"
  # An update: a reinstall runs the same scriptlets, %post with 2 and the old %preun with 1.
  set_case "$line"
  zypper -n -q --no-gpg-checks in -y -f "$R"/grub2-branding-varanus-*.noarch.rpm >/dev/null 2>&1 ||
    { echo "FAIL: update ($name)"; fail=1; }
  check "update, $name: GRUB_THEME is ${want:-gone}" same "$(theme_lines)" "$want"
  check "update, $name: the rest is unchanged" same "$(rest "$CONF")" "$(cat /root/grub.rest)"
  check "update, $name: the theme is in /boot" test -f "$OURS"
done
check "the admin's theme folder stays" test -f "$MINE"

echo "== GRUB: removal (boot-branding \"Removed branding\")"
set_case "GRUB_THEME=\"$OURS\""
zypper -n -q rm grub2-branding-varanus >/dev/null 2>&1 || { echo "FAIL: remove"; fail=1; }
check "remove: our theme folder in /boot is gone" not test -e "${OURS%/*}"
check "remove: the admin's theme folder stays" test -f "$MINE"
check "remove: our GRUB_THEME is gone" same "$(theme_lines)" ""
check "remove: the rest is unchanged" same "$(rest "$CONF")" "$(cat /root/grub.rest)"
zin "$R"/grub2-branding-varanus-*.noarch.rpm || { echo "FAIL: reinstall"; fail=1; }
set_case "GRUB_THEME=$MINE"
zypper -n -q rm grub2-branding-varanus >/dev/null 2>&1 || { echo "FAIL: remove"; fail=1; }
check "remove: the admin's GRUB_THEME stays" same "$(theme_lines)" "GRUB_THEME=$MINE"
check "remove, admin's theme: our folder in /boot is gone" not test -e "${OURS%/*}"
zin "$R"/grub2-branding-varanus-*.noarch.rpm || { echo "FAIL: reinstall"; fail=1; }

echo "== Plymouth: the admin's theme survives an update (boot-branding \"Own splash theme\")"
zin plymouth-theme-spinner || { echo "FAIL: install plymouth-theme-spinner"; fail=1; }
plymouth-set-default-theme -R spinner >/dev/null 2>&1 || { echo "FAIL: set spinner"; fail=1; }
check "control: plymouth-set-default-theme prints spinner" same "$(plymouth-set-default-theme)" spinner
touch /root/marker2
sleep 1
zypper -n -q --no-gpg-checks in -y -f "$R"/plymouth-branding-varanus-*.noarch.rpm >/dev/null 2>&1 ||
  { echo "FAIL: reinstall plymouth-branding-varanus"; fail=1; }
check "after the reinstall plymouth-set-default-theme prints spinner" \
  same "$(plymouth-set-default-theme)" spinner
check "the reinstall rebuilt the initrd" test "$initrd" -nt /root/marker2
list=$(lsinitrd "$initrd" 2>/dev/null)
check "the initrd has the spinner theme" grep -q 'usr/share/plymouth/themes/spinner/spinner.plymouth$' <<<"$list"
check "the initrd has no varanus theme" not grep -q 'usr/share/plymouth/themes/varanus/' <<<"$list"

for p in plymouth-branding-varanus grub2-branding-varanus varanus-wallpapers varanus-logos; do
  check "rpm -V $p clean" quiet rpm -V "$p"
done
exit $fail
