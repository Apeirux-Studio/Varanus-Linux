#!/bin/bash
# SPDX-License-Identifier: MIT
# OBS probe for the release flow (docs/decisions.md "Release flow", 2026-12-24): a build project
# releases into a frozen Testing project, which releases into Release. Throwaway projects
# home:johnny_swingdice:Varanus:RelProbe{,:Testing,:Release} with one package, varanus-cpu-check
# (scmsync from cpu-check/ on main). Checks:
#   1. `osc release` copies the build into Testing: same RPM bytes; is scmsync kept in the copy?
#      Does Testing schedule a build or sync of its own?
#   2. Frozen: a new build in the build project (a source change) leaves Testing's RPM unchanged.
#   3. Chained: a generic release token (no package; GitHub would hold it) releases Testing into
#      Release over /trigger/release. Release then has the bytes of the first build.
#   4. OBS:LimitReleaseSourceProject on Release refuses a release straight from the build project.
#   5. Signing: the published repomd.xml of Testing and Release is signed by the same key as :Core's,
#      the key varanus-repos pins. The RPMs keep their build signature (same bytes).
# OBS writes: creates the three projects, a token (deleted at exit), a rebuild, releases.
# Usage (repo root): tests/obs-probe/release/run.sh      PART=cleanup: delete the three projects.
#   PART=signing: on kept projects, reapply the Testing and Release metas and run step 5 only.
# Logs and RPMs: build-out/obs-probe-release/. Results: docs/research/release-flow.md
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 1
P=home:johnny_swingdice:Varanus:RelProbe
PKG=varanus-cpu-check
R=x86_64_v3
A=x86_64
D=build-out/obs-probe-release
DL=https://download.opensuse.org/repositories
API=https://api.opensuse.org
M=tests/obs-probe/release
OLD=9bee060b09e79213ab4e664860195abfbcf818c2
ok() { echo "  PASS $*"; }
bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
fails=0
o() { tools/tw osc "$@"; }

if [ "${PART:-}" = cleanup ]; then
  for p in "$P:Release" "$P:Testing" "$P"; do o rdelete -r -f "$p" -m "release probe done"; done
  exit 0
fi
mkdir -p "$D"

# succeeded: wait until the package's build result is succeeded (30 min).
succeeded() {
  local s i
  for i in $(seq 180); do
    s=$(o results -r "$R" -a "$A" "$1" "$PKG" 2>/dev/null | awk '{print $NF}' | tail -1)
    case "$s" in
      succeeded) return 0 ;;
      failed|unresolvable|broken) echo "  build state: $s"; return 1 ;;
    esac
    [ $((i % 6)) = 1 ] && echo "  ($1: ${s:-no result yet})"
    sleep 10
  done
  return 1
}
# rpms PRJ: the binary list's RPM lines (filename, size, mtime).
rpms() { o api "/build/$1/$R/$A/$PKG" 2>/dev/null | grep -o '<binary filename="[^"]*\.rpm"[^>]*>' | grep -v src.rpm; }
# rpmsum PRJ LABEL: fetch the noarch RPM into $D/LABEL, print its sha256.
rpmsum() {
  rm -rf "${D:?}/$2"; o getbinaries -q -d "$D/$2" "$1" "$PKG" "$R" "$A" >/dev/null 2>&1
  sha256sum "$D/$2"/"$PKG"-[0-9]*.noarch.rpm 2>/dev/null | cut -c1-64
}
# signer URL: key ID that signed a published repomd.xml (waits up to 30 min for publishing).
signer() {
  local i
  rm -f "$D/asc" "$D/xml"
  for i in $(seq 90); do
    if curl -sfL "$1/repodata/repomd.xml.asc" -o "$D/asc" && curl -sfL "$1/repodata/repomd.xml" -o "$D/xml"; then
      gpg --list-packets "$D/asc" 2>/dev/null | grep -o 'keyid [0-9A-F]*' | head -1 | cut -d' ' -f2
      return 0
    fi
    sleep 20
  done
}
repourl() { echo "$DL/${1//:/:\/}/$R"; }

if [ "${PART:-}" != signing ]; then
echo "== set up"
sed '/<releasetarget/d' $M/src.meta.xml > "$D/src-bare.meta.xml"
o meta prj -F "$D/src-bare.meta.xml" "$P" &&
  o meta prj -F $M/release.meta.xml "$P:Release" &&
  o meta prj -F $M/testing.meta.xml "$P:Testing" &&
  o meta prj -F $M/src.meta.xml "$P" &&
  o meta pkg -F $M/pkg.meta.xml "$P" "$PKG" || { echo "set up failed"; exit 1; }
succeeded "$P" && ok "build in $P succeeded" || { bad "build in $P"; exit 1; }
rpms "$P" | tee "$D/src1.list"
src1=$(rpmsum "$P" src1); echo "  build sha256 $src1"

echo "== 1. release $P -> Testing"
o release --no-delay "$P" "$PKG"
sleep 20
o ls "$P:Testing" | tee "$D/testing-ls.txt"
grep -qx "$PKG" "$D/testing-ls.txt" && ok "Testing has package $PKG" || bad "no $PKG in Testing"
o meta pkg "$P:Testing" "$PKG" | tee "$D/testing-pkg.meta.xml"
grep -q '<scmsync>' "$D/testing-pkg.meta.xml" && echo "  NOTE the copy keeps scmsync" || echo "  NOTE the copy has no scmsync"
o ls "$P:Testing" "$PKG" | tee "$D/testing-files.txt"
o results "$P:Testing" 2>&1 | tee "$D/testing-results.txt"
rpms "$P:Testing" | tee "$D/testing1.list"
t1=$(rpmsum "$P:Testing" testing1)
[ -n "$t1" ] && [ "$t1" = "$src1" ] && ok "Testing's RPM is the build's RPM" || bad "Testing sha256 '$t1' vs build '$src1'"

echo "== 2. frozen: new build in $P"
# `osc rebuild` is no use here: build-compare finds the result identical, the job ends
# "unchanged" and OBS keeps the old RPM (seen 2026-12-24). A source change makes a real new
# build: scmsync to 9bee060, the first cpu-check commit, whose LICENSE differs from main's.
sed "s|#main<|#$OLD<|" $M/pkg.meta.xml > "$D/pkg-old.meta.xml"
o meta pkg -F "$D/pkg-old.meta.xml" "$P" "$PKG" || bad "scmsync to $OLD"
for i in $(seq 180); do
  sleep 10
  now=$(rpms "$P"); [ -n "$now" ] && [ "$now" != "$(cat "$D/src1.list")" ] && break
  [ $((i % 6)) = 1 ] && echo "  (waiting for the new build)"
done
succeeded "$P" || bad "new build in $P"
rpms "$P" | tee "$D/src2.list"
src2=$(rpmsum "$P" src2); echo "  new build sha256 $src2"
[ "$src2" != "$src1" ] && ok "the new build made a new RPM" || bad "new RPM is unchanged; frozen check proves nothing"
sleep 60
t2=$(rpmsum "$P:Testing" testing2)
[ "$t2" = "$src1" ] && ok "Testing still has the first build after the rebuild" || bad "Testing changed: '$t2'"

echo "== 3. chained release Testing -> Release with a generic release token"
tokxml=$(o token --create --operation release 2>&1)
tokid=$(sed -n 's/.*<data name="id">\([0-9]*\)<.*/\1/p' <<<"$tokxml")
tok=$(sed -n 's/.*<data name="token">\([^<]*\)<.*/\1/p' <<<"$tokxml")
unset tokxml
if [ -z "$tok" ] || [ -z "$tokid" ]; then bad "token not created"; else
  trap 'o token --delete "$tokid" >/dev/null 2>&1' EXIT
  curl -s -X POST -H "Authorization: Token $tok" \
    "$API/trigger/release?project=$P:Testing&package=$PKG" | tee "$D/trigger.xml"; echo
  grep -q 'code="ok"' "$D/trigger.xml" && ok "trigger/release answered ok" || bad "trigger/release"
  # a package-less call: is the package required?
  curl -s -X POST -H "Authorization: Token $tok" "$API/trigger/release?project=$P:Testing" | tee "$D/trigger-nopkg.xml"; echo
fi
unset tok
sleep 20
o ls "$P:Release" | tee "$D/release-ls.txt"
rpms "$P:Release" | tee "$D/release1.list"
r1=$(rpmsum "$P:Release" release1)
[ -n "$r1" ] && [ "$r1" = "$src1" ] && ok "Release has the first build's RPM" || bad "Release sha256 '$r1' vs '$src1'"

echo "== 4. OBS:LimitReleaseSourceProject on Release"
if o meta attribute "$P:Release" -a OBS:LimitReleaseSourceProject -s "$P:Testing" --create 2>&1 | tee "$D/attr.txt"; then
  out=$(o release --no-delay --target-project "$P:Release" --target-repository "$R" -r "$R" "$P" "$PKG" 2>&1)
  echo "$out" | tee "$D/limit-direct.txt"
  grep -qi 'LimitReleaseSourceProject\|not listed' <<<"$out" && ok "direct release from $P refused" || bad "direct release not refused"
  r2=$(rpmsum "$P:Release" release2)
  [ "$r2" = "$src1" ] && ok "Release unchanged" || bad "Release changed: '$r2'"
  o release --no-delay "$P:Testing" "$PKG" 2>&1 | tee "$D/limit-testing.txt"
  grep -qi 'error\|not listed' "$D/limit-testing.txt" && bad "release from Testing refused" || ok "release from Testing still allowed"
else
  bad "could not set OBS:LimitReleaseSourceProject"
fi

fi
if [ "${PART:-}" = signing ]; then
  o meta prj -F $M/release.meta.xml "$P:Release" && o meta prj -F $M/testing.meta.xml "$P:Testing" || exit 1
  rpmsum "$P:Release" release1 >/dev/null
fi

echo "== 5. signing"
for p in home:johnny_swingdice:Varanus:Core "$P:Testing" "$P:Release"; do
  k=$(signer "$(repourl "$p")"); echo "  $p repomd signed by ${k:-?}"; eval "key_${p##*:}=\$k"
  [ "$p" != home:johnny_swingdice:Varanus:Core ] && grep -o '<revision>[^<]*' "$D/xml" | head -1
done
# shellcheck disable=SC2154  # set by the eval above
{ [ -n "$key_Core" ] && [ "$key_Testing" = "$key_Core" ] && [ "$key_Release" = "$key_Core" ]; } &&
  ok "Testing and Release are signed with :Core's key" || bad "keys: Core $key_Core Testing $key_Testing Release $key_Release"
tools/tw rpm -qp --qf '%{NEVRA} %{RSAHEADER:pgpsig}\n' "$D/release1/$PKG"-[0-9]*.noarch.rpm

echo "== $fails failure(s). Projects kept; delete with PART=cleanup $0"
[ "$fails" = 0 ]
