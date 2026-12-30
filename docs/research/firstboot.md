# varanus-firstboot: tests of the first-boot helper (2026-12-22 to 2026-12-23)

Question: does `varanus-firstboot` (openspec change `add-first-boot-helper`) do on an installed
Varanus system what its specs say: open at the right logins, set up Packman's codecs and
NVIDIA's driver only on request and only with the pinned keys, wait for the signing
certificate under Secure Boot, and keep the switched packages on updates?

Background and the method it builds on: docs/research/packman.md (Packman, NVIDIA's repo, the
license, GPU detection). The queued-certificate finding: docs/research/secureboot.md "A queued
certificate, seen without root".

## Container tests (tasks 3.1 to 3.8)

Throwaway `opensuse/tumbleweed` containers, Recommends off. Run lines (from the repo root; each
script's header has the details):

```
python3 -I tests/varanus-firstboot/state-test.py -v     # or in the container, as ui-test
docker run --rm -v "$PWD:/w:ro" opensuse/tumbleweed bash -c \
  'zypper -n -q in python313-PyQt6 gpg2 >/dev/null && \
   QT_QPA_PLATFORM=offscreen python3 -I /w/tests/varanus-firstboot/ui-test.py -v'
docker run --rm -v "$PWD/firstboot:/src:ro" -v "$PWD/build-out/nvidia:/rpms:ro" \
  -v "$PWD/tests/varanus-firstboot:/t:ro" opensuse/tumbleweed bash /t/root-test.sh
docker run --rm -v "$PWD:/w:ro" opensuse/tumbleweed bash /w/tests/varanus-firstboot/install-test.sh
docker run --rm -v "$PWD/docs/user:/guide:ro" -v "$PWD/build-out/firstboot:/fb:ro" \
  -v "$PWD/build-out/secureboot:/sb:ro" -v "$PWD/build-out/nvidia:/rpms:ro" \
  -v "$PWD/tests/varanus-firstboot:/t:ro" opensuse/tumbleweed bash /t/guide-test.sh
```

Before them: `tools/local-build firstboot`, `tools/local-build secureboot` and
`tools/local-build nvidia`. Logs: `build-out/firstboot-tests/`.

| Test | Task | Covers | 2026-12-23, 0.1.3 |
|---|---|---|---|
| `state-test.py` | 3.2, 3.8 | GPU detection (sample sysfs trees), codecs set-up state from zypper's cache, license parsing, certificate flag, queued list and `MokNew` | 46 pass (1 skipped as root) |
| `ui-test.py` | 3.3, 3.8 | `--autostart` rules, offers, failure texts, license checkbox, waiting boxes, success texts (fake root helper) | 24 pass |
| `root-test.sh` | 3.1, 3.8 | Root helper: refusals, pinned keys, the codec switch, NVIDIA from a local repo, exit 9 when flagged, queued in `MokNew` or in the queued list | 51 pass |
| `install-test.sh` | 3.4 | The RPM with Requires only, polkit action, desktop entries, `%check` | 28 pass |
| `guide-test.sh` | 3.6 | Every command block of `docs/user/codecs-and-nvidia.md` | 103 pass |

Earlier counts, by version: docs in tasks.md 3.1 to 3.8.

## VM tests on an installed system (tasks 4.1 to 4.3)

The install disk: `tests/installer/agama-vm-test.sh` with the local packages, Secure Boot on:

```
MIRROR=1 LOCAL_RPMS="build-out/firstboot build-out/secureboot build-out/desktop-kde build-out/base" \
  tests/installer/agama-vm-test.sh > build-out/vm/agama-test-firstboot-0.1.3.out 2>&1
```

Then, in one VM (an overlay of that disk in `build-out/vm/firstboot/`):

```
KEEP=1 tests/varanus-firstboot/vm-test.sh > build-out/vm/firstboot.out 2>&1
tests/varanus-firstboot/vm-nvidia-test.sh > build-out/vm/firstboot-nvidia.out 2>&1
tests/varanus-firstboot/vm-update-test.sh > build-out/vm/firstboot-update.out 2>&1
```

About 2.5 hours in all. The Varanus repos come from the mirror `build-out/vm/varanus-mirror/`
of 2026-12-20 (kernel-cachyos 7.3.8); Tumbleweed, Packman and NVIDIA are live. Logins are real
SDDM logins; the window is read and pressed through AT-SPI, the polkit password goes in by
QEMU sendkey.

| Run | Task | Date, versions | Result |
|---|---|---|---|
| Install (`agama-vm-test.sh`) | disk | 2026-12-23, firstboot 0.1.3, secureboot 0.3.1 | 184 pass, 0 fail (boot1 look checks too, after `look-check.sh`'s wait for the panels) |
| `vm-test.sh` | 4.1 | 2026-12-22 (0.1.1), 2026-12-23 (0.1.2, 0.1.3) | 33 pass, 0 fail each |
| `vm-nvidia-test.sh` | 4.2, 3.7 | 2026-12-23, 0.1.2 | 57 pass, 5 fail: the window can't read `MokNew` (task 3.7) |
| `vm-nvidia-test.sh` | 4.2, 3.7 | 2026-12-23, 0.1.3 | 64 pass, 0 fail |
| `vm-update-test.sh` | 4.3 | 2026-12-23, 0.1.2 and 0.1.3 | 14 pass, 0 fail, but `zypper up` and `dup` had nothing to do (installed the same day) |
| `vm-update-test.sh` (`BOOT=1`) | 4.3 | 2026-12-23, 0.1.3, snapshot 20261222 | 14 pass, 0 fail: `up` upgraded 17 and added kernel-default 7.3.10 (no codec package), no vendor change; log `build-out/vm/firstboot-update-20261222.out` |
| `vm-update-test.sh` (`BOOT=1`) | 4.3 | 2026-12-23, 0.1.3, snapshot 20261222, Packman's FFmpeg rebuild | 14 pass, 0 fail: `up` upgraded Packman's 6 FFmpeg libraries `8.1.3-1699.10.pm.47` to `1699.12.pm.1`, all still Packman's; `dup` nothing; no vendor change; log `build-out/vm/firstboot-update-pm12.out` |

What `vm-test.sh` (4.1) saw:
- A fresh system has no Packman repo, key or package.
- The installer's user (in `wheel`) gets the window at the first login, with the codecs offer
  and no NVIDIA text (QEMU has no NVIDIA GPU); a user not in `wheel` gets none.
- A canceled password prompt changes nothing (same repos, keys, vendors).
- With no default route the window says it couldn't reach ftp.fau.de, removes the repo it
  added, and opens again at the next login.
- "Show at login" off: no window at the next login; the app menu entry still opens it.
- The codecs offer: the codec packages come from Packman, every other package keeps its
  vendor, no key question; `gst-inspect-1.0` lists `avdec_h264` (Tumbleweed's
  `gstreamer-plugins-libav` on Packman's `libavcodec62`), `avdec_h265`, `avdec_aac` and
  `openh264dec`. The next login opens no window.

What `vm-nvidia-test.sh` (4.2) saw, with a sample Turing sysfs tree (0x10de:0x1e04) bound over
`/sys/bus/pci/devices`:
- Secure Boot on, OBS certificate enrolled: the window shows NVIDIA's license (from NVIDIA's
  signed repo metadata), installs `varanus-nvidia` 0.1.0, NVIDIA's G07 userspace 620.85.02, the
  cachyos KMP 620.85.02_k7.3.8_1 and switcheroo-control after "I accept" and the password, and
  asks only for a restart. `nvidia.ko` is signed by the enrolled OBS certificate; kernel-default
  has no NVIDIA module; NVIDIA's packages blacklist nouveau (modprobe.d and
  `rd.driver.blacklist=nouveau`).
- A throwaway certificate flagged by `varanus-secureboot check`: the box names
  `sudo varanus-secureboot`, shows no license and no button; the root helper run directly
  exits 9 with nothing added.
- The same certificate queued by `sudo varanus-secureboot`: the flag is gone,
  `/run/varanus-secureboot/enroll-queued` (0644) names it, the box asks for a restart and the
  confirmation with no button; the root helper exits 9. After `mokutil --revoke-import` and a
  check: flagged again, the queued list gone.
- Secure Boot off (fresh OVMF vars): no flag, install, restart only.

What `vm-update-test.sh` (4.3) saw: `zypper ref` with no key question; on the same day as the
install `zypper up` and `zypper dup` had nothing to do; on the rerun with snapshot 20261222
`zypper up` upgraded glibc, webkit2gtk, cpupower, xone, xpadneo and the release packages and
added kernel-default 7.3.10, with no key question and no vendor change; 34 Packman and 27
NVIDIA packages before and after; `zypper verify` clean. A second rerun the same day found
Packman's rebuild of FFmpeg 8.1.3 (`1699.12.pm.1`; the 32-bit builds stayed `pm.47`): `up`
upgraded exactly the 6 switched 64-bit FFmpeg libraries, from Packman to Packman, no key
question, no vendor change, `dup` nothing to do. No Tumbleweed FFmpeg or GStreamer update came
by 2026-12-23 (Tumbleweed, Packman and multimedia:libs all on FFmpeg 8.1.3 and GStreamer
1.28.10), so the case "Tumbleweed ships a newer build first" was tested in a container with
repackaged newer Tumbleweed builds instead: `tests/packman/test.sh newer-tw`, they stay
Packman's (docs/research/packman.md "Tumbleweed ships a newer build first"). Rerun on the kept
disk: `BOOT=1 tests/varanus-firstboot/vm-update-test.sh > build-out/vm/firstboot-update.out 2>&1`.

Screenshots, checked by eye (2026-12-23, 0.1.3): `build-out/vm/firstboot/*.png`, 19 files
(`login1-window`, `cancel-*`, `nonet-*`, `login2-window`, `plain-desktop`, `menu-window`,
`codecs-*`, `done-desktop`, `nvidia-sb-{enrolled,flagged,queued,off}-*`). Seen there and fixed
in 0.1.3 after the run: the line under the NVIDIA box repeated "NVIDIA's driver is installed"
(now "Done. Restart the computer to use it.", checked by `ui-test.py`). Left as is: after a
canceled password prompt the log shows pkexec's own "Not authorized. This incident has been
reported."; the status line above it says "Authentication was canceled or failed. Nothing was
changed."

## Full ISO install from the published repos (task 5.2, 2026-12-23)

`varanus-firstboot` 0.1.3-1.1 and `varanus-desktop-kde` 0.5.0-1.1 built and published in
`:Core` (task 5.1). The OBS RPM has the same file list and Requires as the local build.

The install had to use the mirror. `:Kernel` has kernel-cachyos 7.4.0 and xone has no 7.4
KMP, so `varanus-gaming` can't be solved against OBS. Only the mirror's `Core` was refreshed
(`tests/installer/mirror-repos.py Core`); `Kernel` and `Gaming` stay at 2026-12-20. No local
RPMs, so every Varanus package comes from the signed published repos.

```
MIRROR=1 ISO=build-out/vm/varanus-iso/6.2/varanus-installer*.iso tests/installer/agama-vm-test.sh \
  > build-out/vm/agama-test-5.2-iso6.2.out 2>&1
tests/varanus-firstboot/vm-test.sh > build-out/vm/firstboot-5.2.out 2>&1
```

| Run | Result |
|-----|--------|
| Install, ISO Build6.2, Secure Boot on | 189 pass, 1 fail (a test race, below) |
| Agama's solver | `varanus-firstboot-0.1.3-1.1.noarch` from repo `varanus-core` |
| `vm-test.sh` on that disk | 33 pass, 0 fail: the window opens at the first login, cancel, no network, second login, non-wheel user, "Show at login" off, menu entry, codecs |

The one failure, "OEMDRV profile not loaded", was the test. ssh works as soon as the OEMDRV
pre script has run, which happens while `agama-autoinstall` is still loading that profile. The
test then masked the service with `--now` before it logged "Configuration loaded" (this load
took 6 s; on 2026-12-20, 1 s). Agama's config still held the profile's pre script. The test now
waits up to 60 s for that line. A boot-only rerun passed all 12 checks
(`BOOT_ONLY=1 MIRROR=1 ISO=... agama-vm-test.sh`).

Screenshots `login1-window.png` and `codecs-done.png` checked by eye. Logs and files:
`build-out/vm/varanus-iso/6.2/{install-sb,firstboot}{,.log}`.

## Packman behind Tumbleweed (0.1.4, 2026-12-30)

openspec change `explain-codecs-solver-failure`. When a Packman build needs a library that
no enabled repo provides, as on 2026-12-28 (packman.md "Tumbleweed moves a library before
Packman rebuilds"), the root helper exits 10 and names the library. If nothing came from
Packman, it also removes the repo it added. The tests make the case by disabling `repo-oss`
before `root codecs`, since the real case can't be replayed now that Packman has `pm.7`.
Run lines as in "Container tests" above, plus `--security-opt label=disable` on this host.
Logs: `build-out/firstboot/root-test.out`.

| Test | Case | Result |
|---|---|---|
| `root-test.sh` | Packman behind: `repo-oss` disabled, no `packman` alias | exit 10; `!! Packman's codecs need libgstreamer-1.0.so.0, which no enabled repository provides`; `:: Removing Packman Essentials again: nothing was installed from it`; no `packman` repo after; no package changed vendor; Packman's pinned key stays |
| `root-test.sh` | Packman behind, alias `packman` there before (FAU Essentials) | exit 10; the repo is still there with the same URL |
| `root-test.sh` | All cases | 59 pass, 0 fail |
| `ui-test.py` | Exit 10 with the reason line | "Codecs weren't set up: Packman's codecs need libcodec2.so.1.2, which no enabled repository provides. Nothing was installed. Packman probably hasn't rebuilt its codecs for this Tumbleweed yet; try again in a day or two. Varanus offers this again at the next login." |
| `ui-test.py` | Exit 10 with no reason line; exit 5 | fallback "a library no enabled repository provides"; exit 5 keeps "The log shows zypper's message." |
| `ui-test.py` | All tests | 26 pass |
| Install, published ISO Build7.5, Secure Boot on, local 0.1.4 | 267 pass, 2 fail, neither in the helper (below); `varanus-firstboot-0.1.4-0` installed, the window opens with the codecs offer |
| `vm-test.sh` on that disk (task 3.3) | 33 pass, 0 fail, booted `7.4.0-1-cachyos`: the same checks as 0.1.3 (window, cancel, no network, non-wheel user, "Show at login" off, menu entry, codecs) |

The VM runs (2026-12-30), logs `build-out/vm/firstboot-3.3-install.out` and `build-out/vm/firstboot.out`:

    MIRROR=1 LOCAL_RPMS=build-out/firstboot \
      ISO=build-out/vm/varanus-iso/7.5/varanus-installer.x86_64-0.1.0-Varanus_KDE-Build7.5.iso \
      tests/installer/agama-vm-test.sh > build-out/vm/firstboot-3.3-install.out 2>&1
    tests/varanus-firstboot/vm-test.sh > build-out/vm/firstboot.out 2>&1

The install's two fails were test timing:
- `/api/system` listed no patterns at all, not even Tumbleweed's: the test read it before Agama
  had read the repos. The web UI showed Heroic under Gaming, unchecked, a moment later. The test
  now waits up to 3 minutes for patterns (passed with the wait 2026-12-30, "Time zone offer").
- Boot 1: 20 frames (about 10 s) after the login were black with only the cursor; the desktop
  came up after that. Boot 2 showed the splash on 4 frames, and the splash test passed on both boots.

## Time zone offer (0.2.0, 2026-12-30)

openspec change `add-timezone-offer`, tasks 3.1 to 4.1. The installer's marker is in
installer.md "Time zone". Container tests run as in "Container tests" above, with
`--security-opt label=disable` on this host.

| Test | Case | Result |
|---|---|---|
| `state-test.py` (3.1) | No marker, marker equal, marker different, unreadable link; `DK` → `Europe/Copenhagen`, `US` → 29 zones with `America/New_York` first, `XX` → none; a zone missing from the system's list dropped; `known_zones()` equals `timedatectl list-timezones` (599) | 63 OK |
| `root-test.sh` (3.2) | Unknown zone: exit 2, `/etc/localtime` and the marker unchanged; `--keep` removes the marker, a second `--keep` exits 0; `--set` with no timedated (container) fails with `!!`, marker kept | 79 pass, 0 fail |
| `ui-test.py` (3.3) | Box hidden without the offer; Detect `DK`, `US`, network error, `Unknown`; no lookup before the click; no IP in the log; Set and Keep send their verbs; pkexec 126; `--autostart` with only the time zone left | 42 OK |
| `install-test.sh` (3.4) | Requires only; `rpm -qf` names the marker's package; the folder exists, mode 755; no marker after the package install | 33 pass, 0 fail (again on the rebuilt RPM, 2026-12-30) |

VM (task 4.1): an install with the local installer 0.5.0 and firstboot 0.2.0 on the stock Agama
ISO, Secure Boot on: 265 pass, 0 fail. The post log says `RESULT timezone not picked: marker
Europe/Berlin (from /mnt/etc/localtime)`, and the marker is `Europe/Berlin`, mode 644. The
pattern wait added in 7af0ed6 passed in this run. Then `vm-test.sh` on that disk, booted
`7.4.0-1-cachyos`: 54 pass, 0 fail.

| Check | Result |
|---|---|
| First login | the window opens with "Current time zone: Europe/Berlin (the installer's default)", the zone list shows `Europe/Berlin` |
| `timedatectl set-timezone America/Denver` as root, new login | no offer; the box says "Time zone: America/Denver" |
| `Europe/Berlin` set back, new login | the offer is back (design D2: marker zone equals the current one) |
| Set, password canceled | "Authentication was canceled or failed. Nothing was changed."; zone and marker unchanged; the offer stays |
| Detect (the VM's address is the host's) | "Detected: United States, which has 29 time zones."; `America/New_York: Eastern (most areas)` selected; no password dialog; zone and marker unchanged; no address in the log pane |
| Set `America/Chicago` | "Done. The time zone is now America/Chicago."; `timedatectl` says `America/Chicago`; the marker is gone; `date` in the session: `14:00_CST` |
| Plasma's panel clock, 1 minute after Set, same session | 2:01 PM, Chicago's time (Berlin's was 21:01; `build-out/vm/firstboot/tz-clock.png`). So the clock follows without a new login, and the done text needs no "log out" (design "Risks") |
| Next login | the window opens for the codecs offer, with no time zone box |
| The checks after it (codecs cancel, no network, non-wheel user, "Show at login", codecs set up) | all pass, as with 0.1.4 |

Keep is not pressed in the VM: `root-test.sh` and `ui-test.py` cover it. The zone set elsewhere
is checked in the same VM, before the window's Set, not in a second overlay as task 4.1 said.
That saves a boot and also shows the offer coming back. The time zone part must run before the
codecs checks and be followed by a new login: polkit's `auth_admin_keep` remembers Set's
password for the session. In the first try the no-network check then got no dialog, the default
route was back by the time the codecs ran, and the codecs were set up.

Runs (2026-12-30), logs `build-out/vm/agama-tz-install.out` and `build-out/vm/firstboot.out`:

    MIRROR=1 LOCAL_RPMS="build-out/firstboot build-out/installer" tests/installer/agama-vm-test.sh \
      > build-out/vm/agama-tz-install.out 2>&1
    tests/varanus-firstboot/vm-test.sh > build-out/vm/firstboot.out 2>&1

## Not covered here

- The driver loading on a real NVIDIA GPU, with Secure Boot on and off, and the "too old" text
  on a Pascal GPU (task 5.3, hardware).
- Packman's own key extension (docs/research/packman.md "Key renewal" used a test key).
