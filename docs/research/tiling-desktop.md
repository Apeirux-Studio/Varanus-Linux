# Tiling desktop: compositor and shell bake-off (2026-12-27)

Goal (user, 2026-12-27): a tiling desktop as good for gaming as KWin, with niri-style
scrolling and the Noctalia shell, or a better shell if one turns up. If it needs new code,
that is its own project, packaged into Varanus when done. Started from KineticWE (a KWin
fork that does this). Nothing here is decided: see "Decision rule" at the end.
Status: source survey done (below); stage 1 run for B on 2026-12-27, for A (without
PlasmaZones) and C on 2027-01-01, 0 failures each ("Stage 1 results"); A with PlasmaZones and
the control not run; stages 2 and 3 not run.

## What exists (2026-12-27)

| Project | What it is | License | Tumbleweed |
|---|---|---|---|
| [KWin](https://invent.kde.org/plasma/kwin) | Plasma's compositor | mainly GPL-2.0-or-later (REUSE, several files) | `kwin6` 6.8.4 |
| [Umbriel](https://github.com/noctalia-dev/umbriel) | wlroots 0.20 compositor by the Noctalia team: scrolling, dwindle, master, stacking layouts, tab groups | MIT | `umbriel` 1.1.0 (upstream 1.1.0) |
| [niri](https://github.com/niri-wm/niri) | Smithay scrolling compositor | GPL-3.0-or-later | `niri` 26.04 |
| [Hyprland](https://github.com/hyprwm/Hyprland) | own compositor library; dwindle, master | BSD-3-Clause | `hyprland` 0.57.2 |
| [cosmic-comp](https://github.com/pop-os/cosmic-comp) | COSMIC's compositor ([cosmic-epoch](https://github.com/pop-os/cosmic-epoch) is the full desktop, about 30 parts); auto-tiling per workspace | GPL-3.0-only | `cosmic-comp` 1.7.0 |
| [Noctalia](https://github.com/noctalia-dev/noctalia) | shell: bar, dock, launcher, notifications, lock screen, OSDs, settings. C++23, Wayland and OpenGL ES, no Qt or GTK | MIT | `noctalia` 5.8.0 (upstream 5.8.0), `noctalia-greeter` |
| [PlasmaZones](https://github.com/phosphorworks/PlasmaZones) | KWin effect plus daemon: snapping, auto-tiling (Luau algorithms), niri-style scrolling, chosen per monitor | GPL-3.0-or-later | no |
| [Karousel](https://github.com/peterfajdiga/karousel) | KWin script, scrolling; no multi-monitor | GPL-3.0 | no |
| Krohnkite | KWin script, dynamic tiling | not checked | `krohnkite` 0.9.10.0 |
| [KineticWE](https://gitlab.com/theblackdon/kineticwe) | fork of KWin 6.7.80 with tiling in the core, plus a fork of Noctalia (`noctalia-kwe`) | GPL | no (OBS `home:benyx31:kineticwe`) |

Tumbleweed versions from `tools/tw-pkg search` on 2026-12-27. Licenses from each repo's
LICENSE file or Cargo.toml; Karousel's from its GitHub page, Krohnkite's and KineticWE's
exact terms not checked.

### KineticWE (commit 20d924c634e3, 2026-11-12)
- Tiling lives in the compositor: `src/tiling/` (3,789 lines) and the layout engines in
  `src/tiles/` (7,395 lines), hooked into `workspace.cpp`, `placement.cpp`,
  `useractions.cpp` and the scripting wrapper.
- Its scrolling layout "Emerge" is ported from PlasmaZones' engine; input and rendering
  (Phase C) are not done (`docs/emerge.md`).
- `docs/kineticwe-2.0.md` (approved, not implemented) also forks xdg-desktop-portal-kde and
  replaces PowerDevil with a module in the shell.
- Its README: beta, partly written with LLM tools, not for daily use, and it must be rebuilt
  for every Qt update because KWin uses Qt's private APIs.
- Lag: based on KWin 6.7.80 while Tumbleweed ships 6.8.4 and upstream master is 6.8.80.
- Lesson for us: a fork means rebasing about 11,000 lines on each KWin feature release.

### PlasmaZones (commit fa70ad835dfe, 2026-12-27; release 3.7.0 of 2026-12-19)
- Needs KWin 6.7 or later (`find_package(KWin 6.7 REQUIRED)`), Qt 6 private modules
  (GuiPrivate, ShaderToolsPrivate, WaylandClientPrivate), Vulkan, KF6 ColorScheme and
  Kirigami, epoxy. Links `KWin::kwin`, so it must be rebuilt for each KWin version; on OBS a
  `kwin6-devel` update triggers that rebuild by itself.
- Its build downloads four pinned Phosphor tarballs (`cmake/PlasmaZonesDependencies.cmake`:
  phosphor-libs, phosphor-engine-libs, phosphor-components, phosphor-shader-packs). OBS
  builds have no network: a package would carry them as sources.
- Upstream fixed fullscreen Proton games on scrolling screens (PR #1116) and tests
  gestures on a nested KWin 6.8.4 (PR #241).

### Noctalia and KWin (commit d928fbf17a70, 2026-12-27)
Upstream has a `kde` backend (`src/compositors/kde/`: workspaces through
`org_kde_plasma_virtual_desktop`, the active window). KineticWE's 2.0 plan notes it has no
output backend. KWin has layer-shell, so Noctalia's surfaces can run on stock KWin
(inferred from the source; not yet run).

## Source survey (2026-12-27)

`tests/tiling/source-survey.sh [DIR]` clones each compositor and counts the source files
that name each protocol, then lists the handler files. Commits: kwin 90f085730311
(2026-12-27), Hyprland 264cd9e680cb (2026-12-26), umbriel b68c28b49ea4 (2026-12-27),
cosmic-comp 2b5c481f8bd4 (2026-12-23), niri d6754e6ceac9 (2026-12-26).

| Protocol (what it gives a game) | KWin | Hyprland | Umbriel | cosmic-comp | niri |
|---|---|---|---|---|---|
| tearing-control (low latency fullscreen) | yes | yes | yes | no | no |
| color-management (HDR) | yes | yes | yes | no | no |
| linux-drm-syncobj (explicit sync; NVIDIA) | yes | yes | yes | yes | no |
| fifo-v1 (frame pacing for Proton/DXVK) | yes | yes | no | no | no |
| commit-timing (frame pacing) | yes | yes | no | no | no |
| VRR | yes | yes | yes | yes | yes |
| direct scanout | yes | yes | yes | yes | yes |
| ext-workspace (generic workspaces for Noctalia) | no (own protocol) | yes | yes | yes | yes |
| layer-shell (Noctalia's surfaces) | yes | yes | yes | yes | yes |

"Yes" means a handler is registered: kwin `src/wayland/*_v1.cpp`, Hyprland
`src/protocols/*.cpp`, Umbriel `wlr_*_create` calls and `wp_color_manager_v1`, cosmic-comp
`src/wayland/handlers/`, niri `*State::new`. "No" means no source file names it. The
VRR and scanout rows are counted matches, not handlers. This shows what the code supports,
not how well it works: latency and frame pacing need real hardware (stage 3).

Other findings from the source and docs:
- niri runs X11 apps through `xwayland-satellite` (`src/utils/xwayland/satellite.rs`); its
  wiki suggests gamescope for fullscreen games (`docs/wiki/Application-Issues.md`).
- Umbriel's `umbriel outputs` reports why direct scanout is off, and VRR can follow a window
  rule (`docs/user/display-features.md`). It pins wlroots to 0.20.x.
- cosmic-comp tiles by itself but has no scrolling layout.

## Candidates

| | Compositor | Tiling | Shell | New packages |
|---|---|---|---|---|
| A | KWin 6.8.4 | PlasmaZones 3.7.0 | Noctalia, no plasmashell | PlasmaZones; a session file |
| B | Umbriel 1.1.0 | built in | Noctalia | none |
| C | cosmic-comp 1.7.0 | built in | Noctalia, no cosmic-panel | a session file |
| Control | Hyprland 0.57.2 | built in | Noctalia | none |
| Feel reference | niri 26.04 | built in | Noctalia | none |
| Baseline | today's Varanus Plasma | none | Plasma | none |

Not candidates: KineticWE (beta, lags KWin, a fork); a new compositor or shell (only if
the bake-off finds a gap that no candidate fills).

## Stage 1: VM, functional (can run now)

Base: the installed disk of the last `tests/installer/agama-vm-test.sh` run
(`build-out/vm/agama-run/disk.qcow2`), one qcow2 overlay per candidate so the base stays
unchanged. Install each candidate's packages with `zypper in` (Requires only, as on
Varanus), then log in to its session from SDDM. Test script: `tests/tiling/vm-bakeoff.sh CANDIDATE`.

Checks per candidate:
1. Packages: count and size added (`tools/tw-pkg plan`); nothing needed is only a
   Recommends.
2. Session: SDDM lists it, it starts, no core dumps (`coredumpctl`).
3. Protocols: `wayland-info` agrees with the source survey.
4. Noctalia: bar, workspaces widget, taskbar, launcher, notifications, lock screen, tray,
   session actions, OSDs work.
5. Apps: a Qt app (Dolphin), a GTK app, an X11 app, Steam starts and logs in to its UI,
   Brave.
6. Portals: screenshot and screen share (`xdg-desktop-portal`), file chooser, the portal
   backend in use.
7. Games in the VM: `vkcube` fullscreen and windowed, gamescope nested.
8. Settings: what still needs KDE System Settings or COSMIC Settings (displays, input,
   keyboard layouts), and whether it works without its own shell.

A VM can't show VRR, tearing, HDR or real direct scanout; those wait for stage 3.

### Stage 1 results (2026-12-27, 2027-01-01)
Run: `tests/tiling/vm-bakeoff.sh B|A|C` (about 10 to 15 min each; `KEEP=1` leaves the VM up,
`STEAM=0` skips Steam). Base: B on the Agama install of 2026-12-27 16:35, A and C on the one of
2026-12-31 (both kernel `7.4.0-1-cachyos`, Secure Boot on); `-vga std`, llvmpipe and lavapipe.
Logs and screenshots: `build-out/vm/tiling-<candidate>/`. A ran without PlasmaZones (not
packaged yet), so its windows float: it tests KWin plus Noctalia, not the tiling.

| Check | B: Umbriel 1.1.0 + Noctalia 5.8.0 | A: KWin 6.8.4 + Noctalia 5.8.0 | C: cosmic-comp 1.7.0 + Noctalia 5.8.0 |
|---|---|---|---|
| 1. Packages | `umbriel noctalia`: 16 new, 86.4 MiB | `noctalia`: 10 new, 72.7 MiB (KWin is on Varanus) | `cosmic-comp xdg-desktop-portal-cosmic noctalia`: 12 new, 164.1 MiB |
| 2. Session | `umbriel.desktop` (packaged); Umbriel as a user service starts Noctalia; logind `Desktop=Umbriel` | ours: `kwin_wayland --xwayland --exit-with-session=bakeoff-session`; no plasmashell; logind `Desktop=KDE` | ours: `cosmic-comp bakeoff-session` (its command argument); no cosmic-session or cosmic-panel; autotile on; logind `Desktop=COSMIC` |
| 3. Protocols | see below | layer-shell, tearing-control, color-manager, fifo, ext-data-control, pointer-constraints, relative-pointer, content-type, presentation, xdg-decoration, KDE virtual desktops | layer-shell, ext-workspace, ext-image-copy-capture, both data-control, ext-foreign-toplevel-list, pointer-constraints, relative-pointer, ext-session-lock, presentation, xdg-decoration |
| 3. Absent | fifo, commit-timing, drm-syncobj | commit-timing, drm-syncobj, ext-workspace, screencopy and image-copy, wlr data-control, gamma-control, foreign-toplevel, ext-session-lock | tearing-control, color-manager, fifo, commit-timing, content-type, drm-syncobj, wlr screencopy, gamma-control, wlr foreign-toplevel |
| 4. Noctalia | its own backend | KDE backend (`kde-vd=yes`) | generic ext-workspace (no COSMIC backend) |
| 4. Notifications, tray | Noctalia owns both | Noctalia owns both | Noctalia owns both |
| 4. Panels, OSD | launcher, control center, session menu, volume OSD | same | same |
| 4. Lock | Noctalia's lock screen | KDE's (`kscreenlocker_greet`, run by KWin): KWin has no ext-session-lock | Noctalia's lock screen |
| 5. Apps | Dolphin, Zenity (GTK 4), XEyes (Xwayland), Brave, Steam (login window) run | same | same |
| 6. Portals | `-umbriel` + `-gtk`: ScreenCast source types 3, Screenshot v2, FileChooser v4 | `-kde` + `-gtk`: ScreenCast 7, Screenshot v2, FileChooser v4 | `-cosmic` + `-gtk`: ScreenCast 3, Screenshot v2, FileChooser v4 (without `-cosmic`: FileChooser only) |
| 7. Games | vkcube windowed and fullscreen (`umbriel msg`) | vkcube windowed; fullscreen not scripted (no action CLI) | vkcube windowed; fullscreen not scripted |
| 7. gamescope nested | vkcube segfaults in lavapipe ("Failed to get Wayland objects") | same as B | gamescope stops: lavapipe lacks `VK_KHR_present_wait` |
| 8. Settings | KDE System Settings opens; `umbriel outputs`, `color`, `tearing` | KDE System Settings opens; `supportInformation` over D-Bus | KDE System Settings opens; COSMIC Settings not installed |
| Core dumps | none from the session | none | none |

B's protocols: layer-shell, tearing-control, color-manager, ext-workspace, screencopy and
ext-image-copy-capture, both data-control, gamma-control, both foreign-toplevel,
pointer-constraints, relative-pointer, ext-session-lock, content-type, presentation,
xdg-decoration. Every candidate lacks drm-syncobj here (the VM's bochs DRM has no syncobj).
A lacks commit-timing although KWin's source registers it; it may need a real DRM device
(not checked). C's absent list matches the source survey. Recommends left out: B
`xdg-desktop-portal-gnome`, `gnome-keyring`, `ddcutil`, `google-noto-fonts`, a terminal, a
file manager; A and C `ddcutil`, `gnome-keyring` (Noctalia's). None are needed for these
checks. Noctalia Requires `git` and `qalculate`, so they are in every count.

Found on the way (each handled in the script):
- openSUSE's SDDM takes the autologin user from `/etc/sysconfig/displaymanager`
  (`DISPLAYMANAGER_AUTOLOGIN`). Empty there means no autologin, whatever `sddm.conf.d` says;
  the session still comes from `sddm.conf.d`.
- wlroots refuses llvmpipe without `WLR_RENDERER_ALLOW_SOFTWARE=1` (VM only; set through
  `~/.config/environment.d/`, which the user manager reads before it starts Umbriel).
- Umbriel shows its keybind sheet on the first start.
- Plasma's XDG autostart entries run in the Umbriel session too: `varanus-firstboot` and
  `xwaylandvideobridge` opened windows. A tiling edition would limit them (`OnlyShowIn`) or
  keep them on purpose.
- Chromium (Brave) moves itself to its own `app-org.chromium.Chromium-*.scope`, out of the
  unit that started it.
- (2027-01-01) Noctalia as a user service is outside the login session. Without
  `XDG_SESSION_ID` in the user manager's environment it logs "logind session lock monitor
  disabled", and `loginctl lock-session` locks nothing (seen on C). `start-umbriel` imports
  the whole login environment, so B had it; `bakeoff-session` passes it.
- (2027-01-01) Plasma's XDG autostart runs in A (`DesktopNames=KDE`) and partly in C: in A,
  "Plasma Session Restore" reopened the Brave window of the last Plasma session (C skips it by
  its condition); Varanus Setup, the Discover notifier and `xwaylandvideobridge` start in
  both. On C a black window is tiled at login; KWin hides `xwaylandvideobridge`'s X11 window
  and cosmic-comp doesn't, so it is likely that window (inferred, not checked).
- (2027-01-01) Noctalia shows its setup wizard on the first start. Its "Anonymous Startup
  Ping" is off there by default.
- (2027-01-01) KWin 6.8.4 advertises ext-data-control. Noctalia's KDE page says clipboard
  history doesn't work on KWin; that may be out of date (not tested).
- (2027-01-01) The 2026-12-31 base has the Agama test's `varanus-local` repo, which no longer
  refreshes: zypper exits 106 and the script accepts it.

### Script notes (2026-12-27)
Design read from the sources and `tools/tw-pkg info`; the B parts ran as the results say.
- Base: `build-out/vm/agama-run/` has `disk.qcow2`, `vars.bin` (MOK enrolled, Secure Boot
  on: use the `ms` OVMF code) and `key` (root ssh). User `gamer`, password `varanustest`
  (`agama-vm-test.sh`). Boot as `qemu_up` there does, overlay disk with
  `qemu-img create -b`. Helpers: `tests/lib/vm.sh` (`g`, `shot`, `keys`, `wait_ssh`).
- Session choice: `DISPLAYMANAGER_AUTOLOGIN="gamer"` in `/etc/sysconfig/displaymanager`
  plus an SDDM drop-in `/etc/sddm.conf.d/99-bakeoff.conf` with `[Autologin] User=gamer
  Session=<file>.desktop`, then restart `display-manager`. Avoids typing at the greeter.
- Commands in the session: `runuser -u gamer` with the environment of the Noctalia process
  (`WAYLAND_DISPLAY`, `DISPLAY`, `XDG_*`, `DBUS_SESSION_BUS_ADDRESS`, the compositor's
  socket); apps as transient user units (`systemd-run --user -M gamer@ --setenv=...`).
- Umbriel (B): `umbriel` Requires `xdg-desktop-portal-umbriel`, `adwaita-fonts`; it only
  *Recommends* `noctalia` and `xdg-desktop-portal-gnome`. Install `noctalia` explicitly
  (Varanus has Recommends off); `-gnome` isn't used (`umbriel;gtk`, and `-gtk` is on Varanus). Session file `umbriel.desktop` (`Exec=start-umbriel`).
  The packaged default config (`/usr/share/umbriel/config.toml`) has
  `# autostart = ["noctalia", "kitty"]` commented: write `~gamer/.config/umbriel/config.toml`
  from it with `autostart = ["noctalia"]`. Its terminal bind is `spawn kitty` (not on
  Varanus): the script makes it Konsole. Queries: `umbriel windows|workspaces|layers|outputs
  --json`; actions: `umbriel msg <action>` (as in the keybinds).
- Noctalia: `noctalia msg status` (JSON), `noctalia msg --help`; panels by
  `noctalia msg panel-open <id>` (clipboard, control-center, launcher, polkit, session,
  setup-wizard, test, tray-drawer, wallpaper); `NOCTALIA_LOG_LEVEL`.
  It picks its backend from `UMBRIEL_SOCKET`, `NIRI_SOCKET`, `HYPRLAND_INSTANCE_SIGNATURE`,
  then `XDG_CURRENT_DESKTOP` (contains "kde" or "plasma": the KDE backend)
  (`src/compositors/compositor_detect.cpp`). Noctalia Recommends `gnome-keyring`,
  `upower`, `power-profiles-daemon`, `ddcutil`.
- A and C sessions (2027-01-01): `tests/tiling/session/`. The start script sets
  `XDG_CURRENT_DESKTOP` (KDE, COSMIC) and `BAKEOFF_TARGET`, then runs the compositor, which
  starts `bakeoff-session` once Xwayland is up and exits when it does (KWin
  `--exit-with-session`; cosmic-comp runs its command argument, `src/lib.rs` "kiosk child",
  epoch-1.7.0). `bakeoff-session` passes the session's environment to systemd and D-Bus and
  starts the candidate's user target: Noctalia's packaged unit
  (`/usr/share/noctalia/assets/noctalia.service`), plus Plasma's `plasma-kded6` and
  `plasma-polkit-agent` for A. KWin hosts global shortcuts (no `plasma-kglobalaccel` unit
  on Tumbleweed). Model: KineticWE's `scripts/start-kineticwe.sh`.
  PlasmaZones isn't packaged yet: A ran without it; run A again once it's built
  (`/new-package`; its four Phosphor tarballs as sources).
- cosmic-comp (C): tiles when `~/.config/cosmic/com.system76.CosmicComp/v1/autotile` is
  `true` (cosmic-config, what COSMIC Settings writes). Tumbleweed's package has no session
  file or systemd units; upstream's `data/` has a launcher (`cosmic-service`) and units that
  it doesn't install.
- Noctalia on KWin is limited by design (Noctalia `docs/user/compositor-settings/kde.mdx`):
  no clipboard history, Noctalia screenshots, night light, keyboard-layout widget or
  Screen Time (KWin lacks data-control, screencopy, gamma-control, virtual-keyboard,
  foreign-toplevel); taskbar and dock go through an injected KWin script; on Plasma,
  notifications stay with Plasma's watcher. Whether notifications work with no plasmashell
  is a stage 1 check.
- Protocols to list from `wayland-info` (info, not pass/fail, except layer-shell):
  tearing-control, color-manager, linux-drm-syncobj, fifo, commit-timing, layer-shell,
  ext-workspace, wlr-screencopy, ext-image-copy-capture, ext-data-control, wlr-gamma-control,
  wlr-foreign-toplevel, ext-foreign-toplevel-list, pointer-constraints, relative-pointer,
  ext-session-lock, content-type, presentation. Packages: `wayland-utils`, `vulkan-tools`
  (vkcube), `libvulkan_lvp` (software Vulkan for the VM), `xeyes` for X11 and `zenity`
  for GTK 4.
- Portals without clicks: `busctl --user get-property org.freedesktop.portal.Desktop
  /org/freedesktop/portal/desktop org.freedesktop.portal.ScreenCast AvailableSourceTypes`
  and the same for Screenshot and FileChooser `version`.

### PlasmaZones package (2027-01-01)
`plasmazones/` 3.7.0, adapted from upstream's recipe (phosphorworks/packaging,
`plasmazones/rpm`). Repro, local build (obs-build doesn't fetch assets itself): copy the
directory to `build-out/pzsrc/plasmazones`, run
`tools/tw /usr/lib/build/download_assets --noassetdir .` in it, then
`tools/local-build build-out/pzsrc/plasmazones`.

| Check | Result |
|---|---|
| `download_assets` with `#/<name>` fragments | 8 assets fetched, digests checked, files named by the fragment |
| Offline build (`PHOSPHOR_DEPS_ARCHIVES`) | succeeds, about 7 min |
| rpmlint | 0 errors (`unstripped-binary-or-object` warnings, as in local klassy builds) |
| Private libraries | excluded from Provides and Requires |
| Install, session, tiling | not run |

From the source, not run: `plasmazones.service` is `WantedBy=plasma-workspace.target`, so
session A must want it itself; the daemon marks the session not presentable while that
target is inactive (`plasmazones/src/plasmaworkspace.cpp`), inferred to hold back OSDs only.
Upstream also publishes `home:fuddlesworth/plasmazones` on OBS (not used).

## Stage 2: tiling feel (user)

The user drives each candidate through the same tasks, in the VM or on a spare session:
open four windows and scroll through them; move a column; resize and cycle widths; stack
two windows in a column; float a dialog; send a window to another workspace; fullscreen a
game window and return; two monitors (the VM can add a second display); undo by mouse.
Score each 1 to 5 with a note. niri is the reference for what scrolling should feel like.

## Stage 3: real hardware (deferred)

The user has one machine. Real-hardware testing starts when Varanus is ready to be its
daily driver: the user backs up and installs Varanus on it (user, 2026-12-27). Stage 3 runs
there, after that install. So stage 1 must leave each surviving candidate installable as an
extra session next to Plasma (packages only, nothing that replaces Plasma's files), so the
user can switch at the login screen. For each surviving candidate:
- VRR engages in a fullscreen game; tearing engages when the game asks
  (Umbriel `umbriel tearing`, KWin and Hyprland logs); direct scanout active.
- HDR: a game or video with HDR output looks right (KWin, Hyprland, Umbriel only).
- Frame pacing: MangoHud frame-time log of the same Proton game and a native Vulkan
  game, 2 minutes each, at a fixed scene: average, 1% low, frame-time spread.
- Input feel: the user's judgment; no latency hardware.

## Decision rule

1. Gaming must-haves: VRR, tearing, explicit sync, direct scanout. HDR and fifo/commit-timing
   count for, not against. On the source survey this rules out niri and cosmic-comp as the
   gaming pick unless stage 3 shows the gap doesn't matter.
2. Then tiling feel (stage 2), then Noctalia integration (stage 1, item 4).
3. Prefer, in order: everything from Tumbleweed (B, control) > one package we maintain (A)
   > a new project.

What each outcome means:
- B or the control wins: a Varanus tiling edition: a pattern, config, branding and an
  installer choice. No compositor code.
- KWin wins on gaming but PlasmaZones falls short: our own KWin effect or work in
  PlasmaZones, in its own repo (GPL), packaged into Varanus. Not a KWin fork.
- A gap no candidate fills: scope a new project then, with the gap written down.

Whichever edition ships goes through an OpenSpec change and a decisions.md entry.

## Sources
- Clones at the commits above; KineticWE `README.md`, `docs/kineticwe-2.0.md`,
  `docs/emerge.md`; PlasmaZones `README.md`, `CHANGELOG.md`,
  `kwin-effect/CMakeLists.txt`, `cmake/PlasmaZonesDependencies.cmake`.
- [PlasmaZones PRs #241, #239, #1116](https://github.com/phosphorworks/PlasmaZones/pulls),
  [Karousel README](https://github.com/peterfajdiga/karousel), read 2026-12-27.
