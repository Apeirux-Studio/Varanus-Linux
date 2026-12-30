#!/bin/bash
# SPDX-License-Identifier: MIT
# Experiment for varanus-repos (openspec/changes/archive/2026-12-24-add-release-package task 4.1, design D6):
# 1. A `ris` service (repoindex.xml under /usr/share/zypp/local/service/) whose repo URL uses a
#    /etc/zypp/vars.d/ variable: is it expanded when the service writes the .repo file, or kept,
#    and does a changed variable move the repo (at once, or after `zypper refs`)?
# 2. The repo key as a gpgkey=file:// URL to /usr/lib/rpm/gnupg/keys/: does the first
#    `zypper -n refresh` trust it with no question, or must %post `rpm --import` it first?
# 3. Control: a repo signed by another key still fails with that gpgkey line.
# 4. Can the package import the key itself: `rpm --import` from %post, from %posttrans, and
#    `rpmkeys --import` from %post, in a package installed by zypper (rpm's lock is held)?
# Offline after the first package install: local repos signed with throwaway GPG keys stand in
# for the OBS project's repos and key. Run from the repo root:
#   docker run --rm --security-opt label=disable -v "$PWD/tests/repos:/t:ro" opensuse/tumbleweed bash /t/service-test.sh
set -uo pipefail
zypper -n -q --gpg-auto-import-keys ref >/dev/null
zypper -n -q in -y --no-recommends rpm-build createrepo_c gpg2 >/dev/null 2>&1 ||
  { echo "[setup] -> FAIL: tools"; exit 1; }
# From here on, the stock repos are out of the way: every refresh below is our service's only.
zypper -n -q mr -d --all >/dev/null

export GNUPGHOME=/g; mkdir -m700 /g
# key <name>: a throwaway signing key with no passphrase; prints its fingerprint.
key() {
  gpg -q --batch --passphrase '' --quick-gen-key "$1 <$1@example.invalid>" rsa2048 sign never 2>/dev/null
  gpg --with-colons --list-keys "$1" | awk -F: '/^fpr/ {print $10; exit}'
}
obs=$(key obs-standin); other=$(key other)
# The file name as openSUSE-build-key names its keys: gpg-pubkey-<id>-<created, hex>.asc.
created=$(gpg --with-colons --list-keys "$obs" | awk -F: '/^pub/ {print $6; exit}')
keyfile=/usr/lib/rpm/gnupg/keys/gpg-pubkey-$(tr 'A-F' 'a-f' <<<"${obs: -8}")-$(printf '%08x' "$created").asc
gpg --armor --export "$obs" > "$keyfile"
rpmid=$(basename "$keyfile" .asc)

# repo <dir> <package> <signing fpr>: a createrepo_c repo with one signed noarch package and
# repomd.xml signed by that key, as OBS publishes (repomd.xml.asc, repomd.xml.key).
repo() {
  local d=$1 n=$2 fpr=$3
  mkdir -p /b/SPECS "$d"
  printf 'Name: %s\nVersion: 1\nRelease: 0\nSummary: test\nLicense: MIT\nBuildArch: noarch\n%%description\ntest\n%%files\n' \
    "$n" > "/b/SPECS/$n.spec"
  rpmbuild -bb -D '_topdir /b' -D "_rpmdir $d" "/b/SPECS/$n.spec" >/dev/null 2>&1 &&
    rpmsign --addsign -D "_gpg_name $fpr" "$d"/noarch/"$n"-*.rpm >/dev/null 2>&1 &&
    createrepo_c -q "$d" &&
    gpg -q --batch -u "$fpr" --armor --detach-sign -o "$d/repodata/repomd.xml.asc" "$d/repodata/repomd.xml" &&
    gpg --armor --export "$fpr" > "$d/repodata/repomd.xml.key" && return 0
  echo "[setup] -> FAIL: repo $d"; exit 1
}
repo /srv/x86_64_v3/core hello-v3 "$obs"
repo /srv/x86_64_v4/core hello-v4 "$obs"
repo /srv/x86_64_v3/foreign hello-foreign "$other"

echo x86_64_v3 > /etc/zypp/vars.d/varanus_repo_dir
svc=/usr/share/zypp/local/service/varanus
mkdir -p "$svc/repo"
cat > "$svc/repo/repoindex.xml" <<EOF
<repoindex ttl="0">
<repo url="dir:/srv/\${varanus_repo_dir}/core" gpgkey="file://$keyfile"
    alias="core" name="Varanus Core" enabled="true" autorefresh="true"/>
<repo url="dir:/srv/\${varanus_repo_dir}/foreign" gpgkey="file://$keyfile"
    alias="foreign" name="Signed by another key" enabled="false" autorefresh="true"/>
</repoindex>
EOF

# Same commands as openSUSE-repos-Tumbleweed's %posttrans.
if ! { zypper -n -q addservice "$svc" varanus >/dev/null 2>&1 && zypper -n -q refresh-services >/dev/null 2>&1; }; then
  echo "[setup] -> FAIL: addservice"; exit 1
fi
f=/etc/zypp/repos.d/varanus:core.repo
echo "[service] -> repos of the service: $(zypper -n --no-refresh lr 2>/dev/null | grep -o 'varanus:[a-z]*' | sort -u | tr '\n' ' ')"
echo "[variable in file] -> $(grep '^baseurl' "$f")"
echo "[variable in lr -u] -> $(zypper -n --no-refresh lr -u varanus:core 2>/dev/null | sed -n 's/^URI *: *//p')"
echo "[repo file] -> $(grep -v '^#' "$f" | grep -v '^$' | tr '\n' ' ')"

# 2. The key: in /usr/lib/rpm/gnupg/keys only, not in the rpm database.
rpm -q "$rpmid" >/dev/null 2>&1 && echo "[key before] -> in rpm db (unexpected)" || echo "[key before] -> not in rpm db"
out=$(zypper -n ref varanus:core 2>&1); rc=$?
echo "[first refresh, key file only] -> exit $rc; question: $(grep -c -i 'trust' <<<"$out"); $(grep -i -m1 'trust\|signature\|key' <<<"$out" | tr -s ' ')"
rpm -q "$rpmid" >/dev/null 2>&1 && echo "[key after] -> in rpm db" || echo "[key after] -> not in rpm db"
grep -i -B2 -A12 'new repository or package signing key' <<<"$out" | sed 's/^/    | /' | grep -v '^    | *$'

# Clean slate for the import case: remove the repo's cache and any key the refresh took.
zypper -n -q clean -a >/dev/null 2>&1; rm -rf /var/cache/zypp/raw/varanus:core
rpm -q "$rpmid" >/dev/null 2>&1 && rpm -e "$rpmid"
rpm --import "$keyfile"
out=$(zypper -n ref -f varanus:core 2>&1); rc=$?
echo "[refresh after rpm --import] -> exit $rc; question: $(grep -c -i 'trust' <<<"$out")"
out=$(zypper -n in hello-v3 2>&1); rc=$?
echo "[install from the repo] -> exit $rc; question: $(grep -c -i 'trust\|signature verification' <<<"$out"); $(rpm -q hello-v3)"

# 1b. Change the variable: is the repo moved at once, or only after a service refresh?
echo x86_64_v4 > /etc/zypp/vars.d/varanus_repo_dir
echo "[variable changed, lr -u] -> $(zypper -n --no-refresh lr -u varanus:core 2>/dev/null | sed -n 's/^URI *: *//p')"
zypper -n -q refresh-services >/dev/null 2>&1
echo "[variable changed, after refs] -> $(zypper -n --no-refresh lr -u varanus:core 2>/dev/null | sed -n 's/^URI *: *//p'); file: $(grep '^baseurl' "$f")"
out=$(zypper -n ref varanus:core 2>&1); rc=$?
echo "[variable changed, refresh] -> exit $rc; hello-v4 available: $(zypper -n --no-refresh se -x hello-v4 >/dev/null 2>&1 && echo yes || echo no)"
echo x86_64_v3 > /etc/zypp/vars.d/varanus_repo_dir
# 1c. Is /usr/etc/zypp/vars.d/ read too (a vendor location, as for zypp.conf.d)?
mkdir -p /usr/etc/zypp/vars.d && echo usrvalue > /usr/etc/zypp/vars.d/varanus_usr_test
# shellcheck disable=SC2016  # the variable is for zypper to expand
zypper -n -q ar -d 'dir:/srv/${varanus_usr_test}/x' usrtest >/dev/null 2>&1
echo "[variable in /usr/etc/zypp/vars.d] -> $(zypper -n --no-refresh lr -u usrtest 2>/dev/null | sed -n 's/^URI *: *//p')"
zypper -n -q rr usrtest >/dev/null 2>&1

# 3. Control: a repo signed by another key, same gpgkey line, our key trusted.
zypper -n -q mr -e varanus:foreign >/dev/null 2>&1
out=$(zypper -n ref varanus:foreign 2>&1); rc=$?
echo "[foreign-signed repo] -> exit $rc; question: $(grep -c -i 'trust' <<<"$out"); $(grep -i -m1 'other\|reject\|trust' <<<"$out" | tr -s ' ')"
grep -q other <<<"$(rpm -qa gpg-pubkey --qf '%{SUMMARY}\n')" && echo "[foreign key] -> imported (bad)" || echo "[foreign key] -> not imported"

# 4. Importing from the package's own scriptlets, installed by zypper (key removed first).
# imp <name> <section> <command>: a package whose <section> runs <command> on the key file.
rpm -q "$rpmid" >/dev/null 2>&1 && rpm -e "$rpmid"
mkdir -p /imp
imp() {
  printf 'Name: %s\nVersion: 1\nRelease: 0\nSummary: test\nLicense: MIT\nBuildArch: noarch\n%%description\ntest\n%%%s\n%s %s; echo "%s: exit $?" >> /imp/result\n%%files\n' \
    "$1" "$2" "$3" "$keyfile" "$1" > "/b/SPECS/$1.spec"
  rpmbuild -bb -D '_topdir /b' -D '_rpmdir /imp' "/b/SPECS/$1.spec" >/dev/null 2>&1 || echo "[setup] -> FAIL: $1"
}
imp imp-post post 'rpm --import'
imp imp-posttrans posttrans 'rpm --import'
imp imp-rpmkeys post 'rpmkeys --import'
createrepo_c -q /imp
zypper -n -q ar -G /imp imp >/dev/null 2>&1
for p in imp-post imp-posttrans imp-rpmkeys; do
  out=$(timeout 120 zypper -n --no-gpg-checks in "$p" 2>&1); rc=$?
  r=$(grep "^$p:" /imp/result 2>/dev/null | tail -1)
  echo "[$p] -> zypper exit $rc; scriptlet ${r:-did not report}; key in rpm db: $(rpm -q "$rpmid" >/dev/null 2>&1 && echo yes || echo no)$(grep -i -m1 'lock\|error' <<<"$out" | sed 's/^/; /')"
  rpm -q "$rpmid" >/dev/null 2>&1 && rpm -e "$rpmid"
done

# 5. openSUSE-build-key's importer (its timer's service), run by hand after zypper exits, as
# the timer would: does it take our key from /usr/lib/rpm/gnupg/keys/? Systemd and the timer
# itself are not in a container: the VM install (task 6.1) checks that part.
out=$(/usr/sbin/import-openSUSE-build-key 2>&1); rc=$?
echo "[build-key importer] -> exit $rc; key in rpm db: $(rpm -q "$rpmid" >/dev/null 2>&1 && echo yes || echo no); $(grep -c Importing <<<"$out") imported ($(grep -o 'gpg-pubkey-[0-9a-f-]*' <<<"$out" | tr '\n' ' '))"
out=$(zypper -n ref -f varanus:core 2>&1); rc=$?
echo "[refresh after importer] -> exit $rc; question: $(grep -c -i 'trust' <<<"$out")"
