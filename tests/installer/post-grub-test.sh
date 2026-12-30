#!/bin/bash
# SPDX-License-Identifier: MIT
# The post script's GRUB menu helper (installer/grub-menu; openspec change add-flat-boot-menu,
# task 2.2), run on scratch roots that start from Tumbleweed's own /etc/default/grub
# (grub2-common), in a throwaway container. Cases:
#   agama     the file as Agama leaves it: GRUB_DEFAULT=saved, no submenu or recovery line
#   stock     Tumbleweed's file untouched: GRUB_DEFAULT=0 becomes saved
#   again     the helper run twice: each key once, the file unchanged by the second run
#   nonl      a last line without a newline: the first appended key doesn't join it
#   missing   no /etc/default/grub: exit 1, nothing created
# Each case also checks that every other line of the file is kept.
# Run from the repo root:
#   docker run --rm --security-opt label=disable -v "$PWD/installer:/i:ro" -v "$PWD/tests/installer:/t:ro" \
#     opensuse/tumbleweed bash /t/post-grub-test.sh
# shellcheck disable=SC2015  # `test && ok || bad`: ok only echoes, so bad runs only on a failed test
set -uo pipefail

helper=/i/grub-menu
pass=0 fail=0
ok() { echo "PASS: $*"; pass=$((pass + 1)); }
bad() { echo "FAIL: $*"; fail=$((fail + 1)); }
want=('GRUB_DEFAULT=saved' 'GRUB_DISABLE_SUBMENU=y' 'GRUB_CMDLINE_LINUX_RECOVERY="single nomodeset"')

zypper -n -q in --no-recommends grub2-common >/dev/null || { echo "grub2-common install failed"; exit 1; }
stock=/etc/default/grub
echo "== grub2-common $(rpm -q --qf '%{VERSION}-%{RELEASE}' grub2-common), $(grep -c . "$stock") lines; its GRUB_DEFAULT: $(grep '^GRUB_DEFAULT=' "$stock")"

# $1 case name, $2 root. Each wanted line exactly once, and every line of the file before
# the run (other than the three keys) still there.
check_file() {
  local name=$1 f=$2/etc/default/grub before=$3 l n
  for l in "${want[@]}"; do
    n=$(grep -cxF "$l" "$f")
    [ "$n" = 1 ] && ok "$name: $l once" || bad "$name: $l found $n times"
  done
  for l in GRUB_DEFAULT GRUB_DISABLE_SUBMENU GRUB_CMDLINE_LINUX_RECOVERY; do
    n=$(grep -c "^$l=" "$f")
    [ "$n" = 1 ] || bad "$name: $n active $l lines"
  done
  n=$(grep -vE '^(GRUB_DEFAULT|GRUB_DISABLE_SUBMENU|GRUB_CMDLINE_LINUX_RECOVERY)=' "$before" \
      | grep -cvxFf "$f")
  [ "$n" = 0 ] && ok "$name: other lines kept" || bad "$name: $n other lines lost"
}

new_root() { local r; r=$(mktemp -d); mkdir -p "$r/etc/default"; echo "$r"; }

echo "== agama"
r=$(new_root); sed 's/^GRUB_DEFAULT=.*/GRUB_DEFAULT=saved/' "$stock" > "$r/etc/default/grub"
cp "$r/etc/default/grub" "$r/before"
bash "$helper" "$r" && ok "agama: exit 0" || bad "agama: exit $?"
check_file agama "$r" "$r/before"

echo "== stock"
r=$(new_root); cp "$stock" "$r/etc/default/grub"; cp "$stock" "$r/before"
bash "$helper" "$r" && ok "stock: exit 0" || bad "stock: exit $?"
check_file stock "$r" "$r/before"
grep -qx 'GRUB_DEFAULT=0' "$r/etc/default/grub" && bad "stock: GRUB_DEFAULT=0 left" || ok "stock: GRUB_DEFAULT=0 replaced"

echo "== again"
r=$(new_root); cp "$stock" "$r/etc/default/grub"; cp "$stock" "$r/before"
bash "$helper" "$r" >/dev/null; cp "$r/etc/default/grub" "$r/first"
bash "$helper" "$r" && ok "again: exit 0" || bad "again: exit $?"
[ "$(md5sum < "$r/first")" = "$(md5sum < "$r/etc/default/grub")" ] && ok "again: second run changes nothing" || bad "again: second run changed the file"
check_file again "$r" "$r/before"

echo "== nonl"
r=$(new_root); printf 'GRUB_TIMEOUT=8' > "$r/etc/default/grub"; printf 'GRUB_TIMEOUT=8\n' > "$r/before"
bash "$helper" "$r" && ok "nonl: exit 0" || bad "nonl: exit $?"
grep -qx 'GRUB_TIMEOUT=8' "$r/etc/default/grub" && ok "nonl: last line kept whole" \
  || bad "nonl: last line joined: $(head -1 "$r/etc/default/grub")"
check_file nonl "$r" "$r/before"

echo "== missing"
r=$(mktemp -d)
bash "$helper" "$r" >/dev/null 2>&1; rc=$?
[ "$rc" = 1 ] && ok "missing: exit 1" || bad "missing: exit $rc"
[ -e "$r/etc/default/grub" ] && bad "missing: file created" || ok "missing: nothing created"

echo "pass: $pass fail: $fail"
[ "$fail" = 0 ]
