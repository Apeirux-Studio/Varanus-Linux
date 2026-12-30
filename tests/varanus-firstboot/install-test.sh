#!/bin/bash
# SPDX-License-Identifier: MIT
# Install-test varanus-firstboot as Varanus would (Requires only) in a throwaway Tumbleweed
# container (openspec change add-first-boot-helper, task 3.4). Run from the repo root after
# tools/local-build firstboot and tools/local-build secureboot (it Requires
# varanus-secureboot >= 0.3.1, which Tumbleweed doesn't have):
#   docker run --rm --security-opt label=disable -v "$PWD:/w:ro" opensuse/tumbleweed bash /w/tests/varanus-firstboot/install-test.sh
# Checks: the install pulls PyQt6, pkexec, polkit, systemd and timezone; rpm -qf names the
# time zone marker (a ghost file, not created); the polkit action is auth_admin_keep
# for active sessions and names the root helper (pkaction, with polkitd on a private system
# bus); both desktop entries validate; the installed programs start; the root helper leaves
# no __pycache__; and the spec's %check passes on the installed files and fails with a key
# file removed or an extra key file added (the %check section run from `rpmspec -P`).
set -uo pipefail
W=${W:-/w}
fail=0
check() { local d=$1; shift; if "$@"; then echo "PASS: $d"; else echo "FAIL: $d"; fail=1; fi; }
# shellcheck disable=SC2329  # called indirectly via check
quiet() { "$@" >/dev/null 2>&1; }
# shellcheck disable=SC2329  # called indirectly via check
fails() { ! "$@"; }

rpms=("$W"/build-out/firstboot/varanus-firstboot-[0-9]*.noarch.rpm)
[ -f "${rpms[0]}" ] || { echo "FAIL: no RPM in build-out/firstboot (tools/local-build firstboot)"; exit 1; }
sb=("$W"/build-out/secureboot/varanus-secureboot-[0-9]*.noarch.rpm)
[ -f "${sb[0]}" ] || { echo "FAIL: no RPM in build-out/secureboot (tools/local-build secureboot)"; exit 1; }
rpms+=("${sb[@]}")
zypper -n -q --no-gpg-checks in --no-recommends "${rpms[@]}" >/tmp/install.log 2>&1 \
  || { echo "FAIL: install"; tail -30 /tmp/install.log; exit 1; }
echo "PASS: installed $(rpm -q varanus-firstboot)"
# The installer's time zone marker (add-timezone-offer task 3.4): the package owns its folder
# and the ghost file, which the install doesn't create.
M=/var/lib/varanus-firstboot/timezone-default
check "rpm -qf names the marker's package" quiet bash -c "rpm -qf $M | grep -q '^varanus-firstboot-'"
check "the marker's folder exists, mode 755" test "$(stat -c %a "${M%/*}" 2>/dev/null)" = 755
check "no marker after the package install" test ! -e "$M"
check "requires varanus-secureboot >= 0.3.1 (has $(rpm -q varanus-secureboot))" \
  bash -c "rpm -q --requires varanus-firstboot | grep -qx 'varanus-secureboot >= 0.3.1'"
for p in python313-PyQt6 pkexec polkit gpg2 zypper rpm ca-certificates-mozilla systemd timezone; do
  check "installed: $p" quiet rpm -q "$p"
done
check "rpm -V varanus-firstboot" quiet rpm -V varanus-firstboot
check "no unsatisfied dependencies (rpm -Va)" \
  quiet bash -c '! rpm -Va --nofiles --nodigest --nosignature 2>&1 | grep -q "Unsatisfied"'

# Test tools only, after the package's own install: desktop-file-validate, a system bus
# for pkaction, rpmspec for the %check run.
zypper -n -q in --no-recommends desktop-file-utils dbus-1-daemon rpm-build >/tmp/tools.log 2>&1 \
  || { echo "FAIL: test tools"; tail -20 /tmp/tools.log; exit 1; }

# Polkit action, as polkitd reads it.
mkdir -p /run/dbus
dbus-daemon --system --fork --nopidfile 2>/tmp/dbus.log || cat /tmp/dbus.log
/usr/lib/polkit-1/polkitd --no-debug >/tmp/polkitd.log 2>&1 &
for _ in $(seq 50); do pkaction >/dev/null 2>&1 && break; sleep 0.2; done
pkaction --action-id org.varanus.firstboot.setup --verbose >/tmp/pkaction.txt 2>&1
sed 's/^/INFO: pkaction: /' /tmp/pkaction.txt
# shellcheck disable=SC2329  # called indirectly via check
pk() { grep -Eq "$1" /tmp/pkaction.txt; }
check "pkaction: implicit active auth_admin_keep" pk '^ *implicit active: *auth_admin_keep$'
check "pkaction: implicit any no" pk '^ *implicit any: *no$'
check "pkaction: implicit inactive no" pk '^ *implicit inactive: *no$'
check "pkaction: exec.path is the root helper" \
  pk 'org.freedesktop.policykit.exec.path -> /usr/libexec/varanus-firstboot/root$'

# Desktop entries.
for f in /usr/share/applications/varanus-firstboot.desktop /etc/xdg/autostart/varanus-firstboot.desktop; do
  out=$(desktop-file-validate "$f" 2>&1); rc=$?
  [ -n "$out" ] && echo "INFO: $out"
  check "desktop-file-validate $f (no errors)" bash -c "[ $rc = 0 ] && ! grep -q 'error:' <<<\"\$1\"" _ "$out"
done
check "autostart entry runs --autostart" \
  grep -qx 'Exec=varanus-firstboot --autostart' /etc/xdg/autostart/varanus-firstboot.desktop
check "menu entry runs the window" \
  grep -qx 'Exec=varanus-firstboot' /usr/share/applications/varanus-firstboot.desktop

# The installed programs start from their installed paths.
check "root --help" quiet /usr/libexec/varanus-firstboot/root --help
check "varanus-firstboot --help" quiet env QT_QPA_PLATFORM=offscreen varanus-firstboot --help
# A user not in wheel: --autostart exits 0 with no window (no display needed).
check "--autostart as nobody exits 0" quiet setpriv --reuid=nobody --regid=nobody --clear-groups \
  env HOME=/tmp QT_QPA_PLATFORM=offscreen timeout 20 varanus-firstboot --autostart
check "no __pycache__ under /usr/share/varanus-firstboot" \
  test -z "$(find /usr/share/varanus-firstboot -name __pycache__)"

# The spec's %check on a copy of the installed files.
br=/tmp/br
mkdir -p "$br"
# Ghost files (the time zone marker) aren't on disk: left out.
rpm -ql varanus-firstboot | while read -r f; do
  [ -e "$f" ] || continue
  if [ -d "$f" ]; then mkdir -p "$br$f"; else mkdir -p "$br$(dirname "$f")"; cp -p "$f" "$br$f"; fi
done
# rpm 4.20 derives %{buildroot} from the build folder (a --define is ignored), so the
# expanded path is replaced.
rpmspec -P "$W/firstboot/varanus-firstboot.spec" 2>/dev/null |
  sed "s#[^ =\"']*/BUILDROOT#$br#g" |
  awk '/^%check/ {f = 1; next} /^%(files|pre|post|preun|postun)( |$)/ {f = 0} f' >/tmp/check.sh
check "%check section extracted" grep -q pinned_keys /tmp/check.sh
check "%check uses the copy" bash -c '! grep -q BUILDROOT /tmp/check.sh && grep -q "$1/usr" /tmp/check.sh' _ "$br"
# shellcheck disable=SC2329  # called indirectly via check
runcheck() { (cd /tmp && bash -e /tmp/check.sh) >/tmp/check.log 2>&1; }
check "%check passes on the installed files" runcheck
keys=$br/usr/share/varanus-firstboot/vendor-repos
mv "$keys"/nvidia/keys/*.asc /tmp/
check "%check fails with NVIDIA's key file removed" fails runcheck
sed 's/^/INFO: %check: /' /tmp/check.log | tail -2
mv /tmp/*.asc "$keys"/nvidia/keys/
cp "$keys"/nvidia/keys/*.asc "$keys"/packman/keys/
check "%check fails with an unpinned key file added" fails runcheck
sed 's/^/INFO: %check: /' /tmp/check.log | tail -2
exit $fail
