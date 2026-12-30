#!/bin/bash
# SPDX-License-Identifier: MIT
# Post script step 4c (openspec/changes/archive/2026-12-24-add-release-package design.md D7,
# task 5.2; one repo since openspec/changes/archive/2026-12-26-add-release-flow D7, task 4.3): the plain Varanus
# repo files Agama writes from the profile go once the varanus service is in the target.
# The whole post script runs against scratch targets at /mnt in a throwaway container, with a
# stub agama (`config show` gives a picked time zone, so step 1b writes no marker); the other
# steps find no target system and only log failures. Cases, each on a fresh /mnt:
#   service    the service file, its repo file varanus:release (service=varanus), the plain
#              varanus-release and the three older plain files (varanus-core, -gaming, -kernel),
#              one .rpmsave copy (varanus-repos' %post), a Tumbleweed repo, caches: the plain
#              files, the copy and their caches go; the service's file, Tumbleweed's and the
#              service's cache stay, and so do other repos named like ours: varanus-local and
#              mirror-varanus-release (as tests/installer/agama-vm-test.sh MIRROR=1 LOCAL_RPMS writes)
#   noservice  plain files, no service file: all kept, the log says why
#   none       the service and its files only: nothing removed, nothing else changed
# Each case also checks that step 4c logs before step 6 (whose zypper would see both copies).
# Run from the repo root after tools/local-build installer:
#   docker run --rm --security-opt label=disable -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/installer:/t:ro" \
#     opensuse/tumbleweed bash /t/post-repos-test.sh
# shellcheck disable=SC2015  # `test && ok || bad`: ok only echoes, so bad runs only on a failed test
set -uo pipefail

post=/usr/libexec/varanus-installer/varanus-post.sh
log=/var/log/varanus-post.log
rd=/mnt/etc/zypp/repos.d
cache=/mnt/var/cache/zypp
pass=0 fail=0
ok() { echo "PASS: $*"; pass=$((pass + 1)); }
bad() { echo "FAIL: $*"; fail=$((fail + 1)); }

zypper -n -q in --no-recommends jq util-linux findutils >/dev/null && command -v find >/dev/null || { echo "FAIL: tools"; exit 1; }
rpm -i --nodeps /rpms/installer/varanus-installer-*.noarch.rpm || { echo "FAIL: install"; exit 1; }
mkdir -p /usr/local/bin
cat >/usr/local/bin/agama <<'EOF'
#!/bin/bash
case "$1 $2" in
  "config show") echo '{"l10n":{"timezone":"Europe/Berlin"}}' ;;
  *) exit 1 ;;
esac
EOF
chmod 0755 /usr/local/bin/agama
export PATH=/usr/local/bin:$PATH

# A plain file as Agama writes it from the profile, and a service repo file as zypper writes
# it (seen 2026-12-24: the service's files end with service=varanus).
plain() { printf '[%s]\nname=%s\nenabled=1\nautorefresh=1\nbaseurl=https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/X/x86_64_v3/\ngpgcheck=1\n' "$1" "$1" >"$rd/$1.repo"; }
# shellcheck disable=SC2016  # a literal ${varanus_repo_dir}, as zypper keeps it
svc() { printf '# Repository %s is maintained by the varanus service.\n[%s]\nname=%s\nenabled=1\nautorefresh=1\nbaseurl=https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/X/${varanus_repo_dir}/\nservice=varanus\n' "$1" "$1" "$1" >"$rd/$1.repo"; }
fresh() {
  find /mnt -mindepth 1 -delete; rm -f "$log"
  mkdir -p "$rd" /mnt/etc/zypp/services.d
  printf '[repo-oss]\nname=Tumbleweed OSS\nenabled=1\nbaseurl=http://download.opensuse.org/tumbleweed/repo/oss/\n' >"$rd/repo-oss.repo"
}
with_service() {
  printf '[varanus]\nname=varanus\nenabled=1\nautorefresh=1\nurl=dir:/usr/share/zypp/local/service/varanus\ntype=ris\n' \
    >/mnt/etc/zypp/services.d/varanus.service
  svc varanus:release; mkdir -p "$cache/raw/varanus:release"
}
plains="varanus-release varanus-core varanus-gaming varanus-kernel"
with_plain() {
  for a in $plains; do
    plain "$a"
    mkdir -p "$cache/raw/$a" "$cache/solv/$a" "$cache/packages/$a"
  done
}
files() { (cd "$rd" && printf '%s\n' * | sort | tr '\n' ' '); }
run() { bash "$post"; grep -E '^(-- repos|RESULT plain)' "$log" | sed 's/^/   log: /'; }
# 4c's RESULT line before step 6's first line.
order() {
  local a b
  a=$(grep -n '^RESULT plain varanus repo files' "$log" | cut -d: -f1)
  b=$(grep -nE '^(-- |RESULT )vendor ' "$log" | head -1 | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ] && ok "$1: step 4c before step 6" || bad "$1: step 4c line $a, step 6 line $b"
}

echo "== service"
fresh; with_service; with_plain
mv "$rd/varanus-gaming.repo" "$rd/varanus-gaming.repo.rpmsave"
plain varanus-local; plain mirror-varanus-release; mkdir -p "$cache/raw/varanus-local"
run
want="mirror-varanus-release.repo repo-oss.repo varanus-local.repo varanus:release.repo "
[ "$(files)" = "$want" ] && ok "service: only the plain Varanus files gone; varanus-local, mirror-varanus-release kept" || bad "service: files: $(files)"
[ -d "$cache/raw/varanus-local" ] && ok "service: varanus-local's cache kept" || bad "service: varanus-local's cache removed"
grep -qx 'RESULT plain varanus repo files removed: 4; service repos: 1' "$log" \
  && ok "service: log counts 4 removed, 1 service repo" || bad "service: $(grep '^RESULT plain' "$log")"
left=$(for a in $plains; do for c in raw solv packages; do [ -e "$cache/$c/$a" ] && echo "$c/$a"; done; done)
[ -z "$left" ] && ok "service: plain repos' caches removed" || bad "service: caches left: $left"
[ -d "$cache/raw/varanus:release" ] && ok "service: service repo's cache kept" || bad "service: service cache removed"
grep -qx 'service=varanus' "$rd/varanus:release.repo" && ok "service: service repo file unchanged" || bad "service: service repo file changed"
order service

echo "== noservice"
fresh; with_plain
run
want="repo-oss.repo varanus-core.repo varanus-gaming.repo varanus-kernel.repo varanus-release.repo "
[ "$(files)" = "$want" ] && ok "noservice: plain files kept" || bad "noservice: files: $(files)"
grep -qx 'RESULT plain varanus repo files kept: no varanus service in the target' "$log" \
  && ok "noservice: log says why" || bad "noservice: $(grep '^RESULT plain' "$log")"
[ -d "$cache/raw/varanus-core" ] && ok "noservice: caches kept" || bad "noservice: cache removed"
order noservice

echo "== none"
fresh; with_service
before=$(cd /mnt && find . | sort | md5sum)
run
[ "$(cd /mnt && find . | sort | md5sum)" = "$before" ] && ok "none: target unchanged" || bad "none: target changed"
grep -qx 'RESULT plain varanus repo files removed: 0; service repos: 1' "$log" \
  && ok "none: log counts 0 removed" || bad "none: $(grep '^RESULT plain' "$log")"
order none

echo "pass: $pass fail: $fail"
[ "$fail" = 0 ]
