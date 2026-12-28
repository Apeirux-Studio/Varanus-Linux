#!/bin/bash
# SPDX-License-Identifier: MIT
# Experiment: what our ISO's installer does on a machine with several disks. Boots the ISO in a
# QEMU/KVM + OVMF VM with four disks shaped like a real desktop, then records which disk
# Agama's storage proposal takes with our image profile loaded, what it would delete, and what
# the storage page shows. No install is started.
#   Disks, in this order (vda..vdd), filled in a first boot of the live system:
#     vda 40G "data"     whole-disk btrfs, label "File Dump", one file (a data disk first)
#     vdb 40G "games"    GPT, one btrfs partition, label "Games"
#     vdc 30G "windows"  GPT: ESP (vfat, EFI/Microsoft/Boot/bootmgfw.efi), MSR, NTFS
#     vdd 40G "linux"    GPT: ESP (vfat) and btrfs, label "linux-root" (the disk to replace)
#   Second boot: the profile loads as on real hardware; then `agama config show`, the storage
#   API's answers, lsblk, and screenshots of the overview and the storage page.
# Inputs: ISO=build-out/vm/varanus-iso/<build>/varanus-installer*.iso, build-out/vm/ovmf/.
#   MEDIUM=usb boots the ISO from a USB stick (a qcow2 over the ISO, so the ISO is unchanged)
#   instead of a CD drive, as on most real machines.
# Usage: ISO=... [PORT=2224] [MEDIUM=cdrom|usb] [KEEP=1] tests/installer/disk-choice-exp.sh
# Logs and screenshots: build-out/vm/disk-choice/. Results: docs/research/installer.md
# "Several disks".
# shellcheck disable=SC2015  # the && || lines only echo or remove a file on failure
set -uo pipefail
{
cd "$(git rev-parse --show-toplevel)" || exit 1
ISO=${ISO:?set ISO to our ISO}
PORT=${PORT:-2224}
SB=${SECUREBOOT:-1}
MEDIUM=${MEDIUM:-cdrom}
W=build-out/vm/disk-choice
# shellcheck disable=SC2034  # read by tests/lib/vm.sh
MOKPW=unused
# shellcheck disable=SC1091  # sourced from the repo root
. tests/lib/vm.sh
[ -f "$ISO" ] || { echo "missing $ISO"; exit 1; }
if [ "$SB" = 1 ]; then
  code=$OVMF/ovmf-x86_64-ms-4m-code.bin vars=$OVMF/ovmf-x86_64-ms-4m-vars.bin
else
  code=$OVMF/ovmf-x86_64-4m-code.bin vars=$OVMF/ovmf-x86_64-4m-vars.bin
fi
DISKS=(data games windows linux)
boot_live() {
  local d drives=() medium
  for d in "${DISKS[@]}"; do drives+=(-drive "file=$W/$d.qcow2,if=virtio"); done
  if [ "$MEDIUM" = usb ]; then
    medium=(-device qemu-xhci -drive "if=none,id=stick,file=$W/stick.qcow2"
            -device "usb-storage,drive=stick,removable=on,bootindex=0")
  else
    medium=(-drive "file=$ISO,media=cdrom,readonly=on")
  fi
  cp "$vars" "$W/vars.bin"
  qemu-system-x86_64 -machine q35,accel=kvm -cpu host -smp 4 -m 6G \
    -drive if=pflash,format=raw,readonly=on,file="$code" \
    -drive if=pflash,format=raw,file="$W/vars.bin" \
    "${drives[@]}" \
    -drive file="$W/oemdrv.iso",if=virtio,format=raw,readonly=on \
    "${medium[@]}" \
    -nic user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:"$PORT"-:22 \
    -display none -vga std -serial file:"$W/serial.log" \
    -monitor unix:"$W/mon.sock",server,nowait \
    -daemonize -pidfile "$W/qemu.pid" || exit 1
  wait_ssh 2>/dev/null || wait_ssh || { echo "no ssh into the live system"; exit 1; }
  # As agama-vm-test.sh: wait for agama-autoinstall's "Configuration loaded" line.
  for _ in $(seq 90); do
    g "journalctl -b -u agama-autoinstall.service --no-pager | grep -q 'Configuration loaded from'" && break
    sleep 1
  done
}
trap stop_vm EXIT

rm -rf "$W" && mkdir -p "$W/oemdrv"
[ "$MEDIUM" = usb ] && qemu-img create -q -f qcow2 -b "$(realpath "$ISO")" -F raw "$W/stick.qcow2"
ssh-keygen -q -t ed25519 -N '' -f "$W/key"
for d in "${DISKS[@]}"; do
  size=40G; [ "$d" = windows ] && size=30G
  qemu-img create -q -f qcow2 "$W/$d.qcow2" "$size"
done
# OEMDRV profile: only a pre script that lets our key in (as agama-vm-test.sh), plus the
# varanus-post entry a user's profile repeats on our ISO.
python3 - "$W/key.pub" > "$W/oemdrv/autoinst.json" <<'EOF'
import json, sys
key = open(sys.argv[1]).read().strip()
pre = ("#!/bin/bash\ninstall -d -m700 /root/.ssh\n"
       f"echo '{key}' > /root/.ssh/authorized_keys\nchmod 600 /root/.ssh/authorized_keys\n"
       "systemctl start sshd.service\n")
print(json.dumps({"scripts": {"pre": [{"name": "test-ssh", "content": pre}],
                              "post": [{"name": "varanus-post", "chroot": False,
                                        "url": "file:///usr/libexec/varanus-installer/varanus-post.sh"}]}}))
EOF
xorriso -as mkisofs -quiet -V OEMDRV -J -R -o "$W/oemdrv.iso" "$W/oemdrv" 2>/dev/null

echo "== boot 1: fill the disks ($(basename "$ISO"), medium: $MEDIUM, secure boot: $SB)"
boot_live
g "lsblk -dno NAME,SIZE,SERIAL; command -v sgdisk parted mkfs.btrfs mkfs.vfat mkfs.ntfs mkntfs" > "$W/tools.log" 2>&1
cat "$W/tools.log"
g 'bash -s' > "$W/fill.log" 2>&1 <<'EOF'
set -x
mkfs.btrfs -q -f -L "File Dump" /dev/vda && mount /dev/vda /mnt && echo keep > /mnt/data.txt && umount /mnt
parted -s /dev/vdb mklabel gpt mkpart games btrfs 1MiB 100% && udevadm settle && mkfs.btrfs -q -f -L Games /dev/vdb1
parted -s /dev/vdc mklabel gpt mkpart EFI fat32 1MiB 101MiB set 1 esp on \
  mkpart msr 101MiB 117MiB set 2 msftres on mkpart basic ntfs 117MiB 100% && udevadm settle
mkfs.vfat -F 32 -n SYSTEM /dev/vdc1 && mount /dev/vdc1 /mnt && mkdir -p /mnt/EFI/Microsoft/Boot \
  && echo fake > /mnt/EFI/Microsoft/Boot/bootmgfw.efi && umount /mnt
if command -v mkfs.ntfs >/dev/null; then mkfs.ntfs -Q -F -L Windows /dev/vdc3; else echo "no mkfs.ntfs: vdc3 left without a filesystem"; fi
parted -s /dev/vdd mklabel gpt mkpart ESP fat32 1MiB 301MiB set 1 esp on mkpart root btrfs 301MiB 100% \
  && udevadm settle && mkfs.vfat -F 32 /dev/vdd1 && mkfs.btrfs -q -f -L linux-root /dev/vdd2
sync
lsblk -o NAME,SIZE,FSTYPE,LABEL,PARTLABEL
EOF
tail -12 "$W/fill.log"
g "poweroff" 2>/dev/null; for _ in $(seq 30); do [ -f "$W/qemu.pid" ] && kill -0 "$(cat "$W/qemu.pid")" 2>/dev/null || break; sleep 1; done
stop_vm

echo "== boot 2: the installer as a user meets it"
boot_live
sleep 20   # let the storage proposal settle after the profile load
g "lsblk -o NAME,SIZE,RM,RO,TRAN,TYPE,FSTYPE,LABEL,PARTLABEL" > "$W/lsblk.log" 2>&1
g "agama config show" > "$W/config.json" 2>&1
g "journalctl -b -u varanus-installer-profile.service -u agama-autoinstall.service --no-pager" > "$W/load-profile.log" 2>&1
echo "  agama: $(g "rpm -q agama agama-web-ui | tr '\n' ' '")"
echo "-- storage in the loaded config:"; python3 -c 'import json,sys; print(json.dumps(json.load(open(sys.argv[1])).get("storage"), indent=1))' "$W/config.json" 2>&1 | head -30
# The storage API, as the web UI reads it: the routes its bundle names.
g 'grep -rhoE "/api/(v2/)?storage[A-Za-z0-9_/.-]*" /usr/share/agama/web_ui/ 2>/dev/null | sort -u' > "$W/api-routes.txt"
g 'grep -rhoE "\"/storage[A-Za-z0-9_/:-]*\"" /usr/share/agama/web_ui/ 2>/dev/null | sort -u' > "$W/ui-routes.txt"
echo "-- storage API routes in the web UI: $(tr '\n' ' ' < "$W/api-routes.txt")"
echo "-- storage UI routes: $(tr '\n' ' ' < "$W/ui-routes.txt")"
mkdir -p "$W/api"
for r in /api/system /api/proposal /api/config /api/storage/devices/system /api/storage/devices/result \
         /api/storage/proposal/actions /api/storage/actions /api/storage/config_model /api/storage/proposal/settings \
         $(grep -vE '[:{}]' "$W/api-routes.txt"); do
  f="$W/api/$(echo "${r#/api/}" | tr '/' '_').json"
  g "curl -sfk -H \"Authorization: Bearer \$(cat /run/agama/token)\" http://localhost$r" > "$f" 2>/dev/null \
    && echo "  $r: $(wc -c < "$f") bytes" || rm -f "$f"
done
shot overview
cat > "$W/firefox-tab.sh" <<'EOF2'
#!/bin/bash
# Opens $1 in a new tab of the kiosk's running Firefox, with its environment and profile.
pid=$(pgrep -o -x firefox) || { echo "no firefox running"; exit 1; }
prof=$(tr '\0' '\n' < "/proc/$pid/cmdline" | sed -n '/^--profile$/{n;p}')
mapfile -d '' envs < "/proc/$pid/environ"
cd / && exec env -i "${envs[@]}" /usr/lib64/firefox/firefox --profile "$prof" --new-tab "$1"
EOF2
gput "$W/firefox-tab.sh" && g "bash /root/firefox-tab.sh 'http://localhost/#/storage'" > "$W/firefox-remote.log" 2>&1 \
  || echo "  NOTE Firefox remote command failed: $(tail -2 "$W/firefox-remote.log")"
sleep 12; shot storage
for f in "$W"/*.ppm; do magick "$f" "${f%.ppm}.png" 2>/dev/null && rm -f "$f"; done
echo "== done: config $W/config.json, API answers $W/api/, screenshots $W/overview.png $W/storage.png"
[ "${KEEP:-0}" = 1 ] && { trap - EXIT; echo "  KEEP=1: VM left running on port $PORT"; }
exit 0
}
