#!/bin/bash
# SPDX-License-Identifier: MIT
# Post script step 6 (openspec/changes/archive/2026-12-17-add-brave design.md D1, D3, D9, D10;
# openspec/changes/archive/2026-12-27-add-heroic design.md D1) run for real,
# against a small Tumbleweed target at /mnt, in a throwaway container. Agama is a stub
# (`config show` gives {}, `questions ask` saves the question), so steps 1 to 5 only log
# failures. Eight modes, each on a fresh copy of the target:
#   picked       patterns-varanus-brave installed by zypper's solver, with Brave's Tumbleweed
#                dependencies (retry-vendor-install design D3), which stay auto-installed and
#                not unneeded once the pattern goes: Brave installed from Brave's repo, the repo
#                file as Brave's own `zypper addrepo` writes it, keys in rpm, no pattern left,
#                nothing left running in the target, no notice; then on that target Brave's
#                own two commands find the repo and Brave already there, and an older Brave
#                is brought back up to the newest by `zypper dup`;
#   unpicked     no pattern, a Brave repo file and keys planted: both removed;
#   unreachable  picked, Brave's server refused (/etc/hosts): the install goes on, repo and
#                keys kept, no Brave, the notice names the command, no pattern left;
#   shortfault   picked, Brave's server refused for the first try only: Brave installed on
#                the second (retry-vendor-install design D2), no notice;
#   wrongkey     picked, with the vendor folder's keys swapped for a new key that isn't
#                Brave's (as if Brave signed with a key Varanus doesn't pin): no Brave, no
#                Brave key trusted, the notice names the command;
#   twfail       picked, the target's Tumbleweed repo fails to refresh (a fake MirrorCache whose
#                mirror lacks a file) and Brave's Tumbleweed packages already in the target:
#                Brave installed on the first try from Brave's repo alone (retry-vendor-install
#                design D3);
#   twfail-unreachable  the same with Brave's server refused: 3 tries, the cached mirror
#                lists removed before tries 2 and 3 (design D2), the notice;
#   heroic       patterns-varanus-heroic installed by zypper's solver (as Agama installs a
#                checked pattern: heroic-games-launcher arrives as a dependency, auto-installed):
#                Heroic kept, as installed by the user, not unneeded, no pattern left.
# Run from the repo root after tools/local-build installer and tools/local-build patterns:
#   docker run --rm --security-opt label=disable --privileged -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/installer:/t:ro" \
#     opensuse/tumbleweed bash /t/vendor-post-test.sh
# MIRROR (default https://ftp.fau.de/opensuse) is the target's Tumbleweed mirror.
set -uo pipefail

MIRROR=${MIRROR:-https://ftp.fau.de/opensuse}
BRAVE_HOST=brave-browser-rpm-release.s3.brave.com
post=/usr/libexec/varanus-installer/varanus-post.sh
log=/var/log/varanus-post.log
q=/tmp/agama-question.json
pass=0 fail=0
ok() { echo "PASS: $*"; pass=$((pass + 1)); }
bad() { echo "FAIL: $*"; fail=$((fail + 1)); }
check() { local name=$1; shift; if "$@" >/dev/null 2>&1; then ok "$name"; else bad "$name"; fi; }
has() { grep -qF -- "$1" "$log"; }

echo "== live system: tools the post script uses, varanus-installer without agama"
zypper -n -q in --no-recommends jq gawk grep coreutils util-linux shadow rpm gpg2 >/dev/null
rpm -i --nodeps /rpms/installer/varanus-installer-*.noarch.rpm
mkdir -p /usr/local/bin
cat >/usr/local/bin/agama <<'EOF'
#!/bin/bash
case "$1 $2" in
  "config show") echo '{}' ;;
  "questions ask") cat >/tmp/agama-question.json ;;
  *) exit 1 ;;
esac
EOF
chmod 0755 /usr/local/bin/agama
export PATH=/usr/local/bin:$PATH

echo "== base target: rpm and a shell from $MIRROR"
base=/base
mkdir -p "$base"
rpm --root "$base" --import /usr/lib/rpm/gnupg/keys/gpg-pubkey-*.asc
zypper --root "$base" -n -q addrepo "$MIRROR/tumbleweed/repo/oss/" repo-oss >/dev/null
zypper --root "$base" -n -q --gpg-auto-import-keys install --no-recommends \
  bash coreutils rpm grep gawk >/dev/null || { echo "FAIL: base target"; exit 1; }
echo "   $(rpm --root "$base" -qa | wc -l) packages"

# fresh_target: /mnt as a copy of the base target.
# The post script's target is /mnt, as in Agama; this container's /mnt is empty.
tgt=/mnt
fresh_target() { rm -rf "${tgt:?}"; cp -a "$base" "$tgt"; rm -f "$q" "$log"; }
# pattern: install patterns-varanus-brave with zypper's solver, as Agama installs a checked
# pattern: the Tumbleweed packages it requires (retry-vendor-install design D3) arrive as
# dependencies, auto-installed.
brave_deps=(ca-certificates liberation-fonts wget xdg-utils)
pattern() {
  zypper --root /mnt -n -q addrepo -t plaindir /rpms/patterns varanus-patterns >/dev/null
  zypper --root /mnt -n -q --no-gpg-checks install --no-recommends patterns-varanus-brave \
    >/dev/null 2>&1 || echo "   pattern install FAIL"
  zypper --root /mnt -n -q removerepo varanus-patterns >/dev/null
}
unneeded() {
  zypper --root /mnt -n packages --unneeded 2>/dev/null |
    awk -F'|' 'NR > 2 {gsub(/ /, "", $3); if ($3 != "") print $3}' >/tmp/unneeded.txt
  echo "   unneeded: $(wc -l </tmp/unneeded.txt) packages: $(tr '\n' ' ' </tmp/unneeded.txt | cut -c1-200)"
}
run_post() { bash "$post"; echo "   post script log:"; grep -E '^(RESULT vendor|RESULT processes|RESULT varanus|-- vendor|-- patterns)' "$log" | sed 's/^/     /'; }
in_rpm() { grep -qix "$1" <<<"$(chroot /mnt rpm -q gpg-pubkey --qf '%{VERSION}\n')"; }
repo=/mnt/etc/zypp/repos.d/brave-browser.repo
# What Brave's own `zypper addrepo https://.../brave-browser.repo` writes (seen 2026-12-17).
want_repo="[brave-browser]
name=Brave Browser
enabled=1
autorefresh=1
baseurl=https://$BRAVE_HOST/\$basearch
gpgcheck=1
gpgkey=https://$BRAVE_HOST/brave-core.asc"
target_clean() {
  [ -z "$(for p in /proc/[0-9]*; do [ "$(readlink "$p/root" 2>/dev/null)" = /mnt ] && echo "$p"; done)" ] &&
    ! mountpoint -q /mnt/proc && ! mountpoint -q /mnt/dev && ! mountpoint -q /mnt/sys
}

echo "== mode picked"
fresh_target
pattern
check "picked: Brave's Tumbleweed dependencies arrived with the pattern" \
  chroot /mnt rpm -q "${brave_deps[@]}"
run_post
check "picked: post log names the vendor marker" has "-- patterns: vendor markers: patterns-varanus-brave"
for d in "${brave_deps[@]}"; do
  check "picked: $d still auto-installed" grep -qx "$d" /mnt/var/lib/zypp/AutoInstalled
done
unneeded
for d in "${brave_deps[@]}"; do
  check "picked: $d not unneeded (brave-browser requires it)" sh -c "! grep -qx $d /tmp/unneeded.txt"
done
check "picked: post log says Brave installed" has "RESULT vendor brave-browser installed on try 1 of 3: brave-browser"
check "picked: brave-browser installed in the target" chroot /mnt rpm -q brave-browser
check "picked: repo file as Brave's own addrepo writes it" test "$(cat "$repo")" = "$want_repo"
check "picked: Brave's signing key (...20038257) in rpm" in_rpm 20038257
check "picked: no patterns-varanus package left" sh -c '! chroot /mnt rpm -qa | grep -q "^patterns-varanus"'
check "picked: brave-browser not marked auto-installed" sh -c '! grep -qx brave-browser /mnt/var/lib/zypp/AutoInstalled'
check "picked: nothing running in the target, nothing mounted" target_clean
check "picked: no notice asked" test ! -e "$q"
check "picked: zypper refresh of Brave's repo in the target, no key prompt" \
  zypper --root /mnt -n refresh brave-browser

# Spec web-browser "Brave's own instructions": Brave's two openSUSE commands, run again.
echo "   Brave's own commands on the installed target"
out=$(zypper --root /mnt -n addrepo "https://$BRAVE_HOST/brave-browser.repo" 2>&1); rc=$?
echo "     addrepo: exit $rc: $(grep -i 'exists' <<<"$out")"
check "picked: Brave's addrepo fails (exit $rc)" test "$rc" -ne 0
check "picked: and says the repo already exists" grep -qi 'already exists' <<<"$out"
check "picked: and leaves the repo file as it was" test "$(cat "$repo")" = "$want_repo"
out=$(zypper --root /mnt -n install --no-recommends brave-browser 2>&1); rc=$?
echo "     install: exit $rc: $(grep -i 'already' <<<"$out")"
check "picked: Brave's install exits 0 (exit $rc)" test "$rc" -eq 0
check "picked: and says brave-browser is already installed" grep -qi 'already installed' <<<"$out"

# Spec web-browser "New Brave release": stand in an older Brave from Brave's repo for the
# installed one, then update the way Tumbleweed does.
newest=$(chroot /mnt rpm -q --qf '%{VERSION}-%{RELEASE}' brave-browser)
older=$(zypper --root /mnt -n -x search -s --match-exact brave-browser 2>/dev/null |
  grep -oP 'edition="\K[^"]+' | sort -uV | grep -vxF "$newest" | tail -1)
echo "   update from an older Brave: $older -> $newest"
zypper --root /mnt -n -q install --oldpackage --no-recommends "brave-browser-$older" >/dev/null 2>&1
check "picked: older Brave $older installed" test "$(chroot /mnt rpm -q --qf '%{VERSION}-%{RELEASE}' brave-browser)" = "$older"
zypper --root /mnt -n -q dup --no-recommends >/dev/null 2>&1; rc=$?
check "picked: zypper dup exits 0 (exit $rc)" test "$rc" -eq 0
check "picked: and brings Brave $newest from Brave's repo" \
  test "$(chroot /mnt rpm -q --qf '%{VERSION}-%{RELEASE}' brave-browser)" = "$newest"
check "picked: target clean after the updates" target_clean

echo "== mode unpicked (a Brave repo and keys planted)"
fresh_target
cp /usr/share/varanus-installer/vendor-repos/brave-browser/brave-browser.repo "$repo"
rpm --root /mnt --import /usr/share/varanus-installer/vendor-repos/brave-browser/keys/*
run_post
check "unpicked: post log says 4 found and removed" has "RESULT vendor brave-browser not picked: repo files and keys found and removed: 4"
check "unpicked: no Brave repo file" test ! -e "$repo"
check "unpicked: no Brave key in rpm" sh -c "! chroot /mnt rpm -q gpg-pubkey --qf '%{VERSION}\n' | grep -Eqix '20038257|6a73cd96|e4b0dca0'"
check "unpicked: no brave-browser" sh -c '! chroot /mnt rpm -q brave-browser'
check "unpicked: nothing running in the target, nothing mounted" target_clean

echo "== mode unreachable (Brave's server refused)"
fresh_target
pattern
cp /etc/hosts /tmp/hosts.orig
echo "127.0.0.1 $BRAVE_HOST" >>/etc/hosts
run_post
cat /tmp/hosts.orig >/etc/hosts
check "unreachable: post log says install failed after 3 tries, repo and keys kept" has "RESULT vendor brave-browser install FAIL after 3 tries: repo and keys kept"
check "unreachable: no brave-browser" sh -c '! chroot /mnt rpm -q brave-browser'
check "unreachable: repo file kept, as Brave's own addrepo writes it" test "$(cat "$repo")" = "$want_repo"
check "unreachable: Brave's signing key kept" in_rpm 20038257
check "unreachable: notice asked" has "RESULT vendor notice asked"
sleep 1
check "unreachable: notice names the command" grep -qF 'sudo zypper install brave-browser' "$q"
check "unreachable: notice class varanusVendorNotice" grep -qF '"varanusVendorNotice"' "$q"
check "unreachable: no patterns-varanus package left" sh -c '! chroot /mnt rpm -qa | grep -q "^patterns-varanus"'
check "unreachable: nothing running in the target, nothing mounted" target_clean

# Spec vendor-repos "Short fault on the first try" (retry-vendor-install design D2): Brave's
# server is refused until the first try has ended, then reachable again for the second.
echo "== mode shortfault (Brave's server refused for the first try only)"
fresh_target
pattern
echo "127.0.0.1 $BRAVE_HOST" >>/etc/hosts
(for _ in $(seq 900); do
  grep -qF -- '-- vendor brave-browser: zypper exit' "$log" 2>/dev/null && break
  sleep 1
done
cat /tmp/hosts.orig >/etc/hosts) &
run_post
wait
cat /tmp/hosts.orig >/etc/hosts
check "shortfault: post log says Brave installed on try 2" has "RESULT vendor brave-browser installed on try 2 of 3: brave-browser"
check "shortfault: brave-browser installed in the target" chroot /mnt rpm -q brave-browser
check "shortfault: no notice asked" test ! -e "$q"
check "shortfault: nothing running in the target, nothing mounted" target_clean

# Spec vendor-repos "Repo signed by an unknown key": the pins (package %check) keep keys/ and
# fingerprints equal, so a key Brave adds later is in neither; a new key stands in for keys/.
echo "== mode wrongkey (keys/ holds a key that isn't Brave's)"
fresh_target
pattern
vk=/usr/share/varanus-installer/vendor-repos/brave-browser/keys
export GNUPGHOME=/tmp/gnupg-wrongkey
mkdir -m 0700 "$GNUPGHOME"
gpg -q --batch --passphrase '' --quick-gen-key 'Not Brave <not-brave@example.invalid>' ed25519 sign never 2>/dev/null
mv "$vk" /tmp/brave-keys && mkdir "$vk"
gpg -q --batch --armor --export not-brave@example.invalid >"$vk/not-brave.asc"
run_post
rm -rf "$vk" && mv /tmp/brave-keys "$vk"
echo "   zypper on Brave's repo:"; grep -iE 'signature|unknown.*key|gpg' "$log" | head -5 | sed 's/^/     /'
check "wrongkey: post log says the key was imported" has "-- vendor brave-browser: keys imported"
check "wrongkey: zypper failed" sh -c "grep -E -- '-- vendor brave-browser: zypper exit [1-9]' $log"
check "wrongkey: post log says install failed after 3 tries, repo and keys kept" has "RESULT vendor brave-browser install FAIL after 3 tries: repo and keys kept"
check "wrongkey: no brave-browser" sh -c '! chroot /mnt rpm -q brave-browser'
check "wrongkey: no Brave key trusted" sh -c "! chroot /mnt rpm -q gpg-pubkey --qf '%{VERSION}\n' | grep -Eqix '20038257|6a73cd96|e4b0dca0'"
sleep 1
check "wrongkey: notice names the command" grep -qF 'sudo zypper install brave-browser' "$q"
check "wrongkey: no patterns-varanus package left" sh -c '! chroot /mnt rpm -qa | grep -q "^patterns-varanus"'
check "wrongkey: nothing running in the target, nothing mounted" target_clean

# Spec vendor-repos "A Tumbleweed repo fails to refresh", "Vendor server down"
# (retry-vendor-install design D2, D3): the target's Tumbleweed repo can't be refreshed when step 6a runs, as on
# 2026-12-26 when a mirror lacked a file repomd.xml named. Stand-in from task 1.1
# (vendor-fallback-mirror.py): download.opensuse.org is mapped to 127.0.0.1, a fake
# MirrorCache sends every file to its one mirror, which lacks the appdata-icons file, and the
# target's repo-oss is a small repo there. The target already holds what Agama's install gives
# it: the marker's Tumbleweed packages (D3) and Brave's libraries (a Plasma system has them;
# here the packages a dry run of brave-browser adds, from the real repo-oss beforehand).
echo "== Tumbleweed stand-in that fails to refresh (fake MirrorCache, lagging mirror)"
zypper -n -q in --no-recommends rpm-build createrepo_c python3 curl >/dev/null
rb=/tmp/rb
mkdir -p "$rb/SPECS"
cat >"$rb/SPECS/fake-a.spec" <<'EOF'
Name: fake-a
Version: 1
Release: 1
Summary: test payload
License: MIT
BuildArch: noarch
%description
payload
%install
mkdir -p %{buildroot}/usr/share/fake
echo a > %{buildroot}/usr/share/fake/a
%files
/usr/share/fake/a
EOF
rpmbuild -bb --quiet --define "_topdir $rb" "$rb/SPECS/fake-a.spec" >/dev/null 2>&1 || bad "fake-a build"
mkdir -p /srv/snap2/repo
cp "$rb"/RPMS/noarch/fake-a-*.rpm /srv/snap2/repo/
createrepo_c -q /srv/snap2/repo >/dev/null
mkdir -p /tmp/icons/64x64 && echo icon >/tmp/icons/64x64/fake-a.png
tar -C /tmp/icons -czf /tmp/appdata-icons.tar.gz .
modifyrepo_c --mdtype=appdata-icons /tmp/appdata-icons.tar.gz /srv/snap2/repo/repodata >/dev/null
for pool in pool-good pool-lag; do
  mkdir -p "/srv/$pool/repo"
  cp -R /srv/snap2/repo/. "/srv/$pool/repo/"
done
rm -f /srv/pool-lag/repo/repodata/*appdata-icons*
st=/tmp/state
mkdir -p "$st"
echo snap2 >"$st/snap"; echo 8001 >"$st/redirect"; echo 8001 >"$st/mirrors"
: >/tmp/req.log
python3 -I /t/vendor-fallback-mirror.py "$st" /tmp/req.log &
srv=$!
trap 'kill $srv 2>/dev/null' EXIT

echo "   twfail base: the pattern and Brave's libraries from the real repo-oss"
fresh_target
pattern
zypper --root /mnt -n -q addrepo "https://$BRAVE_HOST/x86_64/" brave-tmp >/dev/null
# --no-gpg-checks: the dry run must not import Brave's key into the target's rpm database.
mapfile -t closure < <(zypper --root /mnt -n -x --no-gpg-checks install --dry-run --no-recommends \
  brave-browser 2>/dev/null | sed -n '/<to-install/,/<\/to-install>/p' |
  grep -oP '<solvable [^>]*name="\K[^"]+' | grep -vxE 'brave-browser|brave-keyring' | sort -u)
zypper --root /mnt -n -q removerepo brave-tmp >/dev/null
echo "   Brave's libraries: ${#closure[@]} packages"
zypper --root /mnt -n -q install --no-recommends "${closure[@]}" >/dev/null 2>&1
check "twfail base: Brave's ${#closure[@]} Tumbleweed packages installed" test "${#closure[@]}" -gt 0 -a \
  "$(chroot /mnt rpm -q "${closure[@]}" 2>/dev/null | grep -c 'is not installed')" -eq 0
check "twfail base: no Brave key in rpm" sh -c "! chroot /mnt rpm -q gpg-pubkey --qf '%{VERSION}\n' | grep -Eqix '20038257|6a73cd96|e4b0dca0'"
rm -f /mnt/etc/zypp/repos.d/repo-oss.repo
rm -rf /mnt/var/cache/zypp/raw/repo-oss /mnt/var/cache/zypp/solv/repo-oss /mnt/var/cache/zypp/packages/repo-oss
cat >/mnt/etc/zypp/repos.d/repo-oss.repo <<'EOF'
[repo-oss]
name=repo-oss (stand-in, lagging mirror)
enabled=1
autorefresh=1
baseurl=http://download.opensuse.org/repo/
gpgcheck=0
repo_gpgcheck=0
pkg_gpgcheck=0
EOF
twbase=/tmp/twbase
cp -a /mnt "$twbase"
cp /etc/hosts /tmp/hosts.orig
echo "127.0.0.1 download.opensuse.org" >>/etc/hosts
for _ in $(seq 1 20); do
  curl -sf -o /dev/null http://download.opensuse.org/repo/repodata/repomd.xml && break
  sleep 0.5
done
tw_target() { rm -rf "${tgt:?}"; cp -a "${twbase:?}" "$tgt"; rm -f "$q" "$log"; : >/tmp/req.log; }

echo "== mode twfail (Brave's server up, the target's Tumbleweed repo fails to refresh)"
tw_target
run_post
check "twfail: the stand-in's mirror was asked for the missing file (404)" \
  grep -qE '^8001 404 .*appdata-icons' /tmp/req.log
check "twfail: post log says Brave installed on try 1" has "RESULT vendor brave-browser installed on try 1 of 3: brave-browser"
check "twfail: brave-browser installed in the target" chroot /mnt rpm -q brave-browser
check "twfail: no notice asked" test ! -e "$q"
check "twfail: no patterns-varanus package left" sh -c '! chroot /mnt rpm -qa | grep -q "^patterns-varanus"'
check "twfail: nothing running in the target, nothing mounted" target_clean

echo "== mode twfail-unreachable (also Brave's server refused): 3 tries, mirror lists removed"
tw_target
echo "127.0.0.1 $BRAVE_HOST" >>/etc/hosts
run_post
check "twfail-unreachable: post log says install failed after 3 tries" has "RESULT vendor brave-browser install FAIL after 3 tries: repo and keys kept"
# A first failed refresh of a repo with no cache keeps no mirror list (libzypp drops its temp
# raw folder); later ones keep it in raw/<alias>/. So only try 3 finds one to remove, and
# every try asks MirrorCache for a fresh list (docs/research/installer-app-selection.md
# "Vendor install retry").
check "twfail-unreachable: each of the 3 tries asked MirrorCache for a fresh mirror list" \
  test "$(grep -c '^80 200 .*mirrorlist' /tmp/req.log)" -eq 3
check "twfail-unreachable: the list kept by try 2 removed before try 3" \
  sh -c "grep -A1 -E -- '-- vendor brave-browser: removed [1-9][0-9]* cached mirror list files' '$log' | grep -qF 'try 3 of 3'"
check "twfail-unreachable: notice asked" has "RESULT vendor notice asked"
check "twfail-unreachable: nothing running in the target, nothing mounted" target_clean
cat /tmp/hosts.orig >/etc/hosts
kill "$srv" 2>/dev/null

# Spec installer-software "Heroic checked": a pattern that requires a Tumbleweed app.
echo "== mode heroic (patterns-varanus-heroic installed by the solver)"
fresh_target
zypper --root /mnt -n -q addrepo -t plaindir /rpms/patterns varanus-patterns >/dev/null
zypper --root /mnt -n -q --no-gpg-checks install --no-recommends patterns-varanus-heroic >/dev/null 2>&1; rc=$?
zypper --root /mnt -n -q removerepo varanus-patterns >/dev/null
check "heroic: solver install of the pattern exits 0 (exit $rc)" test "$rc" -eq 0
check "heroic: heroic-games-launcher arrived as a dependency (auto-installed)" \
  grep -qx heroic-games-launcher /mnt/var/lib/zypp/AutoInstalled
run_post
check "heroic: post log says the app is marked user-installed" has "RESULT pattern apps marked user-installed: heroic-games-launcher"
check "heroic: heroic-games-launcher installed" chroot /mnt rpm -q heroic-games-launcher
check "heroic: heroic-games-launcher not marked auto-installed" sh -c '! grep -qx heroic-games-launcher /mnt/var/lib/zypp/AutoInstalled'
unneeded
check "heroic: heroic-games-launcher not listed as unneeded" sh -c '! grep -qx heroic-games-launcher /tmp/unneeded.txt'
check "heroic: no patterns-varanus package left" sh -c '! chroot /mnt rpm -qa | grep -q "^patterns-varanus"'
check "heroic: no notice asked" test ! -e "$q"
check "heroic: nothing running in the target, nothing mounted" target_clean

echo "vendor-post-test: $pass pass, $fail fail"
[ "$fail" -eq 0 ]
