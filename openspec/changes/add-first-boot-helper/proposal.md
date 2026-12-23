# Proposal: add-first-boot-helper

## Why

Varanus can't ship media codecs or NVIDIA's userspace driver: public OBS forbids
patent-encumbered and non-redistributable software (decisions.md "Codecs and NVIDIA: first-boot
opt-in"). Today a new user gets neither and has to find the Packman and NVIDIA steps by hand,
and `varanus-nvidia` can't even be installed until NVIDIA's repo is added. It is the first
item of the roadmap's Next up (agreed 2026-12-21).

## What Changes

- New package `varanus-firstboot` (noarch, `:Core`): a small Qt 6 window written in Python
  (PyQt6) with a root helper behind polkit. It is desktop-agnostic: XDG autostart, no KDE
  libraries (decisions.md "Desktop: KDE Plasma first").
- At login, the helper opens for users who may administer the system, as long as something it
  offers isn't set up yet and the user hasn't turned it off. It is also in the app menu.
- **Media codecs** (opt-in): adds Packman Essentials, trusting only Packman's key as Varanus
  pins it (zypper's refresh picks up the key's later expiry dates by itself), and switches only the
  installed packages that Packman has codec builds of. It also installs openSUSE's OpenH264
  packages from `repo-openh264`, which Varanus already enables, and Tumbleweed's GStreamer
  FFmpeg plugin (`gstreamer-plugins-libav`: H.264 in GStreamer apps). It never runs
  `zypper dup --from packman` (docs/research/packman.md, case b moves non-codec packages).
- **NVIDIA driver** (opt-in, offered only when an NVIDIA display controller is present):
  imports NVIDIA's key as Varanus pins it, installs Tumbleweed's
  `openSUSE-repos-Tumbleweed-NVIDIA` (the `NVIDIA` zypp service), then installs
  `varanus-nvidia`. GPUs the open G07 module doesn't support get an explanation instead of
  the offer (G06 is left out, decisions.md "KMPs for kernel-cachyos").
- `varanus-desktop-kde` Requires `varanus-firstboot`.
- `tools/vendor-keys-check` and `vendor-keys.yml` also cover the Packman and NVIDIA keys the
  helper ships.
- Browser picks (Chrome, Chromium, Firefox, Vivaldi; decisions.md "Browser") stay for a later
  change (user, 2026-12-22).

## Capabilities

### New Capabilities
- `first-boot-helper`: when the helper appears, who may use it, how it reports progress and
  failures, and when it stops appearing.
- `media-codecs`: what the codecs opt-in adds, switches and leaves alone, and how the switched
  packages behave on later updates.
- `nvidia-driver`: when the NVIDIA opt-in is offered, what it installs, and what users of
  unsupported GPUs see, and that with Secure Boot on it waits until the signing certificate
  is enrolled.

### Modified Capabilities
- `vendor-repos`: "Key changes are caught" also covers the vendor keys the first-boot helper
  ships, not only the ISO's. Packman's key expires 2027-03-31, so this matters within weeks.

## Impact

- Packages: new `varanus-firstboot` (`:Core`); `varanus-desktop-kde` (`:Core`, new Requires);
  `varanus-nvidia` (`:Kernel`) unchanged but now reachable.
- New runtime dependencies: `python313-PyQt6` (14 packages, 37 MiB on a KDE install,
  Tumbleweed; docs/research/packman.md "PySide6 on a KDE install"), `polkit`,
  `pciutils` or sysfs for GPU detection.
- Third-party repos on user systems, only when picked: Packman Essentials (a mirror of
  `packman.links2linux.de`) and NVIDIA's `download.nvidia.com/opensuse/tumbleweed`.
- Tooling: `tools/vendor-keys-check`, `.github/workflows/vendor-keys.yml`.
- Decisions relied on: "Codecs and NVIDIA: first-boot opt-in", "Vendor repos" (pinned keys),
  "KMP install" (`varanus-nvidia`), "KMPs for kernel-cachyos" (G07 only), "Desktop: KDE Plasma
  first" (desktop-agnostic), "Recommends" (`solver.onlyRequires`). New decisions to record with
  /decide: the helper's form and trigger, the Packman switch method, NVIDIA's repo through
  Tumbleweed's package with a pinned key.
- Evidence so far: docs/research/packman.md (2026-12-22).
