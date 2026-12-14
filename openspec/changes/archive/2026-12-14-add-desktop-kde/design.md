# Design: add-desktop-kde

## Context

Motivation: proposal.md "Why". Requirements: `specs/desktop-kde`, `specs/location-service`,
`specs/installer-software`.

State on 2026-12-13:
- `installer/varanus.yaml` (varanus-installer 0.2.4) lists `varanus-base`, the two
  kernels and a few system packages in `mandatory_packages`. It has no desktop and no
  `varanus-gaming`. The only pattern is `selinux`, which the post script removes
  (decisions.md "Installer").
- `tools/recommends-drift` solves `pattern:kde` with Requires only as a stand-in for
  `varanus-desktop-kde`. It compares that with stock Tumbleweed KDE (Recommends on). The
  2026-12-12 triage left 49 `varanus-desktop-kde (planned)` entries in
  `docs/recommends-baseline.txt`. That list holds what stock gets only through Recommends,
  not the Requires of the KDE patterns.
- `varanus-base` and `varanus-gaming` are noarch meta-packages with plain Requires. Both
  require the `varanus-needs-x86-64-v3-cpu` marker (decisions.md "CPU check").

Tumbleweed behavior this design relies on:

| Behavior | Status |
|---|---|
| geoclue2 2.8.2 ships `/etc/geoclue/conf.d/`, its sources (ip, wifi, 3g, cdma, modem-gps, network-nmea) are on, and it is D-Bus activated with no service to enable | Read from the RPM, 2026-12-13 |
| geoclue reads drop-ins only from `/etc/geoclue/conf.d/`, in name order after `geoclue.conf`, and a later file wins | docs/research/geoclue.md, 2026-12-13 |
| `sddm-qt6` requires `xdm`, which provides `display-manager.service` | `tools/tw-pkg info sddm-qt6`, 2026-12-13 |
| On an Agama install with SDDM, `display-manager.service` is enabled and `graphical.target` is the default | **Unverified**: task 2.3 tests it in a container, and the ISO test confirms it |
| `flatpak-remote-flathub` configures Flathub system-wide | **Unverified**: task 2.3 tests it |
| `flatpak-remote-flathub`, `discover6-backend-flatpak` and `google-noto-coloremoji-fonts` are in Tumbleweed Oss | `tools/tw-pkg search`, 2026-12-13 |

## Goals / Non-Goals

**Goals:**
- One meta-package that turns a `varanus-base` system into the KDE edition's desktop,
  matching stock Tumbleweed KDE except for the skips already in the baseline.
- The drift job checks the real package instead of a stand-in, so the desktop's list
  tracks Tumbleweed from then on.

**Non-Goals:**
- Plasma configuration defaults such as the theme, panel layout or wallpaper. Branding
  comes in a later change.
- A live desktop ISO (decisions.md "ISO type").
- Moving existing Tumbleweed users onto the desktop package. `varanus-unpattern` and
  `patterns-varanus` cover that later.

## Decisions

### D1. One product file. The KDE desktop goes in `mandatory_packages` for now.
`installer/varanus.yaml` adds `varanus-desktop-kde` and `varanus-gaming`. There is only one
edition, so there is only one product file. When a second edition arrives, the product file
splits into one file per edition (as a subpackage per edition, picked by the KIWI profile).
decisions.md "ISO type" already says per-desktop KIWI profiles pick the desktop.
Alternatives: split now (packaging work with only one user); have the image profile add the
desktop with `software.packages` (moves the package list out of the product file that
`tools/recommends-drift` reads).

### D2. `varanus-desktop-kde`: a noarch meta-package in `:Core`, separate from gaming
New directory `desktop-kde/`, built in `home:johnny_swingdice:Varanus:Core`, as for
`varanus-base` (decisions.md "Planned OBS project layout"). It requires `varanus-base` and
the CPU marker, but not `varanus-gaming`. The product file installs both, and a desktop
without gaming stays installable.
The Requires come from three sources:
1. The packages that `patterns-kde-kde_plasma` and the patterns it requires pull with
   Requires only, minus the pattern packages and the baseline skips (system-config.md "Left
   out of the KDE edition": Kontact/Akonadi, KDE games, printing, PackageKit).
2. The 49 `varanus-desktop-kde (planned)` baseline entries. A conditional entry stays
   conditional, as in `(signon-kwallet-extension if signond)`.
3. decisions.md "Desktop Recommends" (gvfs with its backends and fuse, adwaita-fonts,
   cantarell-fonts, xdg-desktop-portal-gtk, gstreamer-plugins-good(-gtk), udisks2,
   gstreamer-plugins-bad, geoclue2), plus flatpak, flatpak-remote-flathub,
   discover6-backend-flatpak and google-noto-coloremoji-fonts.

Completeness check: `tools/tw-pkg plan ./varanus-desktop-kde-*.rpm` lists what stock would
add through Recommends. Each package it reports gets a Requires or a baseline skip.
Alternatives: keep `pattern:kde` installed (decisions.md says no patterns); one big
`varanus-base` (breaks "keep varanus-base desktop-agnostic", decisions.md "Desktop").

### D3. The geoclue drop-in ships in `varanus-settings`
Location is off on every edition (`specs/location-service`), so the drop-in goes in the
desktop-agnostic package, not in `varanus-desktop-kde` (decisions.md "Desktop"). It sets
`enable=false` for each network and modem source. The file name sorts early (`20-`), so a
user's file such as `90-location.conf` overrides it. geoclue reads drop-ins only from
`/etc/geoclue/conf.d/` (docs/research/geoclue.md), so `varanus-settings` ships
`20-varanus-location.conf` there as `%config(noreplace)`. It owns the directory with `%dir`
and doesn't require geoclue2. The geoclue demo agent stays in place: with no sources on,
it has nothing to authorize. Decision: decisions.md "Location service off by default"
(2026-12-13).
Alternatives: mask `geoclue.service` (apps that call it would wait for a D-Bus timeout,
and turning it back on takes root and `systemctl unmask`, not a config file); ship it in
`varanus-desktop-kde` (each future edition would need a copy); leave geoclue out
(the user asked for it to be required).

### D4. Login: SDDM through Tumbleweed's `display-manager.service`
Varanus adds no display-manager logic of its own. It relies on `sddm-qt6` → `xdm` →
`display-manager.service`, whichever default display manager Tumbleweed selects, and its
presets. If task 2.3 shows the service isn't enabled or the default target isn't
graphical on a Requires-only install, `varanus-desktop-kde` ships a preset line
(`enable display-manager.service`). The installer post script then runs `systemctl
set-default graphical.target`. A package scriptlet must not change the default target.
Alternatives: enable `sddm.service` directly (bypasses Tumbleweed's display-manager
alternatives); autologin (no login screen, KWallet stays locked).

### D6. KDE defaults ship in a subpackage, `varanus-desktop-kde-settings`
KWallet is off by default (user, 2026-12-14; decisions.md "KWallet off by default"), through
`/etc/xdg/kwalletrc`. The meta-package goes away when a user removes a default app, and its
files with it, so the file is in a subpackage that requires no app.
The same subpackage sets SDDM's theme to KDE's Breeze, in
`/usr/lib/sddm/sddm.conf.d/50-varanus-theme.conf` (user, 2026-12-14). Without a theme SDDM uses its
built-in one, and that one's on-screen keyboard covers the password field
(docs/research/desktop-kde.md "VM run"). Stock Tumbleweed gets its theme from
`plasma6-sddm-theme-openSUSE`, which is openSUSE branding. Breeze comes with plasma6-desktop, so
it adds no package. An admin's file in `/etc/sddm.conf.d/` wins (sddm.conf(5)). The branding change
may replace it.
Alternatives: in `varanus-desktop-kde` (`zypper rm kate` would turn KWallet back on); in
`varanus-settings` (it stays desktop-agnostic).

### D5. Drift tool: the stand-in goes once the package is on OBS
`VARANUS_EXTRA` becomes empty, because the product file names both metas. The solve
adds our OBS repos, so this step waits until `varanus-desktop-kde` is published in
`:Core`. Then the baseline's `(planned)` entries that the job reports as stale come out.

## Risks / Trade-offs

- [The install grows by the whole Plasma and gaming set, which makes the ISO test slower] →
  Only our meta-packages come from OBS (a few KB). The ISO test uses `MIRROR=1`.
- [Plasma features that ask for a location (Night Light's automatic mode, weather
  widgets) get nothing while location is off] → They fall back to manual settings. The
  research note says how to turn location on. The first-boot helper may offer it later.
- [A user who removes one default app also loses `varanus-desktop-kde`, and new Requires
  stop arriving] → The same trade-off as `varanus-gaming` (docs/research/kmp.md). The drift
  job reports changes to the maintainers, not to users.
- [The list can drift from Tumbleweed (a renamed KDE package breaks the install)] → The
  `recommends-drift` job and the container
  install test. OBS doesn't check a meta-package's runtime Requires (inferred).
- [Software rendering in a VM may be too slow for the login test] → The ISO test checks
  the session over ssh (`loginctl`, `plasmashell`) and takes one screenshot. It doesn't
  measure frame rates.

## Migration Plan

1. Run the experiments (geoclue, display manager), then local builds and container tests.
2. With the user's OK: push `varanus-settings` and `varanus-desktop-kde`, then the
   `varanus-installer` bump, to `:Core`. Request an ISO rebuild in `:Images`.
3. Run the ISO test with Secure Boot on and off.

Rollback: revert the product file (varanus-installer, previous version) and rebuild the
ISO. Installed systems keep the desktop. Nothing is removed from them.

## Open Questions

None left. Night Light uses GeoClue through Qt Positioning, and falls back to fixed times
without a location (docs/research/geoclue.md, 2026-12-14).
