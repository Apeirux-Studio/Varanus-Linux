# Design: add-first-boot-helper

## Context

See proposal.md for why. What the design builds on:

- Varanus installs `sudo-policy-wheel-auth-self` (installer product, `installer/varanus.yaml`).
  Its `51-wheel.rules` makes `wheel` members polkit admins who authenticate with their own
  password. The installer's user is in `wheel` (decisions.md "Installer", first `wheel` user).
- `solver.onlyRequires = true` (decisions.md "Recommends"): every package the helper needs
  is a Requires, and `openSUSE-repos-Tumbleweed-NVIDIA`'s hardware `Supplements` doesn't pull
  it in by itself (inferred, docs/research/packman.md).
- `repo-openh264` is already enabled by the `openSUSE` service of `openSUSE-repos-Tumbleweed`
  (docs/research/installer-app-selection.md).
- `varanus-nvidia` (`:Kernel`) exists and installs once NVIDIA's repo is there (decisions.md
  "KMP install"; `tests/varanus-nvidia/`).
- Vendor keys are pinned by fingerprint in a folder per vendor, and `tools/vendor-keys-check`
  watches them (decisions.md "Vendor repos"). This change reuses that folder layout.
- `varanus-secureboot` flags an unenrolled certificate in `/run/varanus-secureboot/enroll-needed`
  (openspec `secureboot-enrollment`). The NVIDIA KMP is signed with the same project cert as
  kernel-cachyos (decisions.md "KMPs for kernel-cachyos").

Tumbleweed behavior relied on, and where it was checked:

| Behavior | Where |
|---|---|
| `zypper install --from packman <list>` switches only the named packages | docs/research/packman.md case c |
| Switched packages stay Packman's on `dup`/`up`, vendor change or not, priority 90 or 99 | same, cases e to i |
| A Packman program can't install while its libraries are Tumbleweed's | same, case d |
| Plain `zypper dup` never moves packages to Packman | same, case a |
| Packman key `F887…1AFB` (expires 2027-03-31), NVIDIA key `2FB0…FD5A` (never) | same, "Keys" |
| `openSUSE-repos-Tumbleweed-NVIDIA` adds service `NVIDIA` with no `gpgkey` | same, "Tumbleweed's NVIDIA repo package" |
| A non-interactive first refresh of a repo with an untrusted key fails | docs/research/brave.md |

## Goals / Non-Goals

**Goals:**
- One window, any freedesktop session, no KDE libraries.
- The unprivileged UI never builds a root command line. The root side takes only a verb and
  works out everything else itself.
- Everything the helper changes can be done again by hand with the commands it logs.

**Non-Goals:**
- Undo. Removing Packman or NVIDIA is documented in the user guide, not offered in the window.
- Browsers (a later change), other third-party repos, Flatpak setup.
- Detecting hybrid-GPU power setups or configuring PRIME. `varanus-nvidia` already brings
  `switcheroo-control`.

## Decisions

### D1. A PySide6 Qt Widgets window plus a root helper started with pkexec
`varanus-firstboot` (Python, Qt Widgets) shows the offers and a log pane. For changes it runs
`pkexec /usr/libexec/varanus-firstboot/root <verb>`, where `<verb>` is `codecs` or `nvidia`
(plus `--mirror <name>` for codecs, matched against a fixed list). The root helper validates
its arguments, does all zypper and rpm work, and writes plain progress lines to stdout, which
the window shows. Its polkit action `org.varanus.firstboot.setup` (own domain still "Later" in
the roadmap) is `auth_admin_keep`, so one password covers both offers.
Alternatives: a D-Bus system service (more code, a daemon for a run-once tool); QML/Kirigami
(KDE dependency); a terminal script like `varanus-secureboot` (the user chose a window,
2026-12-22); GTK4 (foreign on Plasma).

### D2. XDG autostart, with the decision to show made by the program
`/etc/xdg/autostart/varanus-firstboot.desktop` runs `varanus-firstboot --autostart`. In that
mode it exits without a window when: the user isn't in `wheel`; the user's
`~/.config/varanus-firstboot.conf` has `autostart=false`; or no offer is left (D5). The app
menu entry runs it without `--autostart`.
Alternatives: a systemd user unit on `graphical-session.target`, as `varanus-secureboot-notify`
(also works, but XDG autostart is what every desktop's session settings show and let users
turn off); a system service that runs once (no session to show a window in).

### D3. Codecs: an explicit switch list, one Packman transaction
The package ships `codecs`, a list of name globs: the FFmpeg libraries (`libavcodec[0-9]*`,
`libavdevice*`, `libavfilter*`, `libavformat*`, `libavutil*`, `libpostproc*`,
`libswresample*`, `libswscale*`, with their `-32bit`), `ffmpeg-[0-9]*`, `libfdk-aac*`,
`libheif*`, `vlc`, `vlc-*`, `libvlc*`. The root helper:
1. checks the shipped key's fingerprint against the pin, `rpm --import`s it;
2. adds `packman` (priority 90, autorefresh, gpgcheck on) from the chosen mirror, refreshes it;
3. takes installed packages that match `codecs` and that Packman has, and adds
   `gstreamer-plugins-bad-codecs`, `gstreamer-plugins-ugly-codecs` and `rpmkey-packman`;
4. runs one `zypper -n install --from packman <all of them>`;
5. runs `zypper -n install mozilla-openh264 'libgstopenh264.so()(64bit)'` (Tumbleweed and
   `repo-openh264`; same list as `opi codecs`).
Priority 90 makes later new installs of the same family (a new soname after an FFmpeg bump)
prefer Packman, so they match the switched libraries. Mirror: the `opi` list (FAU, Aachen,
Göttingen, Karneval, Aliyun) in a drop-down, FAU first.
Alternatives: `zypper dup --from packman --allow-vendor-change`, as `opi` (moves non-codec
packages too, case b); full Packman (more update conflicts; user, 2026-12-22); OpenH264 only.

### D4. NVIDIA: Tumbleweed's service package plus our pinned key
The root helper imports NVIDIA's key (checked against the pin), installs
`openSUSE-repos-Tumbleweed-NVIDIA` from Tumbleweed (its posttrans adds and refreshes the
`NVIDIA` service), refreshes, then installs `varanus-nvidia`. A repo signed by another key
fails the refresh, and nothing is installed.
Alternatives (user, 2026-12-22): our own `.repo` file (we would maintain the URL); no pin
(a key question on the first refresh, and `zypper -n` fails on it).

### D5. "Set up" is read from the system, not stored
- Codecs: set up when repo alias `packman` exists, `rpmkey-packman` is installed, and no
  installed package matching `codecs` still has a Tumbleweed vendor while Packman has it
  (from zypper's cache, no root needed). So a codec library pulled in later by some app gets
  the offer again.
- NVIDIA: applies when sysfs shows a PCI display controller (class `0x03xxxx`) with vendor
  `0x10de`; supported when its device ID is at least `0x1e00` (Turing and newer; inferred
  from NVIDIA's ID ranges, checked in task 1.2); set up when `varanus-nvidia` is installed.
No marker file: nothing to get out of sync after a manual `zypper` change.

### D6. Keys in the vendor-repos layout, inside the helper's package
Source folder `firstboot/vendor-repos/{packman,nvidia}/` with `keys/<FINGERPRINT>.asc` and
`fingerprints`, installed under `/usr/share/varanus-firstboot/vendor-repos/`. `%check` fails
when keys and pins differ, as in `varanus-installer`. `tools/vendor-keys-check` scans both
`installer/vendor-repos/` and `firstboot/vendor-repos/`. Its `VENDORS` table gains a repo URL
for the signature check, and the `.repo` comparison becomes optional, since neither vendor
publishes a `.repo` file of its own (NVIDIA's comes from Tumbleweed's service, Packman's is
ours).

### D7. Desktop meta Requires the helper, not varanus-base
`varanus-desktop-kde` Requires `varanus-firstboot`; a future `varanus-desktop-cosmic` will too.
`varanus-base` stays installable without Qt.
Alternative: varanus-base (pulls PySide6 into headless installs).

## Risks / Trade-offs

- [Packman lags behind Tumbleweed after an FFmpeg or VLC update] → vendor stickiness holds the
  Packman builds (inferred, docs/research/packman.md); `zypper dup` may report a problem until
  Packman catches up. The user guide says how to wait it out or switch back.
- [Packman's key expires 2027-03-31] → `rpmkey-packman` updates installed systems; the weekly
  vendor-keys check fails 90 days ahead (around 2027-01-01), and a refreshed key file in
  `firstboot/vendor-repos/packman/` fixes new setups.
- [Device ID heuristic misjudges a GPU] → task 1.2 checks it against NVIDIA's
  `supported-gpus.json` (from `nvidia-video-G07`); a wrong "too old" only hides the offer, and
  `zypper install varanus-nvidia` still works by hand.
- [PySide6 adds 64 MB] → accepted for a window that works on every desktop (user, 2026-12-22).
- [Packman's 32-bit FFmpeg pulls a 32-bit samba and systemd chain (case c, 32 new packages)]
  → accepted: Steam's 32-bit codecs need it. Recorded in the research note.
- [A failed step leaves the repo added but packages not switched] → D5 reads the real state, so
  the offer stays and a rerun finishes the job.

## Migration Plan

New package; existing Varanus systems get it with the next `zypper dup` through
`varanus-desktop-kde`, and the helper opens at their next login if something is left.
Systems that already added Packman by hand under another alias are seen as not set up; the
helper adds `packman` next to it. Task 1.4 checks that a duplicate repo doesn't break the
switch. Rollback: remove `varanus-firstboot`. It leaves repos and packages as they are.

## Open Questions

- The default Packman mirror for users outside Europe (Aliyun for China is in the list; no
  Packman mirror in the Americas is known). Changes only the drop-down's order.
