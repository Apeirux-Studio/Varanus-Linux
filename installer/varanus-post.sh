#!/bin/bash
# SPDX-License-Identifier: MIT
# Agama post-install script (chroot: false) of the Varanus installer: runs in the installer
# after the packages are in; the new system is mounted at /mnt. load-profile puts it into
# Agama's config (decisions.md "Installer", "kernel-cachyos MOK enrollment"):
#   1. read the first user from Agama's config, as the web UI leaves it
#   1b. with no time zone picked, write the marker that makes Varanus Setup offer one
#   2. add that user to the gamemode and lact groups
#   3. queue the kernel-cachyos MOK cert with the user's password (only with Secure Boot on)
#      and tell the user about the MokManager screen (an Agama question, in the background)
#   4. remove the selinux pattern packages the product selects for Agama's sake
#   4b. flat GRUB menu, recovery entries with nomodeset (grub-menu), grub.cfg rebuilt
#   4c. remove the plain Varanus repo files Agama writes from the profile: the varanus
#      service (varanus-repos) has the same repos (before step 6, which runs zypper)
#   5. set the default boot kernel with varanus-secureboot (kernel-default until the cert is enrolled)
#   6. install the vendor apps (Brave) the user picked in the software step from their
#      vendors' repos, with keys from the ISO, and tell the user if that fails; then remove
#      the Varanus pattern packages, keeping their apps
#   6d. install the optimized library copies (varanus-hwcaps) for the CPU
# The password is never printed: the log only says whether it was readable.
exec >/var/log/varanus-post.log 2>&1
echo "== varanus-post $(date -Is)"
cfg=$(agama config show) || { echo "RESULT config-show FAIL"; exit 0; }
user=$(jq -r '.user.userName // empty' <<<"$cfg")
hashed=$(jq -r '.user.hashedPassword // false' <<<"$cfg")
pw=$(jq -r '.user.password // empty' <<<"$cfg")
echo "RESULT user=$user hashedPassword=$hashed password_readable=$([ -n "$pw" ] && echo yes || echo no)"

# 1b. Time zone (decisions.md "Time zone"; openspec change add-timezone-offer, design.md D1).
# Agama never guesses the zone: unless the user picks one, the system gets its hardcoded
# Europe/Berlin. After the install the config holds l10n.timezone only when a zone was picked,
# the default too (docs/research/installer.md "Time zone"). With none, write the zone the
# target's /etc/localtime links to (a relative link into zoneinfo/, already there when this
# runs) as the marker; Varanus Setup offers the time zone while the system's zone is still
# that one. No readable link: Agama's default. A picked zone writes nothing.
marker=/mnt/var/lib/varanus-firstboot/timezone-default
if picked=$(jq -re '.l10n.timezone // empty' <<<"$cfg"); then
  echo "RESULT timezone picked: $picked, no marker"
else
  link=$(readlink /mnt/etc/localtime 2>/dev/null)
  zone=
  [[ $link == *zoneinfo/* ]] && { zone=${link#*zoneinfo/}; zone=${zone%/}; }
  how="from /mnt/etc/localtime"
  [ -n "$zone" ] || { zone=Europe/Berlin how="fallback, link: ${link:-none}"; }
  if install -d -m 0755 "${marker%/*}" && printf '%s\n' "$zone" >"$marker" && chmod 0644 "$marker"; then
    echo "RESULT timezone not picked: marker $zone ($how)"
  else
    echo "RESULT timezone not picked: marker FAIL"
  fi
fi

# /proc, /sys and /dev in the target, for chrooted tools and package scriptlets (steps 5, 6).
bound=()
bind_target() {
  bound=()
  for d in proc sys dev; do
    mountpoint -q "/mnt/$d" || { mount --rbind "/$d" "/mnt/$d" && mount --make-rslave "/mnt/$d" && bound+=("$d"); }
  done
}
unbind_target() {
  for d in "${bound[@]}"; do umount -R "/mnt/$d" || echo "-- umount /mnt/$d FAIL"; done
}

# The installer's own usermod, run on the target with -R: with onlyRequired the target may
# have no shadow package (no usermod), as seen 2026-12-10.
for t in usermod passwd; do
  echo "-- target has $t: $(chroot /mnt sh -c "command -v $t" || echo no)"
done
for grp in gamemode lact; do
  if chroot /mnt getent group "$grp" >/dev/null; then
    usermod -R /mnt -aG "$grp" "$user" && echo "RESULT group $grp added" || echo "RESULT group $grp usermod-failed"
  else
    echo "RESULT group $grp missing"
  fi
done

# Only with Secure Boot on. With it off, shim still shows MokManager ("Press any key",
# 10 s) at the next boot and drops the request when nobody answers (Build14.3, 2026-12-13):
# a blue screen for nothing. If the user turns Secure Boot on later, varanus-secureboot's
# login notification asks them to enroll. Same states as varanus-secureboot's sb_state.
sb=$(mokutil --sb-state 2>&1)
echo "-- MOK: SecureBoot state: $(tr '\n' ' ' <<<"$sb")"
case $sb in
  *"validation is disabled in shim"*) sb_on=false ;;
  *"SecureBoot enabled"*) sb_on=true ;;
  *) sb_on=false ;;
esac
echo "-- MOK: pending before: $(mokutil --list-new 2>&1 | grep -c 'Subject:')"
cert=$(chroot /mnt rpm -ql kernel-cachyos | grep '^/etc/uefi/certs/.*\.crt$' | head -1)
echo "-- MOK: kernel-cachyos cert: ${cert:-none}"
if [ "$sb_on" = false ]; then
  echo "RESULT mok import skipped: Secure Boot off"
elif [ -n "$cert" ] && [ -n "$pw" ] && [ "$hashed" = false ]; then
  if printf '%s\n%s\n' "$pw" "$pw" | mokutil --ignore-keyring --import "/mnt$cert"; then
    echo "RESULT mok import via stdin ok"
  else
    # Fallback: mokutil's own SHA-512 crypt hash, which MokManager checks
    h=$(mktemp); mokutil --generate-hash="$pw" >"$h" \
      && mokutil --ignore-keyring --import "/mnt$cert" --hash-file "$h" \
      && echo "RESULT mok import via hash-file ok" || echo "RESULT mok import FAIL"
    rm -f "$h"
  fi
fi
pending=$(mokutil --list-new 2>&1 | grep -c 'Subject:')
echo "-- MOK: pending after: $pending"

# 3b. Tell the user about MokManager before they reboot (decisions.md "kernel-cachyos MOK
# enrollment"). An Agama question shows as a dialog in the web UI. It is asked in the
# background: `agama questions ask` waits for the answer, and an unattended install has
# nobody to give one (with questions.policy "auto" Agama answers it at once). The dialog
# stays up until the user presses OK; then the CLI deletes the question.
if [ "$sb_on" = true ] && [ "$pending" -gt 0 ]; then
  notice=$(jq -n '{
    class: "varanusMokNotice",
    text: ("Secure Boot is on, so one more step is needed when the computer restarts. "
      + "A blue screen will say \"Press any key to perform MOK management\". Press a key "
      + "within 10 seconds, choose Enroll MOK, Continue and Yes, type the password of "
      + "your user account, then choose Reboot. That screen may use a US keyboard layout."),
    data: {details: ("This lets Varanus start its gaming kernel with Secure Boot on. If you "
      + "miss the screen, Varanus starts with its standard kernel instead, and you can "
      + "repeat this step later with: sudo varanus-secureboot")},
    actions: [{id: "ok", label: "OK"}],
    defaultAction: "ok"}')
  setsid -f agama questions ask <<<"$notice" >/var/log/varanus-mok-notice.log 2>&1 \
    && echo "RESULT mok notice asked" || echo "RESULT mok notice FAIL"
fi
echo "-- boot: $(grep -h '^GRUB_DEFAULT' /mnt/etc/default/grub); grubenv: $(grep -h saved_entry /mnt/boot/grub2/grubenv 2>/dev/null || echo none)"

# 4b. Flat GRUB menu, recovery entries with nomodeset (decisions.md "GRUB menu"; openspec
# change add-flat-boot-menu, design.md D1, D2). Before step 5: varanus-secureboot reads
# grub.cfg to pick the entry id, and must see the flat layout. Agama has already written
# /etc/default/grub and grub.cfg (its finishing step runs before this script). A failure
# leaves Tumbleweed's submenu, which varanus-secureboot also handles.
if out=$(/usr/libexec/varanus-installer/grub-menu /mnt 2>&1); then
  bind_target
  if out=$(chroot /mnt update-bootloader --refresh 2>&1); then
    sub=$(grep -c '^submenu ' /mnt/boot/grub2/grub.cfg)
    rec=$(grep -c 'linux.* single nomodeset' /mnt/boot/grub2/grub.cfg)
    echo "RESULT grub menu: $(grep -hE '^GRUB_(DEFAULT|DISABLE_SUBMENU|CMDLINE_LINUX_RECOVERY)=' /mnt/etc/default/grub | tr '\n' ' ')submenus=$sub recovery_nomodeset=$rec"
  else
    echo "RESULT grub menu FAIL: update-bootloader --refresh: $(tail -3 <<<"$out" | tr '\n' ' ')"
  fi
  unbind_target
else
  echo "RESULT grub menu FAIL: $(tr '\n' ' ' <<<"$out")"
fi

# 5. Default boot kernel (decisions.md "Default boot kernel"). varanus-secureboot's file
# trigger only starts its unit on a running systemd, and a package trigger is too early
# anyway: Agama writes the bootloader config in its finishing step, after the packages
# (checked 2026-12-12). So nothing sets the default, and GRUB boots the kernel that sorts
# highest. Run the rule in the target here: with the cert only pending it picks
# kernel-default, and the unit moves to kernel-cachyos at the first boot after enrollment.
# mokutil needs efivarfs, rpm and findmnt need /proc and /dev.
bind_target
echo "-- default: $(chroot /mnt varanus-secureboot default 2>&1 | tr '\n' ' ')"
unbind_target
echo "RESULT default boot entry: $(grep -h saved_entry /mnt/boot/grub2/grubenv 2>/dev/null || echo none)"

# 4. SELinux: Agama writes security=selinux only when the "selinux" pattern is selected
# (agama-manager set_selinux_config), so the product selects it. decisions.md "Patterns and
# recommends" wants no patterns installed: drop the pattern packages, which leaves their
# contents (all Required by varanus-base) in place.
echo "-- selinux: $(grep -h '^GRUB_CMDLINE_LINUX_DEFAULT' /mnt/etc/default/grub); $(grep -h '^SELINUX=' /mnt/etc/selinux/config 2>/dev/null || echo no-config)"
echo "-- selinux: relabel flag: $(for f in /mnt/.autorelabel /mnt/etc/selinux/.autorelabel; do [ -e "$f" ] && printf '%s ' "$f"; done)"
chroot /mnt rpm -e patterns-base-selinux patterns-base-minimal_base \
  && echo "RESULT selinux pattern packages removed" || echo "RESULT selinux pattern removal FAIL"

# 4c. Varanus repos (openspec/changes/archive/2026-12-24-add-release-package design.md D7,
# openspec/changes/archive/2026-12-26-add-release-flow design.md D7; spec update-repos).
# Agama writes the profile's extraRepositories (varanus-release; varanus-core, -gaming, -kernel
# before add-release-flow) to the target as plain repo files, which no package owns. varanus-repos' %post moves aside the ones present
# when it is installed; this step removes those written later and the moved copies (on a fresh
# install they are the installer's, not the user's), with their caches. The service's own
# files (varanus:release.repo) have a service= line and stay. If the service is missing, the
# plain files stay, so the system still gets Varanus updates. The three older aliases stay in
# the list until an ISO built from :Release is published. Only these aliases: any
# other repo (a user's own, a test's varanus-local) stays. Before step 6: its zypper would
# refresh both copies.
echo "-- repos: $(for f in /mnt/etc/zypp/repos.d/*; do [ -e "$f" ] && printf '%s ' "${f##*/}"; done)"
if [ -s /mnt/etc/zypp/services.d/varanus.service ]; then
  n=0
  for a in varanus-release varanus-core varanus-gaming varanus-kernel; do
    for f in "/mnt/etc/zypp/repos.d/$a.repo" "/mnt/etc/zypp/repos.d/$a.repo.rpmsave"; do
      [ -f "$f" ] || continue
      grep -q '^service=' "$f" && continue
      rm -f "$f" && echo "-- repos: removed $f" && n=$((n + 1))
    done
    rm -rf "/mnt/var/cache/zypp/raw/$a" "/mnt/var/cache/zypp/solv/$a" "/mnt/var/cache/zypp/packages/$a"
  done
  echo "RESULT plain varanus repo files removed: $n; service repos: $(grep -lx 'service=varanus' /mnt/etc/zypp/repos.d/*.repo 2>/dev/null | wc -l)"
else
  echo "RESULT plain varanus repo files kept: no varanus service in the target"
fi

# 6a. Vendor apps (openspec/changes/archive/2026-12-17-add-brave/design.md D1, D3, D10; decisions.md "Brave
# install"). Agama never loads a vendor's repo, so no vendor's server can stop an install.
# Each folder in vendor-repos/ is one vendor repo: `pattern` (the marker pattern that picks
# it), the vendor's own .repo file, `keys/` (pinned by the package's %check), and
# `packages` (what to install). For a picked one, in this order:
#   - import its keys into the target's rpm database, so the first refresh trusts the
#     vendor's signature with no question and no key fetched from the network;
#   - add its .repo file to the target with `zypper addrepo -f`: from a local file zypper
#     writes autorefresh=0, and -f gives the file Brave's own `zypper addrepo <URL>` writes,
#     autorefresh=1, so the repo updates with the system (seen 2026-12-17,
#     docs/research/brave.md "Post script in a container");
#   - install its packages with zypper --root from this live system, which has the network,
#     within 15 minutes a try (a server that drops packets must not hold the install), in up
#     to 3 tries 60 s apart (openspec/changes/archive/2026-12-27-retry-vendor-install
#     design.md D2). Before a retry, every repo's cached MirrorCache list goes
#     (raw/<alias>/mirrorlist*): libzypp keeps one for repo.refresh.delay minutes, so a
#     retry would ask the same mirrors, and a fresh list can name one that has the file (docs/research/installer-app-selection.md
#     "Vendor install retry"). Tumbleweed's openSUSE:* aliases are the ones that matter; our
#     OBS repos come through the same MirrorCache, and a removed list costs one download.
#     --no-recommends: zypper --root may read this system's zypp.conf, not the target's. It is
#     an option of `install` and must follow it (before it, zypper exits 2).
# Any failure leaves the repo and keys on the target (the user picked the app) and ends in
# one notice naming the command to run after the restart. Not picked: the target must hold
# no repo and no key of that vendor; any found is removed.
vendor_dir=/usr/share/varanus-installer/vendor-repos
missing=()
# The target's package that provides pattern() = $1. rpm --whatprovides can't match a
# versioned capability ("pattern() = x" finds nothing), so list pattern() providers and match
# the value (seen 2026-12-17, tests/installer/vendor-post-test.sh).
pattern_pkg() {
  local n c v
  while read -r n c v; do
    [ "$c" = "pattern()" ] && [ "$v" = "$1" ] && { echo "$n"; return 0; }
  done < <(chroot /mnt rpm -q --whatprovides 'pattern()' --qf '[%{=NAME} %{PROVIDENAME} %{PROVIDEVERSION}\n]' 2>/dev/null)
  return 1
}
bind_target
for d in "$vendor_dir"/*/; do
  [ -f "$d/pattern" ] || continue
  alias=$(basename "$d")
  pat=$(tr -d '[:space:]' <"$d/pattern")
  mapfile -t pkgs < <(grep -Ev '^[[:space:]]*(#|$)' "$d/packages")
  mapfile -t fprs < <(grep -Ev '^[[:space:]]*(#|$)' "$d/fingerprints" | tr -d ' \t\r' | tr '[:upper:]' '[:lower:]')
  repofiles=("$d"*.repo)
  repofile=${repofiles[0]}
  if patpkg=$(pattern_pkg "$pat"); then
    echo "-- vendor $alias: picked ($pat): ${pkgs[*]}"
    ok=true try=
    if rpm --root /mnt --import "$d"/keys/*; then
      echo "-- vendor $alias: keys imported"
    else
      echo "-- vendor $alias: key import FAIL"; ok=false
    fi
    if zypper --root /mnt -n addrepo -f "$repofile"; then
      echo "-- vendor $alias: repo ${repofile##*/} added"
    else
      echo "-- vendor $alias: repo add FAIL"; ok=false
    fi
    if [ "$ok" = true ]; then
      # Judged by rpm -q, not the exit code: zypper exits 106 when another repo couldn't be
      # refreshed although the install went through.
      try=0 tries=3 done=false
      while [ "$try" -lt "$tries" ]; do
        try=$((try + 1))
        if [ "$try" -gt 1 ]; then
          sleep 60
          n=0
          for f in /mnt/var/cache/zypp/raw/*/mirrorlist*; do
            [ -e "$f" ] && rm -f "$f" && n=$((n + 1))
          done
          echo "-- vendor $alias: removed $n cached mirror list files"
        fi
        echo "-- vendor $alias: try $try of $tries"
        timeout 900 zypper --root /mnt -n install --no-recommends "${pkgs[@]}"
        rc=$?
        [ "$rc" = 124 ] && echo "-- vendor $alias: zypper stopped after 15 minutes"
        echo "-- vendor $alias: zypper exit $rc"
        chroot /mnt rpm -q "${pkgs[@]}" && { done=true; break; }
      done
      [ "$done" = true ] || ok=false
    fi
    if [ "$ok" = true ]; then
      echo "RESULT vendor $alias installed on try $try of $tries: ${pkgs[*]}"
    else
      app=$(chroot /mnt rpm -q --qf '%{SUMMARY}\n' "$patpkg" 2>/dev/null)
      missing+=("${app:-${pkgs[*]}}: sudo zypper install ${pkgs[*]}")
      echo "RESULT vendor $alias install FAIL${try:+ after $try tries}: repo and keys kept"
    fi
  else
    left=0
    for f in /mnt/etc/zypp/repos.d/*.repo; do
      grep -qxF "[$alias]" "$f" 2>/dev/null && rm -f "$f" && echo "-- vendor $alias: removed $f" && left=$((left + 1))
    done
    rm -rf "/mnt/var/cache/zypp/raw/$alias" "/mnt/var/cache/zypp/solv/$alias" \
      "/mnt/var/cache/zypp/packages/$alias"
    # rpm names a key gpg-pubkey-<last 8 hex digits of the fingerprint> (rpm 4) or the whole
    # fingerprint (rpm 6): match both.
    while read -r k v; do
      for f in "${fprs[@]}"; do
        if [ "$v" = "$f" ] || [ "$v" = "${f: -8}" ]; then
          chroot /mnt rpm -e "$k" && echo "-- vendor $alias: removed key $k" && left=$((left + 1))
        fi
      done
    done < <(chroot /mnt rpm -q gpg-pubkey --qf '%{NAME}-%{VERSION}-%{RELEASE} %{VERSION}\n' 2>/dev/null)
    echo "RESULT vendor $alias not picked: repo files and keys found and removed: $left"
  fi
done
# brave-keyring's %post starts a key updater in the background, which waits for rpm's lock
# and can run for minutes: don't leave it running in the target when Agama unmounts it
# (design.md "Risks"). Wait up to 120 s, then stop what is left (TERM, then KILL); the
# installed system's brave-keyring updates the keys again on its next update.
in_target() { for p in /proc/[0-9]*; do [ "$(readlink "$p/root" 2>/dev/null)" = /mnt ] && echo "${p#/proc/}"; done; }
for _ in $(seq 60); do
  mapfile -t pids < <(in_target)
  [ "${#pids[@]}" = 0 ] && break
  sleep 2
done
busy=$(for p in "${pids[@]}"; do cat "/proc/$p/comm" 2>/dev/null; done | sort -u | tr '\n' ' ')
echo "RESULT processes left in the target: ${busy:-none}"
if [ "${#pids[@]}" -gt 0 ]; then
  kill -TERM "${pids[@]}" 2>/dev/null
  sleep 5
  mapfile -t pids < <(in_target)
  [ "${#pids[@]}" -gt 0 ] && kill -KILL "${pids[@]}" 2>/dev/null
  echo "RESULT processes in the target stopped: ${busy}"
fi
unbind_target

# 6b. Tell the user about a picked vendor app that couldn't be installed (design.md D10), in
# the background as the MOK notice (3b).
if [ "${#missing[@]}" -gt 0 ]; then
  notice=$(printf '%s\n' "${missing[@]}" | jq -Rn '[inputs | split(": ")] as $m | {
    class: "varanusVendorNotice",
    text: ("Varanus is installed, but an app you picked could not be downloaded from its "
      + "publisher: " + ([$m[][0]] | join(", ")) + ". After the computer restarts and is "
      + "online, install it from a terminal with: " + ([$m[][1:] | join(": ")] | join("; "))),
    actions: [{id: "ok", label: "OK"}],
    defaultAction: "ok"}')
  setsid -f agama questions ask <<<"$notice" >/var/log/varanus-vendor-notice.log 2>&1 \
    && echo "RESULT vendor notice asked" || echo "RESULT vendor notice FAIL"
fi

# 6c. Varanus patterns (decisions.md "Brave install", "Patterns and recommends"): the choices
# in the software step are patterns-varanus-* packages. Remove them, so the installed system
# has no patterns. What a pattern pulls in is marked auto-installed, and once the pattern is
# gone zypper would list it as unneeded (docs/research/unpattern.md). So first take the
# packages each pattern requires out of AutoInstalled: they count as installed by the user,
# and their own dependencies stay required by them. A vendor app's marker (a pattern named in
# a vendor-repos/*/pattern file) is skipped: it requires the app's Tumbleweed dependencies, not
# the app (openspec/changes/archive/2026-12-27-retry-vendor-install design.md D3), and those
# stay auto-installed, required by the app, which zypper install (6a) already marked as
# installed by the user.
auto=/mnt/var/lib/zypp/AutoInstalled
mapfile -t pats < <(chroot /mnt rpm -qa --qf '%{NAME}\n' 'patterns-varanus-*' | sort)
echo "-- patterns: ${pats[*]:-none}"
markers=()
for d in "$vendor_dir"/*/; do
  [ -f "$d/pattern" ] || continue
  m=$(pattern_pkg "$(tr -d '[:space:]' <"$d/pattern")") && markers+=("$m")
done
echo "-- patterns: vendor markers: ${markers[*]:-none}"
if [ "${#pats[@]}" -gt 0 ]; then
  mapfile -t apps < <(
    for p in "${pats[@]}"; do
      printf '%s\n' "${markers[@]}" | grep -qxF "$p" && continue
      # A rich dependency, (a if b), gives its first package name.
      chroot /mnt rpm -q --requires "$p" | awk '$1 !~ /^rpmlib\(/ {sub(/^\(/, "", $1); print $1}' |
        while read -r cap; do chroot /mnt rpm -q --whatprovides "$cap" --qf '%{NAME}\n'; done
    done | grep -v '^no package provides' | sort -u)
  echo "-- patterns: apps: ${apps[*]:-none}"
  if [ -f "$auto" ] && [ "${#apps[@]}" -gt 0 ]; then
    grep -vxF -f <(printf '%s\n' "${apps[@]}") "$auto" >"$auto.varanus" || true
    cat "$auto.varanus" >"$auto" && rm -f "$auto.varanus" \
      && echo "RESULT pattern apps marked user-installed: ${apps[*]}" || echo "RESULT AutoInstalled edit FAIL"
  fi
  chroot /mnt rpm -e "${pats[@]}" \
    && echo "RESULT varanus pattern packages removed" || echo "RESULT varanus pattern removal FAIL"
fi

# 6d. Optimized library copies (openspec/changes/archive/2026-12-29-add-hwcaps-tool design.md D7; decisions.md
# "Optimized library copies"): Tumbleweed's <lib>-x86-64-vN copies come only through
# Supplements, which onlyRequires skips. The network from this live system, as in 6a: refresh
# the target's repos (zypp's cache under /mnt), let the target's varanus-hwcaps list the
# copies from that cache (no network), then install them. Each copy at the installed
# library's version-release (D3), so zypper doesn't update a library to fit a newer copy.
# Judged by the list afterwards; a failure never stops the install, and the copies are then
# listed after the first boot. A repo with no cache lists nothing, so an empty list after a
# failed refresh proves nothing: logged as unknown, not ok.
bind_target
if chroot /mnt sh -c 'command -v varanus-hwcaps' >/dev/null; then
  timeout 300 zypper --root /mnt -n refresh
  refresh=$?
  echo "-- hwcaps: zypper refresh exit $refresh"
  mapfile -t copies < <(chroot /mnt varanus-hwcaps --names)
  echo "-- hwcaps: missing ${#copies[@]}: ${copies[*]}"
  if [ "${#copies[@]}" -gt 0 ]; then
    want=()
    for c in "${copies[@]}"; do
      evr=$(chroot /mnt rpm -q --qf '%{EVR}' "${c%-x86-64-v*}") && want+=("$c = $evr")
    done
    timeout 900 zypper --root /mnt -n install --no-recommends "${want[@]}"
    rc=$?
    [ "$rc" = 124 ] && echo "-- hwcaps: zypper stopped after 15 minutes"
    echo "-- hwcaps: zypper exit $rc"
  fi
  mapfile -t left < <(chroot /mnt varanus-hwcaps --names)
  if [ "${#left[@]}" = 0 ] && [ "${#copies[@]}" = 0 ] && [ "$refresh" != 0 ]; then
    echo "RESULT hwcaps unknown: refresh exit $refresh and nothing listed"
  elif [ "${#left[@]}" = 0 ]; then
    echo "RESULT hwcaps ok: installed ${#copies[@]}"
  else
    echo "RESULT hwcaps FAIL: ${#left[@]} of ${#copies[@]} not installed: ${left[*]}"
  fi
else
  echo "RESULT hwcaps skipped: no varanus-hwcaps in the target"
fi
unbind_target

exit 0
