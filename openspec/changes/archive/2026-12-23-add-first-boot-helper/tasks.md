# Tasks

## 1. Facts and decisions the design relies on

- [x] 1.1 Read `rpmkey-packman` (Packman Essentials): files, scriptlets, how it puts a new key into the rpm database. Record in docs/research/packman.md and fix design.md's key-expiry risk if it doesn't do that. Verify `tools/check docs/` passes
- [x] 1.2 Check design D5's device ID rule (`>= 0x1e00` is Turing or newer) against `supported-gpus.json` from `nvidia-common-G07` (NVIDIA's repo, in a throwaway container): every ID the current branch supports (no `legacybranch`) is `>= 0x1e00`, and no legacy ID is (`kernelopen` alone doesn't tell: the 580 legacy entries carry it). Record in docs/research/packman.md "NVIDIA GPU detection"; change D5 to the file's rule if the range is wrong. Verify `tools/check docs/` passes
- [x] 1.3 `tools/tw-pkg plan` for `python313-pyside6` on top of a Varanus KDE package set (with Recommends off): which packages it adds and their size, and whether a smaller subpackage covers Qt Widgets. Record in the research note. (Done with `tests/varanus-firstboot/pyside6-plan.sh`: 187 MiB, no subpackage; PyQt6 37 MiB; user chose PyQt6, 2026-12-22.) Verify `tools/check docs/` passes
- [x] 1.4 Extend `tests/packman/test.sh` with design D3's exact steps (the `codecs` globs, the one `--from packman` transaction with `gstreamer-plugins-{bad,ugly}-codecs`, then the OpenH264 install) and a case with an extra Packman repo under another alias (Migration Plan). Verify it shows only codec packages changing vendor, `python313-docutils` staying, `mozilla-openh264` installed, and no problem with the duplicate repo; record the run in docs/research/packman.md
- [x] 1.5 /decide: record the helper's form and trigger (D1, D2), the Packman switch method (D3) and NVIDIA's repo through Tumbleweed's package with a pinned key (D4), each with the user's 2026-12-22 choice; refine "Codecs and NVIDIA: first-boot opt-in" to point at them. Verify `tools/check docs/` passes

## 2. Pinned keys and the key check

- [x] 2.1 `firstboot/vendor-repos/packman/` and `firstboot/vendor-repos/nvidia/`: `keys/<FINGERPRINT>.asc` and `fingerprints`, fetched from the vendors and matched against docs/research/packman.md "Keys" (D6). Verify `tools/check firstboot/` passes
- [x] 2.2 `tools/vendor-keys-check`: scan `installer/vendor-repos/` and `firstboot/vendor-repos/`, a repo URL per vendor for the signature check, `.repo` comparison only where the vendor publishes one (D6). Add cases to `tests/installer/vendor-keys-test.sh`: helper vendors pass as shipped, `--days 120` fails naming Packman's key and its 2027-03-31 expiry, a removed NVIDIA key file fails. Verify the test passes and `tools/check tools/ tests/` is clean
- [x] 2.3 (user OK) Push and run `vendor-keys.yml` by hand on GitHub. Verify it passes, then update "Verified by:" of `specs/vendor-repos/spec.md` "Key changes are caught"

## 3. The varanus-firstboot package

- [x] 3.1 Root helper `firstboot/root` (D1, D3, D4): verbs `codecs [--mirror NAME]` and `nvidia --accept-license` (decisions.md "NVIDIA's license"), arguments checked against fixed lists, key fingerprint checked before `rpm --import`, progress lines on stdout, exit codes per failure (no network, unknown key, solver problem); `nvidia` refuses without a supported GPU, and without `--accept-license` before any change. New `tests/varanus-firstboot/root-test.sh` in a throwaway Tumbleweed container with the 23 packages from docs/research/packman.md installed: `codecs` switches the codec packages and leaves `python313-docutils`; a planted wrong key file stops it before any Packman package; `codecs` run twice is a no-op; `nvidia` without `--accept-license` adds nothing; `nvidia --accept-license` with a sample sysfs tree installs `openSUSE-repos-Tumbleweed-NVIDIA` and `varanus-nvidia` from `build-out` or `:Kernel` with no key question. Verify the test passes and `tools/check firstboot/ tests/` is clean
- [x] 3.2 State and GPU detection (D5) as a module the window and the root helper share. New `tests/varanus-firstboot/state-test.py` (stdlib unittest) with sample sysfs trees: no NVIDIA, Pascal `0x1b80` (too old), Turing `0x1e04`, Ampere `0x2204`, Intel plus NVIDIA laptop, NVIDIA non-display device (audio function); and zypper cache states for codecs set up, not set up, and set up with one Tumbleweed codec library added later. Verify the test passes
- [x] 3.3 Window `firstboot/varanus-firstboot` (PyQt6 Qt Widgets, D1, D2): the offers that apply, the mirror drop-down, NVIDIA's license text (from NVIDIA's `susedata.xml.gz`) with an "I accept NVIDIA's license" checkbox that enables the NVIDIA button, a log pane, "Show at login", restart and Secure Boot messages (first plan; replaced by task 3.8, design D8), `--autostart` rules (not in `wheel`, turned off, nothing left). Smoke test in `tests/varanus-firstboot/ui-test.py` with `QT_QPA_PLATFORM=offscreen` and a fake root helper: autostart exits for a non-`wheel` user and when nothing is left, shows the codecs offer when not set up, shows the failure text and keeps the offer when the fake helper exits with "no network", the NVIDIA button is off until the license box is ticked and the fake helper then gets `--accept-license`. Verify the test passes. (Done: `ui-test.py` 21 pass in a
  Tumbleweed container with `python313-PyQt6`; `state-test.py` 33 pass with the license cases;
  screenshots `build-out/firstboot-tests/shots/`, checked by eye.)
- [x] 3.4 Packaging: `firstboot/varanus-firstboot.spec` and `.changes` (noarch, `:Core`), polkit action `org.varanus.firstboot.setup` (`auth_admin_keep`), app menu `.desktop`, `/etc/xdg/autostart` entry, `%check` that keys and pins match, Requires for everything it runs (`python313-PyQt6`, polkit, zypper, rpm, gpg). New `tests/varanus-firstboot/install-test.sh` (as `tests/varanus-nvidia/install-test.sh`): installs with Recommends off, `pkaction --action-id org.varanus.firstboot.setup` shows `auth_admin_keep`, `desktop-file-validate` clean, `%check` fails with one key file removed. Verify `tools/local-build firstboot` builds, rpmlint is clean, and the install test passes; add the README layout row
  (Done: `tools/local-build firstboot` builds; `install-test.sh` 27 pass, log
  `build-out/firstboot-tests/install-test.log`; `ui-test.py` 21 and `state-test.py` 33 still
  pass. Requires `python3-PyQt6` and `python3-base`, the primary Python's provides of
  `python313-*`, so PyQt6 and `/usr/bin/python3` stay in step; `pkexec` by name, since
  `run0-wrappers` also has a `/usr/bin/pkexec`. rpmlint: one error left,
  `polkit-untracked-privilege` (badness 10, threshold 999, so OBS builds it). openSUSE's
  rpmlint blocks filtering it, and only SUSE's polkit-default-privs list can track it.
  `invalid-desktopfile` was the build root lacking glib for rpmlint-mini's validator, fixed by
  `BuildRequires: desktop-file-utils`.)
- [x] 3.5 `varanus-desktop-kde` Requires `varanus-firstboot` (D7); bump and `.changes`. Verify `tools/local-build desktop-kde` builds and `tests/varanus-desktop-kde/install-test.sh` passes with `build-out/firstboot` as an extra repo; run `tools/recommends-drift --local` and verify review=0
  (Done: 0.5.0, theme metadata versions with it; built with `-- --repository
  /work/build-out/branding`, rpmlint clean; install test 152 pass, log
  `build-out/desktop-kde-test-0.5.0.out`. Drift: no Varanus solve works while xone has no
  7.4 KMP, so the 7.3.10 kernel and KMPs went in as `--local` too
  (`build-out/obs-kernel-7.3.10`, `obs-kmp-7.3.10`). review=1 with and without the two
  local builds, same digest `45c22358a49c97c6`: `snapper-bash-completion` (new in
  Tumbleweed, Supplements snapper and bash-completion), not from this change; with the
  user's OK `varanus-base` 0.8.1 requires it, and the rerun gives review=0.)
- [x] 3.6 User guide `docs/user/codecs-and-nvidia.md`: what each offer does, how to run it again, the commands to do it by hand, how to switch back from Packman and remove NVIDIA's driver, what to do when `zypper dup` reports a Packman problem. Verify every command in it runs in the 3.1 container (switch back included) and `tools/check docs/` passes
  (Done: new `tests/varanus-firstboot/guide-test.sh` takes every fenced block of the guide
  (each tagged `<!-- test: NAME -->`; an untagged or unknown block fails) and runs them in the
  3.1 setup plus the `varanus-firstboot` RPM: 101 pass, log
  `build-out/firstboot-tests/guide-test.log`. By hand gives what the helper gives (the 23 plus
  11 Packman-only packages, 34 in all; the helper afterwards has nothing to do; the window counts
  it as set up). Switch back: `removerepo`, `install --oldpackage --from repo-oss` the Packman
  packages, remove the 11 left, `rpm -e` the key; then nothing from Packman, OpenH264 stays,
  `zypper dup` changes no vendor, the window offers codecs again. NVIDIA by hand runs in a pty:
  zypper asks `y`, shows the license in a pager (`q`), asks `yes`. `remove --clean-deps
  varanus-nvidia` takes all NVIDIA packages; removing `openSUSE-repos-Tumbleweed-NVIDIA` drops
  the service. A name Packman lacks in `install --from packman` is reported "already
  installed" and skipped, so the guide's `rpm -qa` glob list is safe.)

- [x] 3.7 /experiment: how a non-root process sees that the signing certificate is queued but not confirmed after `sudo varanus-secureboot` (which clears `/run/varanus-secureboot/enroll-needed`): is `MokNew` readable in `/sys/firmware/efi/efivars` without root, and does `mokutil --list-new` work as a user; otherwise `varanus-secureboot` writes a world-readable state file when it queues (design D8). In the Secure Boot VM. Record in docs/research/secureboot.md. Verify `tools/check docs/` passes
  (Done 2026-12-23: neither. `MokNew` is mode 0600 while it waits, and a user's `mokutil
  --list-new` prints nothing (`--test-key`: "not enrolled"); run 2q of the 0.1.2 chain showed
  the license and install button, the root helper refused (exit 9). User's choice: the state
  file. `varanus-secureboot` 0.3.1: `check` writes the pending certificates to
  `/run/varanus-secureboot/enroll-queued` (0644) and removes it when none; `%post` runs the check
  on upgrade. `varanus-firstboot` 0.1.3 reads it (`vf.ENROLL_QUEUED`; the root helper also
  `MokNew`) and Requires `varanus-secureboot >= 0.3.1`. Container tests: state 46 (one case
  skipped as root), UI 24, root 51, install 28 (with the local `varanus-secureboot`), guide 103
  pass; both build, rpmlint as before. `vm-nvidia-test.sh` run 2q checks the list (mode, read by
  the user, gone after the revoke); the VM result is task 4.2's.)
- [x] 3.8 Design D8 (decisions.md "NVIDIA offer waits for the signing certificate under Secure Boot"): `vf` state reports "certificate waits" (flagged, or queued per 3.7); the window's NVIDIA box then shows the enroll text (flagged: `sudo varanus-secureboot`, restart, confirm; queued: restart, confirm) with no license box or install button; the root helper's `nvidia` verb exits with a new code before any change; after the install the message asks only for a restart. Bump `varanus-firstboot` to 0.1.2 with a `.changes` entry; update `docs/user/codecs-and-nvidia.md` (both the offer section and "by hand": enroll first). Extend `state-test.py` (flag, queued, neither), `ui-test.py` (box texts, no button while waiting) and `root-test.sh` (`nvidia --accept-license` with the flag adds nothing); rerun `guide-test.sh` and `install-test.sh`. Verify every test passes and `tools/check firstboot/ tests/ docs/` is clean
  (Done 2026-12-23: `varanus-firstboot` 0.1.2. "Queued" is read from efivarfs without root or
  mokutil: `SecureBoot` on and a certificate of `/etc/uefi/certs` (DER, or PEM) inside
  `MokNew` (`vf.cert_waits()`, `system_state()["cert"]`); the VM check is task 3.7, in the
  reworked `vm-nvidia-test.sh` run 2q. Root helper exit 9 (`EXIT_CERT`). The window opens at
  login while NVIDIA waits (still an offer left) and doesn't download the license then.
  Container tests: state 41, UI 24, root 49 (flagged and queued refusals), install 27, guide
  103 pass; `tools/local-build firstboot` builds, rpmlint only `polkit-untracked-privilege`.
  `vm-lib.sh`: the password dialog wait is 60 s, since the first one after login came after
  30 s on 2026-12-23 and the rest of that 4.1 run failed with it.)

## 4. VM runs on an installed system

- [x] 4.1 VM test (new `tests/varanus-firstboot/vm-test.sh`, reusing `look_vm.py` and the install disk of a `tests/installer/agama-vm-test.sh` run with the local packages): first login of the installer's user opens the window (screenshot); a second user not in `wheel` gets no window; canceling the password prompt changes nothing; the codecs offer through the window switches the codec packages, and `gst-inspect-1.0` lists Packman's H.264 decoder and `openh264dec`; the next login opens no window; with "Show at login" off no window, and the app menu still starts it; with the network down the failure text names the server and the window comes back at the next login. Verify every check passes and every screenshot is checked by eye; update "Verified by:" in `specs/first-boot-helper` and `specs/media-codecs`
  (Done 2026-12-22: 33 pass, 0 fail, every screenshot in `build-out/vm/firstboot/` checked by
  eye; log `build-out/vm/firstboot.out`, install disk from a fresh `agama-vm-test.sh` run with
  local `varanus-firstboot` 0.1.1, 185 pass, 0 fail, dock fix confirmed. Found and fixed:
  Packman's GStreamer packages have no H.264 decoder, so the offer also installs Tumbleweed's
  `gstreamer-plugins-libav` (user's choice; `avdec_h264` runs on Packman's `libavcodec62`); a
  repo the offer added and couldn't refresh is removed again (a kept dead mirror would win over
  a retry's new mirror); the success line no longer repeats the panel text and the log ends at
  its last line. SDDM autologin needs `DISPLAYMANAGER_AUTOLOGIN` (docs/research/desktop-look.md).
  Container tests on 0.1.1: root 44, guide 103, install 27, UI 21, state 33 pass.
  Rerun 2026-12-23 with 0.1.2 and with 0.1.3 (fresh install): 33 pass, 0 fail each.)
- [x] 4.2 Same VM: the window doesn't mention NVIDIA (QEMU has no NVIDIA GPU); then with a sample sysfs tree (Turing), the real window: with Secure Boot on and the certificate enrolled, the NVIDIA offer installs `varanus-nvidia` and the cachyos KMP and asks only for a restart; with the certificate flagged, the box names `sudo varanus-secureboot`, has no install button, and the root helper run directly refuses with nothing added; with the certificate queued, the box asks for a restart and confirmation; with Secure Boot off the install asks only for a restart. Verify the checks pass; update "Verified by:" in `specs/nvidia-driver` (packages only; driver loading stays "not yet") and "Waits for the signing certificate under Secure Boot"
  (Done 2026-12-23: 64 pass, 0 fail, log `build-out/vm/firstboot-nvidia.out`, screenshots
  `build-out/vm/firstboot/nvidia-*.png` checked by eye; on a fresh `agama-vm-test.sh` install
  with local `varanus-firstboot` 0.1.3 and `varanus-secureboot` 0.3.1 (184 pass, 0 fail, the
  boot1 look checks too: `look-check.sh`'s wait for the panels works), log
  `build-out/vm/agama-test-firstboot-0.1.3.out`. Enrolled and Secure Boot off: install,
  restart only; flagged and queued: enroll texts, no button, root helper exit 9. The 0.1.2 run
  failed run 2q (5 fails: the window can't read `MokNew`), which is task 3.7's finding.)
- [x] 4.3 Same VM: `zypper dup` and `zypper up` after the codecs offer. Verify no package changes vendor; update the "Switched packages stay on updates" line in `specs/media-codecs`
  (Run 2026-12-23 with 0.1.2 and 0.1.3: 14 pass, 0 fail, but `up` and `dup` had nothing to do
  on a same-day install. User, 2026-12-23: rerun on the kept disk `build-out/vm/firstboot/`
  after a later Tumbleweed snapshot, best one that updates FFmpeg or GStreamer:
  `BOOT=1 tests/varanus-firstboot/vm-update-test.sh > build-out/vm/firstboot-update.out 2>&1`.
  Don't run `vm-test.sh` or `agama-vm-test.sh` before that: they replace the disk.
  First rerun, 2026-12-23 with `BOOT=1` (boots the kept disk; works): snapshot 20261222 came in,
  `up` upgraded 17 packages and added kernel-default 7.3.10 (glibc, webkit2gtk, xone, xpadneo;
  no codec package), `dup` nothing; 14 pass, 0 fail, no vendor change; log
  `build-out/vm/firstboot-update-20261222.out`. Done 2026-12-23, user's choice: no Tumbleweed
  FFmpeg or GStreamer update is near (Tumbleweed, Packman, multimedia:libs all on 8.1.3 and
  1.28.10), so `tests/packman/test.sh newer-tw` repackages the 14 Tumbleweed FFmpeg/fdk-aac
  builds one version up (vendor openSUSE, priority 99): before the switch `up` takes them all,
  after it `dup`, `up` and `dup --allow-vendor-change` take none, a real `up` and `dup` leave
  them Packman's. Second VM rerun (`BOOT=1`): Packman's FFmpeg rebuild `1699.12.pm.1` came
  in, `up` upgraded the 6 libraries Packman to Packman, 14 pass, 0 fail, no vendor change; log
  `build-out/vm/firstboot-update-pm12.out`.)
- [x] 4.4 Research note docs/research/firstboot.md: run commands, results tables for 3.1 to 3.3 and 4.1 to 4.3, screenshot paths. Verify `tools/check docs/` passes
  (Done 2026-12-23: docs/research/firstboot.md; its 4.3 row gets the rerun's result.)

## 5. Publish

- [x] 5.1 (user OK) The user settles PyQt6's license question (design Risks; accepted 2026-12-22). Commit and push; confirm `varanus-firstboot` and `varanus-desktop-kde` build and publish in `:Core`. Verify with `tools/tw osc results` and the published RPM's file list
- [x] 5.2 Full install from the current ISO with Secure Boot on (`ISO=... tests/installer/agama-vm-test.sh`): the installed system has `varanus-firstboot` from `:Core` and the window opens at first login. Verify every check passes (no ISO rebuild needed: the package comes from the repo)
- [x] 5.3 (hardware) The NVIDIA driver on a real Turing or newer GPU with Secure Boot on and off, and the "too old" text on a Pascal GPU: not yet, part of the hardware round (user, 2026-12-21). Archived without it (user OK 2026-12-23); `specs/nvidia-driver` keeps driver loading as not yet

## 6. Docs

- [x] 6.1 docs/roadmap.md: tick "First-boot helper (Packman / NVIDIA opt-in)", name this change; update Next up. docs/system-config.md "First-boot helper": tick codecs and NVIDIA, leave browsers. Verify `tools/check docs/` passes
