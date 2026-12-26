#!/bin/bash
# SPDX-License-Identifier: MIT
# add-release-package task 6.1: the release package and the repo service on a system that
# Agama installed (tests/installer/agama-vm-test.sh). Checks: hostnamectl and the console
# greeting say Varanus OS; Varanus is the only base product and no openSUSE-release is
# installed; GRUB's kernel entries read "Varanus OS, with Linux ..."; shim and GRUB sit in
# /EFI/varanus and the firmware boots the `varanus-secureboot` entry, with no openSUSE entry;
# `zypper ls`/`lr` show the `varanus` service and its one repo, and no plain Varanus repo
# file; then our OBS key is removed from rpm, varanus-repos reinstalled from its RPM file with
# rpm, and openSUSE-build-key's import timer must put the key back within 10 minutes, after
# which `zypper -n refresh` asks no question.
# agama-vm-test.sh sources this file and calls release_check. Run alone, it boots the disk an
# earlier agama-vm-test.sh run kept, serves build-out/vm/varanus-mirror/ (with the local repo
# that run made), checks, and powers the VM off:
#   [SECUREBOOT=0] [MIRROR=1] tests/release/vm-release-check.sh > build-out/vm/release-check.out 2>&1
# NEWER_IN_CORE=varanus-base (with MIRROR=0): that package has a newer build in :Core than in
# :Release; `zypper lu` must not offer it, and does with :Core added (add-release-flow 6.2).
# SECUREBOOT=0 picks build-out/vm/agama-run-nosb, as agama-vm-test.sh does. Needs network
# (Tumbleweed's repos refresh). Takes about 15 min. Results: docs/research/release-package.md.
# shellcheck disable=SC2015  # ok/bad only echo, so `A && ok || bad` is a safe if/else here

OBS_KEY_ID=017f0948   # gpg-pubkey-017f0948-6b11fde0, repos/

# release_check: needs g, gput, ok, bad from the caller; MIRROR=1 when the service's repos
# were disabled for a mirror run (agama-vm-test.sh), so only their presence is checked.
release_check() {
  local os issue prods grubout efi boot rpmfile key t0 t out rc
  echo "== release package (add-release-package 6.1)"
  # Identity.
  os=$(g "LC_ALL=C hostnamectl" | sed -n 's/^ *Operating System: //p')
  [ "$os" = "Varanus OS" ] && ok "hostnamectl: Operating System: $os" || bad "hostnamectl: Operating System: '$os'"
  issue=$(g "script -qc 'agetty --show-issue' /dev/null 2>&1 </dev/null")
  grep -q 'Welcome to Varanus OS' <<<"$issue" && ok "console greeting: $(grep -m1 'Welcome' <<<"$issue")" \
    || bad "console greeting: $(head -3 <<<"$issue" | tr '\n' ' ')"
  # Release package and product.
  g "rpm -q openSUSE-release" >/dev/null 2>&1 && bad "openSUSE-release installed" || ok "openSUSE-release not installed"
  g "rpm -q varanus-release" >/dev/null && ok "$(g "rpm -q varanus-release") installed" || bad "varanus-release missing"
  echo "  release packages: $(g "rpm -q --whatprovides distribution-release --qf '%{NAME} '")"
  prods=$(g "zypper -n --no-refresh --xmlout products -i" | python3 -I -c '
import sys, xml.etree.ElementTree as ET
root = ET.fromstring(sys.stdin.read())
for p in root.iter("product"):
    print(p.get("name"), "base" if p.get("isbase") in ("true", "1") else "addon")')
  echo "  installed products: $(tr '\n' ' ' <<<"$prods")"
  [ "$prods" = "Varanus base" ] && ok "zypper products -i: Varanus is the only (base) product" \
    || bad "zypper products -i: $(tr '\n' ';' <<<"$prods")"
  # GRUB menu titles (grub2-mkconfig takes NAME from os-release).
  grubout=$(g "cat /boot/grub2/grub.cfg" | python3 -I -c '
import re, sys
text = sys.stdin.read()
entries = re.findall(r"^\s*menuentry '"'"'([^'"'"']*)'"'"'.*?\n(.*?)^\s*\}", text, re.M | re.S)
kern = [t for t, b in entries if re.search(r"^\s*linux(efi)?\s+/", b, re.M)]
print(len(kern), sum(1 for t in kern if t.startswith("Varanus OS, with Linux ")),
      len(re.findall(r"tumbleweed|opensuse", " ".join(t for t, b in entries), re.I)))
for t in kern: print(t)')
  read -r nk nv nos <<<"$(head -1 <<<"$grubout")"
  [ "${nk:-0}" -ge 2 ] && [ "$nk" = "$nv" ] && ok "grub.cfg: all $nk kernel entries read 'Varanus OS, with Linux ...'" \
    || bad "grub.cfg: $nv of $nk kernel entries read 'Varanus OS, with Linux': $(tail -n +2 <<<"$grubout" | tr '\n' ';')"
  [ "${nos:-1}" = 0 ] && ok "grub.cfg: no entry names openSUSE or Tumbleweed" || bad "grub.cfg: $nos entry titles name openSUSE/Tumbleweed"
  # EFI system partition and firmware entries.
  efi=$(g "ls /boot/efi/EFI; echo --; ls /boot/efi/EFI/varanus")
  echo "  ESP: $(tr '\n' ' ' <<<"$efi")"
  [[ $(sed -n '/^--$/q;p' <<<"$efi") != *[Oo]pen[Ss][Uu][Ss][Ee]* ]] && ok "ESP: no openSUSE directory" || bad "ESP has an openSUSE directory"
  g "test -s /boot/efi/EFI/varanus/shim.efi && test -s /boot/efi/EFI/varanus/grub.efi" \
    && ok "ESP: shim.efi and grub.efi in /EFI/varanus" || bad "ESP: no shim.efi or grub.efi in /EFI/varanus"
  boot=$(g "efibootmgr -v")
  echo "$boot" | grep -E '^Boot(Current|Order|[0-9A-F]{4}\*? (varanus|opensuse))' | sed 's/^/    efibootmgr: /'
  grep -Eiq '^Boot[0-9A-F]{4}\*? varanus-secureboot.*\\EFI\\varanus\\shim\.efi' <<<"$boot" \
    && ok "efibootmgr: varanus-secureboot entry for \\EFI\\varanus\\shim.efi" || bad "efibootmgr: no varanus-secureboot entry for \\EFI\\varanus\\shim.efi"
  grep -iq 'opensuse' <<<"$boot" && bad "efibootmgr: an openSUSE entry" || ok "efibootmgr: no opensuse-secureboot entry"
  cur=$(sed -n 's/^BootCurrent: //p' <<<"$boot")
  grep -Eq "^Boot$cur\\*? varanus-secureboot" <<<"$boot" && ok "booted through varanus-secureboot (Boot$cur)" \
    || bad "booted through Boot$cur: $(grep "^Boot$cur" <<<"$boot")"
  # Repo service (spec update-repos).
  out=$(g "zypper -n --no-refresh ls")
  [ "$(awk -F'|' '{gsub(/ /,"",$2); gsub(/ /,"",$NF); if ($2 == "varanus") print $NF}' <<<"$out")" = ris ] \
    && ok "zypper ls: the varanus service (ris)" || bad "zypper ls: $(tr '\n' ';' <<<"$out")"
  out=$(g "cd /etc/zypp/repos.d && for f in *.repo; do printf '%s %s %s\n' \"\$f\" \"\$(sed -n 's/^service=//p' \"\$f\")\" \"\$(sed -n 's/^enabled=//p' \"\$f\")\"; done")
  t=$(awk '$2 == "varanus" {print $1}' <<<"$out" | sort | tr '\n' ' ')
  [ "$t" = "varanus:release.repo " ] \
    && ok "zypper lr: release once, the varanus service's only repo" || bad "service repo files: $t"
  if [ "${MIRROR:-0}" != 1 ]; then
    [ "$(awk '$2 == "varanus" && $3 == 1' <<<"$out" | wc -l)" = 1 ] && ok "the service's repo enabled" \
      || bad "service repos enabled: $(awk '$2 == "varanus" {print $1, $3}' <<<"$out" | tr '\n' ' ')"
  fi
  t=$(g "ls /etc/zypp/repos.d | grep -E '^varanus-(release|core|gaming|kernel)\\.repo'")
  [ -z "$t" ] && ok "no plain varanus-release/core/gaming/kernel repo file" || bad "plain repo files: $(tr '\n' ' ' <<<"$t")"
  t=$(g "grep -l 'johnny_swingdice' /etc/zypp/repos.d/*.repo | xargs -r grep -L '^service=varanus'")
  [ -z "$t" ] && ok "no repo file outside the service points at our OBS project" || bad "outside the service: $(tr '\n' ' ' <<<"$t")"
  # Key import timer (design D6): our key gone from rpm, varanus-repos reinstalled with rpm.
  key=$(g "rpm -q gpg-pubkey --qf '%{NAME}-%{VERSION}-%{RELEASE}\n'" | grep -i "$OBS_KEY_ID")
  [ -n "$key" ] && ok "our OBS key in rpm after the install ($key)" || bad "our OBS key not in rpm after the install"
  repo=$(g "zypper -n --no-refresh lr -E" | awk -F'|' '{gsub(/ /,"",$2); if ($2 ~ /^(mirror-varanus-release|varanus:release)$/) print $2}' | head -1)
  rpmfile=$(find build-out/repos -maxdepth 1 -name 'varanus-repos-*.noarch.rpm' | sort | tail -1)
  if [ -z "$repo" ] || [ -z "$rpmfile" ]; then
    bad "key timer: skipped (enabled release repo '$repo', RPM '$rpmfile')"
  else
    if [ -n "$key" ]; then
      g "rpm -e $key" && ! g "rpm -q $key" >/dev/null 2>&1 && ok "rpm -e $key" || bad "rpm -e $key"
    fi
    out=$(g "LC_ALL=C zypper -n refresh -f -r $repo 2>&1"); rc=$?
    [ "$rc" != 0 ] && grep -qi 'key' <<<"$out" && ok "control: without the key, refresh of $repo fails on the key (exit $rc)" \
      || bad "control: without the key, refresh of $repo: exit $rc: $(tail -3 <<<"$out" | tr '\n' ' ')"
    gput "$rpmfile" && out=$(g "rpm -U --force --nosignature /root/${rpmfile##*/} 2>&1"); rc=$?
    t0=$(date +%s)
    [ "$rc" = 0 ] && ok "rpm -U --force ${rpmfile##*/}" || bad "rpm -U ${rpmfile##*/}: exit $rc: $out"
    echo "  import timer: $(g "systemctl is-enabled openSUSE-build-key-import.timer; systemctl is-active openSUSE-build-key-import.timer" | tr '\n' ' ')"
    g "systemctl list-timers --all --no-pager openSUSE-build-key-import.timer" | sed 's/^/    /'
    t=""
    while (( $(date +%s) - t0 < 600 )); do
      grep -qi "$OBS_KEY_ID" <<<"$(g "rpm -q gpg-pubkey --qf '%{VERSION}\n'")" && { t=$(( $(date +%s) - t0 )); break; }
      sleep 15
    done
    g "journalctl -b --no-pager -o short-monotonic -u openSUSE-build-key-import.service -u openSUSE-build-key-import.timer" \
      | tail -12 | sed 's/^/    journal: /'
    [ -n "$t" ] && ok "the import timer put the key back after ${t} s" || bad "key not back after 10 min"
    # -f: with the metadata cached, a plain refresh checks no signature (seen 2026-12-24).
    # Not varanus-local: agama-vm-test.sh's repo of local RPMs is unsigned and asks for that.
    t=$(g "zypper -n --no-refresh lr -E" | awk -F'|' '$1 + 0 > 0 {gsub(/ /,"",$2); if ($2 != "varanus-local") printf "%s ", $2}')
    out=$(g "LC_ALL=C zypper -n refresh -f $t 2>&1"); rc=$?
    [ "$rc" = 0 ] && ! grep -Eqi 'signing key|trust' <<<"$out" && ok "zypper -n refresh -f ($(wc -w <<<"$t") repos): exit 0, no key question" \
      || bad "zypper -n refresh -f: exit $rc: $(grep -Ei 'key|trust|error' <<<"$out" | head -5 | tr '\n' ' ')"
    # add-release-flow 6.2: NEWER_IN_CORE names a package whose :Core build is newer than
    # :Release's (a bump pushed and not yet released). zypper must offer it only with :Core
    # added as a temporary repo (-p, the control).
    if [ -n "${NEWER_IN_CORE:-}" ]; then
      local offered
      lu() { g "LC_ALL=C zypper -n $1 lu 2>&1" | awk -F'|' -v n="$NEWER_IN_CORE" \
        '{for (i = 1; i <= NF; i++) gsub(/^ +| +$/, "", $i)} $3 == n {print $2, $4, "->", $5}'; }
      echo "  $NEWER_IN_CORE installed: $(g "rpm -q $NEWER_IN_CORE")"
      offered=$(lu "")
      [ -z "$offered" ] && ok "zypper lu: no update of $NEWER_IN_CORE (its :Core build is not released)" \
        || bad "zypper lu offers $NEWER_IN_CORE: $offered"
      offered=$(lu "-p ${REPO_URL//\{p\}/Core}")
      [ -n "$offered" ] && ok "control: with :Core added, zypper lu offers $NEWER_IN_CORE ($offered)" \
        || bad "control: with :Core added, zypper lu offers no $NEWER_IN_CORE (is :Core's build newer?)"
    fi
  fi
}

# Run alone: boot the kept disk, check, power off.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  set -uo pipefail
  cd "$(git rev-parse --show-toplevel)" || exit 1
  ok() { echo "  PASS $*"; }
  bad() { echo "  FAIL $*"; fails=$((fails + 1)); }
  fails=0
  SB=${SECUREBOOT:-1}
  W=build-out/vm/agama-run; [ "$SB" = 1 ] || W=build-out/vm/agama-run-nosb
  PORT=${PORT:-2223}
  MIRROR=${MIRROR:-1}
  MIRROR_PORT=${MIRROR_PORT:-8089}
  REPO_URL=${REPO_URL:-'https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/{p}/x86_64_v3/'}
  OVMF=${OVMF:-build-out/vm/ovmf}
  # shellcheck disable=SC1091  # sourced from the repo root
  . tests/lib/vm.sh
  [ -f "$W/disk.qcow2" ] && [ -f "$W/vars.bin" ] || { echo "no kept disk in $W"; exit 1; }
  p=$(cat "$W/qemu.pid" 2>/dev/null)
  [ -n "$p" ] && [ -e "/proc/$p" ] && { echo "a VM already runs in $W"; exit 1; }
  if [ "$SB" = 1 ]; then code=$OVMF/ovmf-x86_64-ms-4m-code.bin; else code=$OVMF/ovmf-x86_64-4m-code.bin; fi
  srv=""
  # shellcheck disable=SC2329  # run by the EXIT trap
  cleanup() { g "systemctl poweroff" >/dev/null 2>&1; sleep 10; stop_vm; [ -n "$srv" ] && kill "$srv" 2>/dev/null; }
  trap cleanup EXIT
  if [ "$MIRROR" = 1 ] && ! grep -q ":$MIRROR_PORT " <<<"$(ss -ltn)"; then
    python3 -m http.server --bind 127.0.0.1 --directory build-out/vm/varanus-mirror "$MIRROR_PORT" \
      > "$W/release-check.mirror.log" 2>&1 & srv=$!
  fi
  qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 4 -m 6G \
    -drive if=pflash,format=raw,readonly=on,file="$code" \
    -drive if=pflash,format=raw,file="$W/vars.bin" -drive file="$W/disk.qcow2",if=virtio \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
    -display none -vga std -serial file:"$W/serial.log" \
    -monitor unix:"$W/mon.sock",server,nowait -daemonize -pidfile "$W/qemu.pid" || exit 1
  wait_ssh 2>/dev/null || wait_ssh || { echo "the kept disk didn't boot"; exit 1; }
  echo "== booted the kept disk in $W (Secure Boot $SB): $(g uname -r)"
  release_check
  echo "fails: $fails"
  exit "$fails"
fi
