#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-installer in a throwaway Tumbleweed container, Requires only (as on
# Varanus). Run from the repo root after tools/local-build installer:
#   docker run --rm --security-opt label=disable -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/installer:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
# Checks the files, the presets, the splash drop-in and issue file, the CPU check (with a
# stub loader) and what load-profile hands to `agama config load` (with a stub agama in front
# of the real one). Agama itself runs only on the ISO (tests/installer/agama-vm-test.sh,
# cpu-vm-test.sh).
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
# Post script step 6 (openspec/changes/add-brave/design.md D1, D9, D10): a picked vendor app
# is installed after the install with the keys from the ISO, a failure only asks a notice,
# an unpicked vendor leaves nothing, and the pattern packages go. Agama runs it on the ISO
# only (tests/installer/agama-vm-test.sh); here its steps are checked by their text.
p6=/usr/libexec/varanus-installer/varanus-post.sh
# shellcheck disable=SC2016  # literal text of the script
for m in 'vendor_dir=/usr/share/varanus-installer/vendor-repos' \
         'if patpkg=$(pattern_pkg "$pat"); then' \
         'rpm --root /mnt --import "$d"/keys/*' \
         'zypper --root /mnt -n addrepo -f "$repofile"' \
         'timeout 900 zypper --root /mnt -n install --no-recommends "${pkgs[@]}"' \
         'class: "varanusVendorNotice"' \
         'setsid -f agama questions ask <<<"$notice" >/var/log/varanus-vendor-notice.log' \
         'RESULT vendor $alias not picked' \
         "'patterns-varanus-*'"; do
  check "post script step 6: $m" grep -qF -- "$m" "$p6"
done
# Step 4b (openspec change add-flat-boot-menu): the GRUB menu helper ships executable, the
# post script runs it and rebuilds grub.cfg before step 5 (tests/installer/post-grub-test.sh
# tests the helper itself).
check "grub-menu helper executable" test -x /usr/libexec/varanus-installer/grub-menu
# shellcheck disable=SC2016  # literal text of the script
check "post script step 4b runs grub-menu, then update-bootloader --refresh" \
  awk '/grub-menu \/mnt/ {a=NR} /update-bootloader --refresh/ && a {b=NR} /varanus-secureboot default/ && b {ok=1} END {exit !ok}' "$p6"
# openspec change add-release-package, design.md D7: Agama selects product:Varanus, which
# brings varanus-release; the system it installs never gets openSUSE-release.
check "product's base product Varanus" grep -qx '  base_product: Varanus' /usr/share/agama/products.d/varanus.yaml
check "product doesn't install openSUSE-release" \
  sh -c "! grep -qE '^ +- openSUSE-release' /usr/share/agama/products.d/varanus.yaml"
# Step 4c removes the plain Varanus repo files before step 6's zypper runs
# (tests/installer/post-repos-test.sh runs the step).
check "post script step 4c before step 6's zypper install" \
  test "$(grep -nF 'RESULT plain varanus repo files removed' "$p6" | cut -d: -f1)" -lt "$(grep -nF 'zypper --root /mnt -n install' "$p6" | cut -d: -f1)"
check "post script installs vendor apps before it removes the patterns" \
  test "$(grep -nF 'zypper --root /mnt -n install' "$p6" | cut -d: -f1)" -lt "$(grep -nF "'patterns-varanus-*'" "$p6" | cut -d: -f1)"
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
check "loaded profile: product Varanus, onlyRequired, 1 signed Varanus repo" quiet jq -e '
  .product.id == "Varanus" and .software.onlyRequired
  and ([.software.extraRepositories[] | select((.alias | startswith("varanus-"))
       and .gpgFingerprints == ["0D985E0046888A1368D57B7092F2ED99017F0948"])] | length) == 1' \
  /tmp/loaded.json
# No vendor repo: Agama never loads one, so no vendor's server can stop an install. The post
# script adds a picked one after the install (openspec/changes/add-brave/design.md D1).
check "loaded profile: 1 repo in all, not Brave's" quiet jq -e '
  [.software.extraRepositories[] | [.alias, .url]] == [["varanus-release",
    "https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Release/x86_64_v3/"]]
  and ([.. | strings | select(test("brave"; "i"))] | length) == 0' /tmp/loaded.json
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
# Brave's vendor folder (openspec/changes/add-brave/design.md D2, D3): Brave's own .repo file,
# its three keys, one per file, pinned by fingerprint; the marker pattern and the package.
vb=/usr/share/varanus-installer/vendor-repos/brave-browser
# shellcheck disable=SC2016  # a literal $basearch
check "vendor folder: Brave's .repo as Brave publishes it" diff -u - "$vb/brave-browser.repo" <<'END'
[brave-browser]
name=Brave Browser
enabled=1
gpgcheck=1
gpgkey=https://brave-browser-rpm-release.s3.brave.com/brave-core.asc
baseurl=https://brave-browser-rpm-release.s3.brave.com/$basearch
END
check "vendor folder: pattern varanus_brave, package brave-browser" \
  test "$(cat "$vb/pattern") $(cat "$vb/packages")" = "varanus_brave brave-browser"
check "vendor folder: the 3 pinned fingerprints" diff -u - "$vb/fingerprints" <<'END'
DBF1A116C220B8C7164F98230686B78420038257
47D32A74E9A9E013A4B4926C68D513D36A73CD96
B2A3DCA350E67256740DF904DE4EC67BE4B0DCA0
END
zypper -n -q in --no-recommends gpg2 >/dev/null
# shellcheck disable=SC2329  # called indirectly via check
key_fprs() {
  local k
  GNUPGHOME=$(mktemp -d); export GNUPGHOME
  for k in "$vb"/keys/*.asc; do
    [ "$(gpg --show-keys --with-colons "$k" 2>/dev/null | grep -c '^pub:')" = 1 ] || { echo "not one key: $k"; return; }
    gpg --show-keys --with-colons "$k" 2>/dev/null | grep -m1 '^fpr:' | cut -d: -f10
  done | sort
}
check "vendor folder: one key per file, fingerprints equal the pins" \
  diff -u <(key_fprs) <(sort "$vb/fingerprints")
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
# End of the boot splash (openspec boot-branding "Installer boot splash"): the gdm drop-in
# must sort before Agama's plymouth-workaround.conf (systemd sorts a unit's drop-ins by file
# name across all folders), so its plain `plymouth quit` runs before Agama's --retain-splash.
# The order itself shows only on the ISO (tests/branding/vm-iso-look.sh); here the names.
sp=/usr/lib/systemd/system/gdm.service.d/50-varanus-splash.conf
check "splash drop-in installed" test -f "$sp"
check "splash drop-in sorts before Agama's plymouth-workaround.conf" \
  test "$(printf '%s\n' plymouth-workaround.conf "${sp##*/}" | LC_ALL=C sort | head -1)" = "${sp##*/}"
check "splash drop-in: clears tty1, hides its cursor, quits Plymouth without --retain-splash" \
  grep -qxF 'ExecStartPre=-/usr/bin/bash -c "TERM=linux /usr/bin/setterm --clear all --cursor off >/dev/tty1; /usr/bin/plymouth quit"' "$sp"
check "setterm and bash pulled" quiet command -v setterm bash
# A stub gdm.service with Agama's drop-in next to ours: the unit still parses.
mkdir -p /etc/systemd/system/gdm.service.d
printf '[Unit]\nDescription=stub\n[Service]\nExecStart=/usr/bin/true\n' >/etc/systemd/system/gdm.service
printf '[Service]\nExecStartPre=-/usr/bin/plymouth quit --retain-splash\n' \
  >/etc/systemd/system/gdm.service.d/plymouth-workaround.conf
check "systemd-analyze verify (stub gdm.service with both drop-ins)" \
  quiet systemd-analyze verify --man=no /etc/systemd/system/gdm.service
rm -rf /etc/systemd/system/gdm.service /etc/systemd/system/gdm.service.d
# agetty (util-linux 2.42) merges /etc, /run and /usr/lib issue.d by file name and turns \e
# into ESC: the prompt starts with "show cursor" and "default cursor shape".
check "agetty prints the cursor codes first" \
  bash -c "script -qc 'agetty --show-issue' /dev/null | head -c 11 | cmp -s - <(printf '\\033[?25h\\033[?0c')"
check "rpm -V clean" rpm -V varanus-installer
exit $fail
