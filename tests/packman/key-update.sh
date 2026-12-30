#!/bin/bash
# SPDX-License-Identifier: MIT
# When a repo's signing key gets a later expiry date (same fingerprint), does zypper's refresh
# update the trusted copy by itself, before and after the old one has expired?
# Packman's key F887...1AFB expires 2027-03-31 and rpmkey-packman doesn't carry the current key.
# Run: docker run --rm --security-opt label=disable -v "$PWD/tests/packman:/t:ro" opensuse/tumbleweed bash /t/key-update.sh
# Results: docs/research/packman.md "Key renewal"
set -u
zypper -n -q in createrepo_c gpg2 gawk >/dev/null 2>&1 || { echo "!! tool install failed"; exit 1; }
export GNUPGHOME=/tmp/gnupg; mkdir -p "$GNUPGHOME"; chmod 700 "$GNUPGHOME"
now=$(date +%s)
ts() { date -u -d "@$1" +%Y%m%dT%H%M%S; }

# Expiry of the trusted copy of key <fpr> in the rpm database.
rpm_expiry() {
  local id=${1: -8}; id=${id,,}
  local key; key=$(rpm -q --qf '%{DESCRIPTION}' "gpg-pubkey-$id" 2>/dev/null) || { echo "not in rpm db"; return; }
  gpg --show-keys --with-colons <<<"$key" 2>/dev/null |
    awk -F: '/^pub/{print ($7=="" ? "never" : strftime("%Y-%m-%d", $7, 1)); exit}'
}
# Builds and signs repo <dir> with key <fpr>, signing at time <epoch> (also the revision).
publish() {
  rm -rf "$1/repodata"; createrepo_c -q --revision "$3" "$1"
  gpg -q --batch --yes --faked-system-time "$(ts "$3")!" -u "$2" --armor --detach-sign "$1/repodata/repomd.xml" 2>/dev/null
  gpg -q --batch --yes --armor --export "$2" > "$1/repodata/repomd.xml.key" 2>/dev/null
}
newkey() {  # newkey <name> <created epoch> <expiry from creation> -> fingerprint
  gpg -q --batch --passphrase '' --faked-system-time "$(ts "$2")!" \
    --quick-gen-key "$1 <$1@example.invalid>" rsa2048 sign "$3" 2>/dev/null
  gpg --with-colons --list-keys "$1@example.invalid" 2>/dev/null | awk -F: '/^fpr/{print $10; exit}'
}
extend() {  # extend <fpr> <new expiry>: new self-signature, same key and fingerprint
  gpg -q --batch --passphrase '' --pinentry-mode loopback --quick-set-expire "$1" "$2" 2>/dev/null
}
summary() { grep -iE 'key|expire|signature|error|fail|warn|retriev|trust|up to date' | sed 's/^/     | /' | head -12; }

# Case 1: trusted key valid (expires in 10 days), repo now publishes the extended key.
mkdir -p /srv/r1
A=$(newkey a "$now" 10d)
publish /srv/r1 "$A" "$now"
zypper -n -q ar -f file:///srv/r1 r1 >/dev/null
zypper -n --gpg-auto-import-keys ref r1 >/dev/null 2>&1
echo "[1 setup] key A trusted, expires $(rpm_expiry "$A")"
extend "$A" 2y; publish /srv/r1 "$A" "$now"
out=$(zypper -n ref -f r1 2>&1); rc=$?
echo "[1 extended, zypper -n ref -f] exit $rc -> trusted copy expires $(rpm_expiry "$A")"; summary <<<"$out"

# Case 2: trusted key already expired (created 20 days ago, valid 5 days); repo metadata was
# signed while it was valid. First refresh with the old key published, then with the extended one.
mkdir -p /srv/r2
then=$((now - 20*86400))
B=$(newkey b "$then" 5d)
publish /srv/r2 "$B" "$then"
gpg -q --batch --armor --export "$B" > /tmp/b.asc 2>/dev/null
rpm --import /tmp/b.asc && echo "[2 setup] expired key B trusted by rpm --import, expires $(rpm_expiry "$B")"
zypper -n -q ar -f file:///srv/r2 r2 >/dev/null
out=$(zypper -n ref -f r2 2>&1); rc=$?
echo "[2a expired key, nothing new published] exit $rc"; summary <<<"$out"
extend "$B" 2y; publish /srv/r2 "$B" "$now"
out=$(zypper -n ref -f r2 2>&1); rc=$?
echo "[2b extended key published, zypper -n ref -f] exit $rc -> trusted copy expires $(rpm_expiry "$B")"; summary <<<"$out"

# Case 3: as 1 but with a plain (not forced) refresh, as zypper dup's autorefresh does, after the
# repo's metadata changed (new revision).
mkdir -p /srv/r3
C=$(newkey c "$now" 10d)
publish /srv/r3 "$C" "$now"
zypper -n -q ar -f file:///srv/r3 r3 >/dev/null
zypper -n --gpg-auto-import-keys ref r3 >/dev/null 2>&1
extend "$C" 2y; publish /srv/r3 "$C" "$((now + 60))"
out=$(zypper -n ref r3 2>&1); rc=$?
echo "[3 extended, plain zypper -n ref] exit $rc -> trusted copy expires $(rpm_expiry "$C")"; summary <<<"$out"
echo "== libzypp $(rpm -q --qf '%{VERSION}' libzypp), zypper $(rpm -q --qf '%{VERSION}' zypper), rpm $(rpm -q --qf '%{VERSION}' rpm)"
