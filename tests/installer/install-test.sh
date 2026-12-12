#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-installer in a throwaway Tumbleweed container, Requires only (as on
# Varanus). Run from the repo root after tools/local-build installer:
#   docker run --rm -v "$PWD/build-out:/rpms:ro" -v "$PWD/tests/installer:/t:ro" \
#     opensuse/tumbleweed bash /t/install-test.sh
# Checks the files, the preset, and what load-profile hands to `agama config load` (with a
# stub agama in front of the real one). Agama itself runs only on the ISO
# (tests/installer/agama-vm-test.sh).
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
check "loaded profile: product Varanus, onlyRequired, 3 signed repos" quiet jq -e '
  .product.id == "Varanus" and .software.onlyRequired
  and ([.software.extraRepositories[] | select(.gpgFingerprints | length == 1)] | length) == 3' \
  /tmp/loaded.json
check "loaded profile: / with compress=zstd:1" \
  quiet jq -e '[.storage.drives[0].partitions[] | select(.filesystem.path == "/")][0].filesystem.mountOptions == ["compress=zstd:1"]' \
  /tmp/loaded.json
# shellcheck disable=SC2016  # $p is a jq variable
check "loaded profile: post script inlined unchanged, chroot false" \
  quiet jq -e --rawfile p "$post" '.scripts.post == [{"name": "varanus-post", "chroot": false, "content": $p}]' \
  /tmp/loaded.json
check "post script has no test-only steps" bash -c "! grep -q authorized_keys $post"
check "rpm -V clean" rpm -V varanus-installer
exit $fail
