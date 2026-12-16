#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-installer in a throwaway Tumbleweed container, Requires only (as on
# Varanus). Run from the repo root after tools/local-build installer:
#   docker run --rm -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/installer:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
# Checks the files, the presets, the CPU check (with a stub loader) and what load-profile
# hands to `agama config load` (with a stub agama in front of the real one). Agama itself
# runs only on the ISO (tests/installer/agama-vm-test.sh, cpu-vm-test.sh).
set -uo pipefail
fail=0
# check <description> <command...>: PASS if the command succeeds.
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null 2>&1; }

zypper -n -q ref >/dev/null
zypper -n -q --no-gpg-checks in --no-recommends /rpms/installer/varanus-installer-*.noarch.rpm \
  >/dev/null || { echo "FAIL: install"; exit 1; }
echo "PASS: installed $(rpm -q varanus-installer)"

check "product file in Agama's products.d" test -f /usr/share/agama/products.d/varanus.yaml
check "product id Varanus" grep -qx 'id: Varanus' /usr/share/agama/products.d/varanus.yaml
check "product name Varanus OS" grep -qx 'name: Varanus OS' /usr/share/agama/products.d/varanus.yaml
for p in varanus-base varanus-desktop-kde varanus-gaming; do
  check "product installs $p" grep -qx "    - $p" /usr/share/agama/products.d/varanus.yaml
done
# Brave is a choice, checked by default, not a mandatory package (decisions.md "Brave install").
check "product doesn't force brave-browser" \
  sh -c "! grep -qx '    - brave-browser' /usr/share/agama/products.d/varanus.yaml"
check "product offers varanus_brave preselected" \
  grep -Pzq '  user_patterns:\n(    #[^\n]*\n)*    - name: varanus_brave\n      selected: true\n' /usr/share/agama/products.d/varanus.yaml
check "post script removes Varanus patterns and an unpicked Brave's repo" \
  sh -c "grep -qF \"'patterns-varanus-*'\" /usr/libexec/varanus-installer/varanus-post.sh \
         && grep -qF 'RESULT brave not installed' /usr/libexec/varanus-installer/varanus-post.sh"
check "product uses the Non-Oss repo (steam, wine-mono)" \
  grep -q 'tumbleweed/repo/non-oss/' /usr/share/agama/products.d/varanus.yaml
check "agama-cli pulled (agama command)" quiet command -v agama
check "unit enabled by the preset" \
  test "$(systemctl is-enabled varanus-installer-profile.service 2>&1)" = enabled
check "unit runs before agama-autoinstall" \
  grep -qx 'Before=agama-autoinstall.service' /usr/lib/systemd/system/varanus-installer-profile.service
check "systemd-analyze verify (unit)" \
  quiet systemd-analyze verify --man=no /usr/lib/systemd/system/varanus-installer-profile.service

# load-profile against a stub agama: `config show` answers, `config load` keeps stdin.
mkdir -p /tmp/stub
cat > /tmp/stub/agama <<'EOF'
#!/bin/bash
case "$1 $2" in
  "config show") echo '{}' ;;
  "config load") cat > /tmp/loaded.json ;;
  *) exit 2 ;;
esac
EOF
chmod 755 /tmp/stub/agama
check "load-profile runs" quiet env PATH="/tmp/stub:$PATH" /usr/libexec/varanus-installer/load-profile
post=/usr/libexec/varanus-installer/varanus-post.sh
check "loaded profile: product Varanus, onlyRequired, 3 signed Varanus repos" quiet jq -e '
  .product.id == "Varanus" and .software.onlyRequired
  and ([.software.extraRepositories[] | select((.alias | startswith("varanus-"))
       and .gpgFingerprints == ["0D985E0046888A1368D57B7092F2ED99017F0948"])] | length) == 3' \
  /tmp/loaded.json
# Brave's repo as Brave's own `zypper addrepo` writes it, trusting the three keys in
# brave-core.asc (openspec/changes/add-brave/design.md D3).
# shellcheck disable=SC2016  # a literal $basearch
check "loaded profile: Brave's repo, name, URL and 3 key fingerprints" quiet jq -e '
  [.software.extraRepositories[] | select(.alias == "brave-browser")] == [{
    "alias": "brave-browser", "name": "Brave Browser",
    "url": "https://brave-browser-rpm-release.s3.brave.com/$basearch",
    "gpgFingerprints": ["DBF1A116C220B8C7164F98230686B78420038257",
                        "47D32A74E9A9E013A4B4926C68D513D36A73CD96",
                        "B2A3DCA350E67256740DF904DE4EC67BE4B0DCA0"]}]' \
  /tmp/loaded.json
check "loaded profile: 4 repos in all" quiet jq -e '.software.extraRepositories | length == 4' /tmp/loaded.json
check "loaded profile: / with compress=zstd:1" \
  quiet jq -e '[.storage.drives[0].partitions[] | select(.filesystem.path == "/")][0].filesystem.mountOptions == ["compress=zstd:1"]' \
  /tmp/loaded.json
# By URL, so a user's inst.auto profile can keep it with the same entry.
# shellcheck disable=SC2016  # $u is a jq variable
check "loaded profile: post script by file:// URL, chroot false" \
  quiet jq -e --arg u "file://$post" '.scripts.post == [{"name": "varanus-post", "chroot": false, "url": $u}]' \
  /tmp/loaded.json
check "post script at the URL's path, executable" test -x "$post"
check "post script has no test-only steps" bash -c "! grep -q authorized_keys $post"
# CPU check: the real loader here (the host CPU is v3+), then a stub loader that lists
# x86-64-v3 as unsupported, as on an IvyBridge (docs/research/cpu-check.md).
cc=/usr/libexec/varanus-installer/cpu-check
check "CPU check unit enabled by the preset" \
  test "$(systemctl is-enabled varanus-installer-cpu-check.service 2>&1)" = enabled
check "systemd-analyze verify (CPU check unit)" \
  quiet systemd-analyze verify --man=no /usr/lib/systemd/system/varanus-installer-cpu-check.service
for u in gdm agama-autoinstall; do
  check "$u drop-in skips it on the flag" \
    grep -qx 'ConditionPathExists=!/run/varanus-installer/cpu-unsupported' \
    "/usr/lib/systemd/system/$u.service.d/50-varanus-cpu-check.conf"
done
export VARANUS_CPU_FLAG=/tmp/cc/flag VARANUS_CPU_ISSUE=/tmp/cc/issue.d/99-varanus-cpu.issue
check "this CPU: no flag, no message" bash -c "$cc >/dev/null && ! test -e \$VARANUS_CPU_FLAG && ! test -e \$VARANUS_CPU_ISSUE"
cat > /tmp/ld-v2 <<'EOF'
#!/bin/bash
printf 'Subdirectories of glibc-hwcaps directories, in priority order:\n  x86-64-v4\n  x86-64-v3\n  x86-64-v2 (supported, searched)\n'
EOF
chmod 755 /tmp/ld-v2
check "v2-only CPU: flag and console message written, exit 0" \
  bash -c "VARANUS_LD=/tmp/ld-v2 $cc 2>/dev/null && test -e \$VARANUS_CPU_FLAG && grep -q 'x86-64-v3 CPUs' \$VARANUS_CPU_ISSUE && grep -q \"can't run Varanus OS\" \$VARANUS_CPU_ISSUE"
check "back on this CPU: flag and message removed" bash -c "$cc >/dev/null && ! test -e \$VARANUS_CPU_FLAG && ! test -e \$VARANUS_CPU_ISSUE"
check "unreadable loader output: installer starts" bash -c "VARANUS_LD=/bin/false $cc >/dev/null && ! test -e \$VARANUS_CPU_FLAG"
check "rpm -V clean" rpm -V varanus-installer
exit $fail
