#!/bin/bash
# SPDX-License-Identifier: MIT
# Which text can reach the user from a zypper transaction: a zypp commit plugin (stderr, or
# /dev/tty) at COMMITEND, or an rpm %transfiletriggerin on /usr (docs/research/hwcaps.md
# "Reminder"). Mutates the container.
#   tools/tw bash -c "$(cat tests/hwcaps/reminder-channel.sh)"
# (Passed as an argument: on an SELinux host whose repo disk is unlabeled_t, a container
# can't read the bind mount.)
set -uo pipefail
cd /tmp || exit 1
d=$(mktemp -d)
zypper -q ref >/dev/null

# Commit plugin: ACK every frame; at COMMITEND write one marker per channel.
mkdir -p /usr/lib/zypp/plugins/commit
cat > /usr/lib/zypp/plugins/commit/zz-probe <<'EOF'
#!/bin/bash
while IFS= read -r -d '' frame; do
  cmd=${frame%%$'\n'*}
  if [[ $cmd == COMMITEND ]]; then
    echo "PROBE-PLUGIN-STDERR" >&2
    { echo "PROBE-PLUGIN-TTY" > /dev/tty; } 2>/dev/null
    logger -t zz-probe "PROBE-PLUGIN-LOGGER" 2>/dev/null
  fi
  printf 'ACK\n\n\0'
done
EOF
chmod 755 /usr/lib/zypp/plugins/commit/zz-probe

# Trigger package: echoes on stdout and stderr when any package puts files under /usr.
mkdir -p "$d"/{SPECS,RPMS}
cat > "$d/SPECS/probe.spec" <<'EOF'
Name: zz-trigger-probe
Version: 1
Release: 0
Summary: probe
License: MIT
BuildArch: noarch
%description
probe
%files
%transfiletriggerin -- /usr
echo "PROBE-TRIGGER-STDOUT"
echo "PROBE-TRIGGER-STDERR" >&2
EOF
rpmbuild -bb --define "_topdir $d" "$d/SPECS/probe.spec" >/dev/null 2>&1
rpm -i "$d"/RPMS/noarch/zz-trigger-probe-1-0.noarch.rpm
echo "[trigger probe installed] -> $(rpm -q zz-trigger-probe)"

# Pick two small packages not installed yet: one run without a terminal, one with a pty.
pk=(); for c in tree nano joe mc zip unzip; do rpm -q "$c" >/dev/null || pk+=("$c"); done
zypper -n in "${pk[0]}" > "$d/notty.out" 2>&1; echo "[zypper in, no tty] -> exit $?"
script -qec "zypper -n in ${pk[1]}" "$d/tty.out" >/dev/null 2>&1; echo "[zypper in, pty] -> exit $?"

for m in PLUGIN-STDERR PLUGIN-TTY TRIGGER-STDOUT TRIGGER-STDERR; do
  for f in notty tty; do
    if grep -q "PROBE-$m" "$d/$f.out"; then
      echo "[$m, $f] -> shown, after: $(grep -B1 "PROBE-$m" "$d/$f.out" | head -1 | tr -d '\r' | cut -c1-60)"
    else echo "[$m, $f] -> not shown"; fi
  done
done
echo "[plugin stderr in zypper.log] -> $(grep -c PROBE-PLUGIN-STDERR /var/log/zypper.log)"
echo "--- no-tty output tail:"; tail -6 "$d/notty.out"
echo "--- pty output tail:"; tail -6 "$d/tty.out" | tr -d "\r"
