#!/bin/bash
# SPDX-License-Identifier: MIT
# The installer ISO's boot menu (openspec add-iso-branding, design.md D2): run our
# images/config-cdroot/fix_bootconfig.x86_64 on a scratch ISO tree, as Factory's xorriso
# wrapper does before the ISO is written, and check the grub.cfg it writes.
# Bash only, runs on the host (x86_64: the script names the arch from uname -m).
# Run: tests/images/fix-bootconfig-test.sh
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
# shellcheck disable=SC2016  # the $root in the patterns is GRUB's, matched literally
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
fails=0
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }

t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
mkdir -p "$t/boot/grub2"
# KIWI's .profile, as Factory's fix_bootconfig copies it into the tree.
echo "kiwi_profiles='Varanus_KDE'" > "$t/.profile"
if bash images/config-cdroot/fix_bootconfig.x86_64 "$t" > "$t.log" 2>&1; then
  ok "fix_bootconfig.x86_64 ran"
else
  bad "fix_bootconfig.x86_64 failed: $(tail -3 "$t.log")"
fi
rm -f "$t.log"
cfg=$t/boot/grub2/grub.cfg
has() { grep -qF -- "$1" "$cfg" 2>/dev/null; }

has 'set theme=($root)/boot/grub2/themes/varanus/theme.txt' \
  && ok "grub.cfg loads the varanus theme" || bad "no varanus theme line"
has 'if [ -f ($root)/boot/grub2/themes/varanus/theme.txt ];then' \
  && ok "the theme stays guarded by -f (plain menu if it's missing)" || bad "theme guard missing"
grep -q 'themes/\(openSUSE\|SLE\)/theme.txt' "$cfg" \
  && bad "grub.cfg still names Factory's theme" || ok "no openSUSE or SLE theme.txt"
[ "$(grep -c '^menuentry "Install Varanus KDE (x86_64)"' "$cfg")" = 1 ] \
  && ok 'entry "Install Varanus KDE (x86_64)"' || bad "install entry"
grep -q 'nomodeset 3' <<<"$(grep -A3 '^menuentry "Failsafe -- Install Varanus KDE (x86_64)"' "$cfg")" \
  && ok "Failsafe entry boots with nomodeset, runlevel 3" || bad "Failsafe entry"
grep -q ' quiet splash=silent ' <<<"$(grep -A3 '^menuentry "Install Varanus KDE (x86_64)"' "$cfg")" \
  && ok "default entry has quiet splash=silent (no text before the splash)" \
  || bad "default entry lacks quiet splash=silent"
[ "$(grep -c '/loader/linux .*\bquiet\b' "$cfg")" = 1 ] \
  && ok "only the default entry is quiet (Failsafe, Check Medium, Rescue keep their text)" \
  || bad "quiet is on more or fewer entries than the default one"
has 'hiddenentry "Text mode" --hotkey "t" {' && ok 'hidden "Text mode" entry on t' || bad "text mode entry"
has "Please press 't' to show the boot menu on this console" \
  && ok "EFI hint the VM tests wait for" || bad "press 't' hint missing"
[ "$(tail -1 "$cfg")" = "fi" ] && ok "grub.cfg is complete (ends with the firmware entry's fi)" || bad "grub.cfg truncated"

echo "fails: $fails"
exit "$fails"
