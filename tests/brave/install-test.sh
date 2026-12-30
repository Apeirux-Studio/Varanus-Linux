#!/bin/bash
# SPDX-License-Identifier: MIT
# Brave's documented openSUSE install (https://brave.com/linux/) with Recommends off, as on
# Varanus: what the repo file, key, dependencies and Brave's own files look like.
# docs/research/brave.md. Needs network. Run from the repo root:
#   docker run --rm --security-opt label=disable -v "$PWD/tests/brave:/t:ro" opensuse/tumbleweed bash /t/install-test.sh
set -uo pipefail
fail=0
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called through check
not() { ! "$@"; }
REPO_FILE=https://brave-browser-rpm-release.s3.brave.com/brave-browser.repo
KEY_URL=https://brave-browser-rpm-release.s3.brave.com/brave-core.asc
# The key that signs Brave's repo, and the two newer ones in brave-core.asc (design.md D3 of
# openspec add-brave; the image profile trusts these three).
SIGNING=DBF1A116C220B8C7164F98230686B78420038257
ALL_KEYS="$SIGNING 47D32A74E9A9E013A4B4926C68D513D36A73CD96 B2A3DCA350E67256740DF904DE4EC67BE4B0DCA0"

conf=$(cat /usr/etc/zypp/zypp.conf.d/*.conf /etc/zypp/zypp.conf.d/*.conf 2>/dev/null)
check "the image has Recommends off (solver.onlyRequires)" grep -Eq '^solver\.onlyRequires *= *true' <<<"$conf"
zypper -n -q --gpg-auto-import-keys refresh >/dev/null 2>&1
zypper -n -q install gpg2 >/dev/null 2>&1
rpm -qa --qf '%{NAME}\n' | sort -u > /tmp/before

echo "== Brave's first command: zypper addrepo $REPO_FILE"
zypper -n -q addrepo "$REPO_FILE" >/dev/null 2>&1
check "addrepo succeeds" test -f /etc/zypp/repos.d/brave-browser.repo
repo=$(cat /etc/zypp/repos.d/brave-browser.repo 2>/dev/null); sed 's/^/  /' <<<"$repo"
check "repo alias is brave-browser" grep -qx '\[brave-browser\]' <<<"$repo"
check "repo name is Brave Browser" grep -qx 'name=Brave Browser' <<<"$repo"
# shellcheck disable=SC2016  # a literal $basearch, as zypp writes it
check "repo URL is per arch" grep -qx 'baseurl=https://brave-browser-rpm-release.s3.brave.com/$basearch' <<<"$repo"
check "repo checks signatures" grep -qx 'gpgcheck=1' <<<"$repo"
check "repo names Brave's key URL" grep -qx "gpgkey=$KEY_URL" <<<"$repo"

curl -sSfL "$KEY_URL" -o /tmp/brave-core.asc
# No awk in the image: cut the fingerprint field out of gpg's colon format.
fprs=$(gpg --show-keys --with-colons /tmp/brave-core.asc 2>/dev/null | grep '^fpr' | cut -d: -f10 | sort | tr '\n' ' ')
echo "  keys in brave-core.asc: $fprs"
check "brave-core.asc holds exactly the three pinned keys" \
  test "$fprs" = "$(tr ' ' '\n' <<<"$ALL_KEYS" | sort | tr '\n' ' ')"

out=$(zypper -n refresh brave-browser 2>&1); rc=$?
check "a non-interactive refresh refuses the unknown key (exit $rc)" test "$rc" -ne 0
spaced=$(sed 's/\(....\)/\1 /g; s/ $//' <<<"$SIGNING")  # zypper prints it in groups of four
check "and names the signing key" grep -q "$spaced" <<<"$out"
out=$(zypper -n --gpg-auto-import-keys refresh brave-browser 2>&1); rc=$?
check "with key import it refreshes (exit $rc)" test "$rc" -eq 0
check "importing exactly the signing key" test "$(grep -c 'Key Fingerprint' <<<"$out")" = 1

echo "== Brave's second command: zypper install brave-browser"
zypper -n install brave-browser > /tmp/install.log 2>&1; rc=$?
check "install succeeds (exit $rc)" test "$rc" -eq 0
rpm -qa --qf '%{NAME}\n' | sort -u > /tmp/after
new=$(comm -13 /tmp/before /tmp/after)
echo "  $(wc -l <<<"$new") new packages; from Brave's repo: $(rpm -q --qf '%{NAME} %{VERSION}, ' brave-browser brave-keyring)"
for p in brave-keyring wget liberation-fonts xdg-utils; do
  check "pulled in by Requires: $p" grep -qx "$p" <<<"$new"
done
weak=$(rpm -q --recommends --suggests --supplements --enhances brave-browser brave-keyring)
check "brave-browser and brave-keyring have no weak dependencies (got: ${weak:-none})" test -z "$weak"
check "the vendor is Brave" grep -q '^Brave Software' <(rpm -q --qf '%{VENDOR}\n' brave-browser)
check "/usr/bin/brave-browser runs" grep -q '^Brave Browser' <(/usr/bin/brave-browser --version 2>&1)

echo "== What Brave's packages put on the system"
check "the repo file is unchanged by the install" test "$repo" = "$(cat /etc/zypp/repos.d/brave-browser.repo)"
brave_repos=(/etc/zypp/repos.d/*brave*)
check "Brave adds no other repo file" test "${#brave_repos[@]}" = 1
check "Brave's daily cron script exits before doing anything" \
  grep -q '^exit 0' /etc/cron.daily/brave-browser
check "Brave's sysctl file sets nothing" not grep -Eqv '^\s*(#|$)' /usr/lib/sysctl.d/53-brave.conf
check "brave-keyring's %post runs brave-key-updater" grep -q brave-key-updater <(rpm -q --scripts brave-keyring)
dtop=/usr/share/applications/brave-browser.desktop
check "brave-browser.desktop is visible" not grep -qx 'NoDisplay=true' "$dtop"
check "and has Icon=brave-browser" grep -qx 'Icon=brave-browser' "$dtop"
check "and opens https links" grep -q 'x-scheme-handler/https' "$dtop"
check "com.brave.Browser.desktop is hidden" grep -qx 'NoDisplay=true' /usr/share/applications/com.brave.Browser.desktop
sleep 3  # brave-keyring's %post imports in the background once rpm's lock is free
keys=$(rpm -q gpg-pubkey --qf '%{SUMMARY}\n' | grep -ci brave)
echo "  Brave keys in rpm: $keys"
check "Brave's keys are in rpm after the install" test "$keys" -ge 1

echo; [ "$fail" = 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit "$fail"
