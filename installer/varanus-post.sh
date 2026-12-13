#!/bin/bash
# SPDX-License-Identifier: MIT
# Agama post-install script (chroot: false) of the Varanus installer: runs in the installer
# after the packages are in; the new system is mounted at /mnt. load-profile puts it into
# Agama's config (decisions.md "Installer", "kernel-cachyos MOK enrollment"):
#   1. read the first user from Agama's config, as the web UI leaves it
#   2. add that user to the gamemode and lact groups
#   3. queue the kernel-cachyos MOK cert with the user's password (only with Secure Boot on)
#      and tell the user about the MokManager screen (an Agama question, in the background)
#   4. remove the selinux pattern packages the product selects for Agama's sake
#   5. set the default boot kernel with varanus-secureboot (kernel-default until the cert is enrolled)
# The password is never printed: the log only says whether it was readable.
exec >/var/log/varanus-post.log 2>&1
echo "== varanus-post $(date -Is)"
cfg=$(agama config show) || { echo "RESULT config-show FAIL"; exit 0; }
user=$(jq -r '.user.userName // empty' <<<"$cfg")
hashed=$(jq -r '.user.hashedPassword // false' <<<"$cfg")
pw=$(jq -r '.user.password // empty' <<<"$cfg")
echo "RESULT user=$user hashedPassword=$hashed password_readable=$([ -n "$pw" ] && echo yes || echo no)"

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

# 5. Default boot kernel (decisions.md "Default boot kernel"). varanus-secureboot's file
# trigger only starts its unit on a running systemd, and a package trigger is too early
# anyway: Agama writes the bootloader config in its finishing step, after the packages
# (checked 2026-12-12). So nothing sets the default, and GRUB boots the kernel that sorts
# highest. Run the rule in the target here: with the cert only pending it picks
# kernel-default, and the unit moves to kernel-cachyos at the first boot after enrollment.
# mokutil needs efivarfs, rpm and findmnt need /proc and /dev.
bound=()
for d in proc sys dev; do
  mountpoint -q "/mnt/$d" || { mount --rbind "/$d" "/mnt/$d" && mount --make-rslave "/mnt/$d" && bound+=("$d"); }
done
echo "-- default: $(chroot /mnt varanus-secureboot default 2>&1 | tr '\n' ' ')"
for d in "${bound[@]}"; do umount -R "/mnt/$d"; done
echo "RESULT default boot entry: $(grep -h saved_entry /mnt/boot/grub2/grubenv 2>/dev/null || echo none)"

# 4. SELinux: Agama writes security=selinux only when the "selinux" pattern is selected
# (agama-manager set_selinux_config), so the product selects it. decisions.md "Patterns and
# recommends" wants no patterns installed: drop the pattern packages, which leaves their
# contents (all Required by varanus-base) in place.
echo "-- selinux: $(grep -h '^GRUB_CMDLINE_LINUX_DEFAULT' /mnt/etc/default/grub); $(grep -h '^SELINUX=' /mnt/etc/selinux/config 2>/dev/null || echo no-config)"
echo "-- selinux: relabel flag: $(for f in /mnt/.autorelabel /mnt/etc/selinux/.autorelabel; do [ -e "$f" ] && printf '%s ' "$f"; done)"
chroot /mnt rpm -e patterns-base-selinux patterns-base-minimal_base \
  && echo "RESULT selinux pattern packages removed" || echo "RESULT selinux pattern removal FAIL"
exit 0
