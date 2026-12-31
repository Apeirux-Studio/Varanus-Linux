# Desktop look: candidate components (researched 2026-12-14)

Read from upstream repos, OBS and the KDE Store, and "unverified" unless "VM trial of the
parts" below says otherwise. Feeds decisions.md "Desktop look" and the
later OpenSpec change for it (after `add-desktop-kde`).

## Availability and license

| Component | In Tumbleweed? | Upstream | License | Note |
|---|---|---|---|---|
| Kvantum 1.1.9 | yes (`kvantum-qt6`, `kvantum-manager`) | tsujan/Kvantum | GPL | not chosen |
| Klassy 6.7.3 | no | paulmcauley/klassy, official OBS `home:paulmcauley` (`home:paul4us` is only a link to it) | GPL-2.0-or-later | builds on Tumbleweed; no 6.8 claim in release notes; the Qt 5 style is a CMake option (`BUILD_QT5`) |
| Panel Colorizer 8.3.0 | no | luisbocanegra/plasma-panel-colorizer, OBS `home:luisbocanegra` | GPL-3.0 | OBS package includes the C++ plugin; spec has `Requires: spectacle, glib2` only, but README lists python3-dbus and python3-gobject at runtime |
| Sweet Ambar Blue Plasma theme | no | KDE Store 1897309 (EliverLara), tarball only | CC BY-SA 4.0 | "based on Helium": also CC BY-SA 4.0 (see below). Metadata says Plasma 5 |
| Sweet repo (`Ambar-Blue` branch) | no | EliverLara/Sweet | GPL-3 | has a Plasma 6 global theme, Kvantum, Aurorae, SDDM (Qt 5 imports); sets Candy icons |
| BeautyLine | no | Garuda fork, gitlab.com/garuda-linux/themes-and-settings/artwork/beautyline | GPL-3.0 | author asks not to rebrand or modify (courtesy, not a license term) |
| Better Blur DX 2.6.0 | no (two OBS copies broken or disabled) | xarblu/kwin-effects-better-blur-dx | GPL-3.0 | needs the exact KWin build; "Plasma 6.8 support" since 2.6.0 |
| KDE Material You Colors 2.3.0 | no | luisbocanegra, OBS `home:luisbocanegra` | GPL-3.0 | needs python-materialyoucolor and pywal16 (also in that OBS project) |
| Union (KDE) | no | Plasma 6.8 opt-in | | not the default in 6.8 |

KWin plugins check the exact version: `KWIN_PLUGIN_VERSION_STRING` is "6.8.4" in
Tumbleweed's `kwin6-devel` (`usr/include/kwin/config-kwin.h`).

## Findings that drove the choices

- Better Blur DX: open issue #91 (games run slower or stutter, Plasma 6.6, AMD and NVIDIA),
  #97 (RDNA2 GPU resets on Plasma 6.7, fixed 2026-06-20), #134 (Fedora package pinned
  `kwin = 6.7.5`, upgrade left a black screen). Left out of the defaults.
- Panel Colorizer: open issue #603 (Plasma 6.8 crash loop). It needs
  `nativePanel.floatingDialogs` and `floatingDialogsAllowOverride` both on; the author
  couldn't reproduce. The Varanus preset keeps both off. #209 (crash on install) was a stale
  manually built plugin. Three releases since 2026-11-11.
- Sweet Ambar Blue colors against the Varanus palette (computed): white on `#0072ff` 4.29:1,
  inactive text `#666a73` on `#1c1c21` 3.13:1 (both under 4.5). Varanus navy `#060b12` on
  teal `#12a4bc` 6.64:1; white on deep teal `#0b7285` 5.59:1; light `#dae4ec` on surface
  `#1a2836` 11.63:1.
- Sweet's Aurorae decoration is the colored-dot style the user doesn't want. Aurorae still
  ships in Tumbleweed (`aurorae6` 6.8.4).

## Second pass: sources read for the proposal (2026-12-14)

Read from upstream sources, RPM contents and OBS's public API; nothing run in a session yet.

**Licenses.** Helium (github.com/mcder3/Helium-Plasma-Theme) is CC BY-SA 4.0 in its README,
license files and metadata. Sweet-Ambar-Blue's tarball carries the same license and credits
Helium. A recolored, credited derivative can ship under CC BY-SA 4.0.

**How Plasma 6.8.4 applies a vendor global theme** (plasma-workspace `startplasma.cpp`,
`klookandfeelmanager.cpp`, `shellcorona.cpp`):
- `LookAndFeelPackage` under `[KDE]` in a vendor `kdeglobals` names the theme. Tumbleweed's
  `plasma6-branding-openSUSE` does this in `/etc/xdg/kdeglobals`.
- At login, if `~/.config/kdedefaults/package` names another theme, Plasma writes the theme's
  `defaults` to `~/.config/kdedefaults/`. That is a defaults layer, so the user's own files win.
- The panel layout comes from the theme's `contents/layouts/org.kde.plasma.desktop-layout.js`,
  run only as the default layout. Inferred: a user who already has panels keeps them, but one
  who never picked a global theme gets the new colors and icons at the next login.
- Later edits to the theme's `defaults` don't reach a user whose `package` file already names it.
  A changed color file does (`ColorSchemeHash`).

**Components:**
- Klassy 6.7.3 (the latest release) builds in `home:paulmcauley` for Tumbleweed. Its Plasma 6.8
  work is in an unreleased branch, `6.8temp` (last commit 2026-11-14). Settings are in
  `klassy/klassyrc`, style and title bars both. Names: `widgetStyle=Klassy`,
  `library=org.kde.klassy`, `theme=Klassy`. VLC in Tumbleweed uses Qt 6, so `BUILD_QT5=OFF` looks safe.
- Panel Colorizer 8.3.0 builds in `home:luisbocanegra` for Tumbleweed. Its D-Bus service
  (`enableDBusService`, on by default) starts a Python process that needs dbus-python and
  gobject (`python313-dbus-python`, `python313-gobject`); switching it off in our layout should
  avoid that process. Its spec has `ExclusiveArch: x86_64`, which needs `x86_64_v3` for us. Issue #603 is still open.
- Sweet theme: the KDE Store tarball (2.3, 1.2 MB, sha256
  `ae18a0029f22f0a1925708bf467c2b3949360c483328b4cf44dcd0d6bf922a7c`) has expiring download
  links, so `#!RemoteAsset` can't use it. Source to use instead (checked 2026-12-14):
  `EliverLara/Sweet-kde` on GitHub, branch `Ambar-Blue`, commit `e8865ce` (2025-04-25), same
  license; not compared file by file with the tarball. Shipped from it: `plasma-theme/_service`
  pins the full commit `e8865ce93de520f9b1caf5a965fb2d68fed05370` (version
  `1.0.0+git20250425.e8865ce`), fetched by `obs_scm` on OBS. Most SVGs hardcode colors (`#0072ff`, `#161925`, `#101013`), so editing
  the `colors` file isn't enough: the SVGs need a color map too. KF6 still reads
  `metadata.desktop`, with a warning; ship a `metadata.json`.
- BeautyLine 3.0.5 (tag, 2026-07-18): 3174 files, 23 dangling symlinks, no `myrlyn` icon.
  `Inherits=hicolor,Adwaita,breeze`, so missing icons may come from Adwaita before Breeze. It
  carries other distros' logos; look at its `start-here*` icons before using one for the launcher.

## VM trial of the parts (OpenSpec `add-kde-look`, task group 1, started 2026-12-14)
An overlay of the Secure Boot off install from ISO Build15.2 (`build-out/vm/agama-run-nosb/`),
Plasma 6.8.4, Qt 6.12.1, snapshot 20261210. Driven by hand with the helpers in
`build-out/vm/look/env.sh` (not in git): `. build-out/vm/look/env.sh; up; wait_ssh`, then type
the password at SDDM. Screenshots in `build-out/vm/look/shots/`.

| Task | Result |
|---|---|
| 1.1 Klassy 6.7.3 (`home:paulmcauley`, 6.7.3-1.18) | **works**: `kwin_wayland` has `org.kde.klassy.so` loaded, Dolphin, Kate and KCalc have `klassy6.so`, title bars drawn, no Klassy or KDecoration lines in the journal, no core dumps from the session. The `6.8temp` branch isn't needed. Default settings and Breeze colors only |
| 1.2 Panel Colorizer 8.3.0 (`home:luisbocanegra`) | **works**: one pill per widget, no Python process of its own, no core dumps over 18 layout resets, 3 logins and one session of 11 minutes. Memory flat while idle (671 MB anonymous for 2 minutes, software rendering) |
| 1.3 Vendor default theme | **works from `/usr/etc/xdg/kdeglobals`**, see below |
| 1.4 Layout script parts | **work**, see below |
| 1.5 Sweet panel theme at `e8865ce` with a `metadata.json` | **works**: dock, launcher, calendar, tray popup, KRunner, tooltip and notification draw with no missing part. Logout screen not seen |

**Vendor default (1.3)**, with a trial global theme. The session's `XDG_CONFIG_DIRS` is
`~/.config/kdedefaults:/etc/xdg:/usr/local/etc/xdg:/usr/etc/xdg`.

| User | Result |
|---|---|
| New | theme, style, title bars, icons and both panels at the first login |
| Had logged in before, never picked a theme | gets colors, style, icons and panel theme; keeps the old panel |
| Had picked Breeze Dark | nothing changes |
| New user's account after `rpm -e klassy` and removing the vendor file | Breeze style, title bars and colors; keeps the two panels; no core dumps |

Not tried: Klassy removed while the vendor file stays (the package split rules that out).

**Layout script (1.4)**
- `applicationExists("<name>.desktop")` is right for RPM apps and for a desktop file in
  `/var/lib/flatpak/exports/share/applications` (a stub, not a real Flatpak app), even one added
  during the session.
- A pin of a missing app shows as a blank page icon, so the filter is needed.
- Sensors: `cpu/all/usage`, `memory/physical/usedPercent`; `gpu/all/usage` is in ksystemstats'
  6.8.4 source, but the VM has no GPU sensor. The face leaves out a missing sensor, so the pill shows
  CPU and memory.
- `dodgewindows` hides the dock for a maximized window. The pointer has to push against the edge:
  one touch shows only a glow. A test needs a second of motion along the edge.
- Brave's RPM (1.101.63) has `brave-browser.desktop`; its `com.brave.Browser.desktop` is a
  `NoDisplay` copy.

**Pills**
- Plasma's spacers ignore the margins Panel Colorizer adds, so margins push the clock off center:
  21 px at 1280 wide with 8 px on every pill, 0 with none. With margins on the launcher and system
  monitor only, it is 6.5 px at 1280 and 2.5 px at 1920, and the pills have enough padding.
- Why, and the fix (2026-12-15, task 5.4). The spacer (plasma-workspace 6.8
  `applets/panelspacer/main.qml`) sums the widgets' `Layout.preferredWidth` on each side and
  leaves out their `Layout.leftMargin`/`rightMargin`, which is how Panel Colorizer adds a pill's
  margin (8.3.0 `CustomBackground.qml`). The row is too wide by all the margins, and the layout
  shrinks both spacers by their size, the left one more. A negative margin on each expanding
  spacer, as wide as the margins it leaves out (the pills on its outer side, half the clock's),
  removes the overflow. Qt accepts negative Layout margins: an offscreen QML model of the bar went
  from 25.5 px to 0.5 px off center. Panel Colorizer applies settings to spacers only with
  `blacklistSpacers=false` and `blacklistIslandSeparator=false`; the fixed spacers then get an
  override with the pill switched off, and islands still work. In the VM (1280 wide, 12 px pill
  margins) the clock pill is 1 px left of center with one or three open apps, and 2 px with the
  input method widget (Japanese user). An override replaces the whole config, so it also needs
  the shadow colors: without them Panel Colorizer logs `TypeError: Cannot read property
  'sourceType' of undefined`. Not covered: the user moving or adding widgets later.
- Empty pills (2026-12-15, task 5.4). A widget with nothing to show still gets a pill, and Panel
  Colorizer 8.3.0 has no setting against it: its overrides only switch on busy, needs attention,
  hovered and expanded (`utils.js` `getItemCfg`), and it draws a pill around any width, its
  border only from 2 px. Plasma's panel gives an applet whose minimum width is 0 a cell as wide
  as the panel is thick (plasma-desktop 6.8.4 `containments/panel/main.qml`,
  `findPositive(applet.Layout.minimumWidth, availHeight)`), and only hidden status removes the
  cell (`AppletContainer.qml`).
  - Open apps with none open: the task manager keeps `Kirigami.Units.gridUnit`, 18 px, "for edit
    mode" (`applets/taskmanager/qml/main.qml`, `shouldShrinkToZero`). With the pill's side
    margins at 0 the empty pill was still 17 px wide in the VM. The user keeps the empty pill.
  - The input method widget (kimpanel): 0 px wide with no status icons and never hidden, so idle
    it took a 32 px cell plus its 24 px of margins at the tray pill's left. Margins of 12/0 on
    it and 0/12 on the tray left the 32 px. Varanus installs no input method, so it was always
    idle; the layout leaves it out (user, 2026-12-15). In the VM a Japanese user (`plasma-localerc`
    `LANG=ja_JP.UTF-8`, `LANGUAGE=ja`) got a tray pill like everyone else's, and after
    installing `fcitx5` and `fcitx5-mozc` (5.1.23) and choosing Fcitx 5 as the virtual keyboard
    (kwinrc `[Wayland] InputMethod`), fcitx5 put its own keyboard icon in the tray
    (StatusNotifierItem owned by fcitx5). Clock pill 2 px left of center for both users.
- Per-widget settings go in the widget's `configurationOverrides`, by widget id and name. An
  override replaces the whole widget config, so it needs every key.
- System monitor: `[SensorLabels]` sets the names. Short names got cut off ("RA..."); a label of
  `RAM`, an em space, U+009C and `RAM` again fixes it (Qt shows the longest alternative that fits).
  The text face reads best; bars and pie have no names.
- Panel Colorizer logs a QML binding loop for `configurationOverrides` at start; no visible effect.

**Sweet's SVGs**
- 91 SVG files, 192 different color strings, also as `rgb()` and 3-digit hex. Visible accents:
  `#0072ff`, `#3daee9`, `#3daee6`, and a green to purple gradient under open widgets and tabs
  (`tabbar.svg`, with `#5433ff`, `#20bdff`, `#a5fecb`). Surfaces: `#161925`, `#101013`, `#12141e`,
  `#1c1c21`, `#25252c`. Many others are margin hints, Inkscape page colors or stylesheet
  defaults that Plasma replaces. Full list: `python3 -I build-out/sweet-kde/colors.py
  build-out/sweet-kde` (not in git).
- Recolor (2026-12-15, `plasma-theme/`): `colormap` lists 116 colors; grays (channels within 16)
  stay by rule. Most pure primaries (`#ff00ff`, `#00ff00`, `#0000ff`) are in Plasma `hint-*`
  elements or have zero opacity; a few are in unnamed sketch elements of `background.svgz`. Blue
  and violet ones are mapped anyway, so the build's check can be "no blue left". The built RPM has
  none of Sweet's blues (the source has 358 `#0072ff` in `widgets/` alone), and a build with one
  map line removed fails with "unknown color". Sweet's `colors` file is left out so the panel
  text follows the system color scheme: from KDE's Plasma theme docs, not yet seen in the VM
  (task 5).
- The trial's layout script, the base for task 4.1, is `build-out/vm/look/layout.js` (not in git).
  Its launcher icon is `applications-all-symbolic`, from Breeze.
- After a live theme switch the dock had a white hairline until the next login. Not a theme bug.
- Popups are see-through and the VM showed no blur behind them. Check on hardware (task 6.2).

- Klassy and Panel Colorizer 8.3.0 (`home:luisbocanegra`) install together on this snapshot with no
  conflict. The author's Klassy RPM pulls about 60 packages, mostly Qt 5 and KF5 (its Qt 5 style).
- Klassy also ships its own global themes, color schemes, Plasma themes and icon themes
  (`klassy`, `klassy-dark`), so System Settings lists them. It owns no `klassyrc`.
- `python313-dbus-python` and `python313-gobject` are already on the installed system. No package
  is named `python3`.
- Read from Panel Colorizer's source, not tried: `hideWidget=true` hides its own icon outside edit
  mode, and `globalSettings` (JSON) is merged over the built-in defaults, so the layout script
  needs only the keys it changes. Both floating-dialog options are off by default;
  `enableDBusService` is on by default.
- Read, not tried: the system monitor widget's sensors are JSON lists, `highPrioritySensorIds`
  and `totalSensors`, with the face in `chartFace`.
- SDDM ignored an `[Autologin]` drop-in in `/etc/sddm.conf.d/` with
  `Session=plasmawayland.desktop`. Cause (2026-12-22, `sddm-qt6` 0.21.0+git57, VM): Tumbleweed's
  SDDM takes the autologin user from `DISPLAYMANAGER_AUTOLOGIN` in
  `/etc/sysconfig/displaymanager` and ignores `User=` in the drop-in (also `Relogin=true`, and
  the drop-in under `/usr/lib/sddm/sddm.conf.d/`). With the variable set, the drop-in's
  `Session=` is used; without it SDDM tries the vendor default `default.desktop`, which doesn't
  exist. Each display manager restart autologins again. Used by
  `tests/varanus-firstboot/vm-test.sh`.

## Packages (task group 4, 2026-12-15)
- Recommends (task 4.3): `tools/tw-pkg plan` of the whole KDE desktop with and without the look's
  RPMs (local builds, snapshot of 2026-12-15). The look adds its own six packages (look,
  meta-package, Klassy, Panel Colorizer, BeautyLine, panel theme) and no other package. None of
  them has Recommends, Supplements or Suggests, and the stock-Tumbleweed extras are the same 240
  packages either way. Nothing new to triage.
- Install test (task 4.2): `tests/varanus-desktop-kde/install-test.sh` checks the look's files, that
  every name in the theme's `defaults` and every widget in its layout script is on disk, that
  `zypper rm klassy` takes only the look and the meta-package, and that removing Kate keeps the
  look. A later run (2026-12-15) adds that `zypper rm -D spectacle` plans only Spectacle and the
  meta-package. Rerun 2026-12-15 with the 4.4 fixes (command in the script's header): all 107
  checks pass. An earlier run that day had 100 pass and 7 fail, all for one reason outside
  Varanus: Tumbleweed's `repo-oss` `repomd.xml` (revision 1797174418) names an `appdata-icons`
  file, and MirrorCache sends that file to a mirror that lacks it (mirror.siena.edu, 404 from
  both cdn.opensuse.org and download.opensuse.org). After the desktop install the repo is the
  `openSUSE:repo-oss` service repo on cdn.opensuse.org, which gets a single redirect and fails
  every refresh (the three `locale()` checks, GStreamer, `dup`). A plain container's repo uses
  a metalink, falls back to a mirror with the file (ftp.fau.de: 200), and refreshes cleanly, even
  with `libzypp-plugin-appdata` installed and keys imported again. By the rerun the problem
  had gone; not checked whether that mirror synced or MirrorCache stopped choosing it.
- Package review (task 4.4, `package-reviewer`, all five packages): fixes applied and rebuilt
  2026-12-15. Every package builds with no rpmlint warning except Klassy's upstream
  `gzipped-svg-icon` (and `unstripped-binary-or-object`, which only local builds report).
  Panel Colorizer's 14 translations carry `%lang` through `%find_lang` and stay in the main
  package (a `-lang` subpackage is only Supplemented, which Varanus ignores). Icon caches: since
  hicolor-icon-theme moved `%icon_theme_cache_post` to a file trigger, gtk3-tools' trigger on
  `/usr/share/icons` writes `icon-theme.cache` for every theme with an `index.theme`, and on
  removal skips themes that are gone. BeautyLine and Klassy's two icon themes therefore own
  their cache as `%ghost` (`%icon_theme_cache_create_ghost`), as Adwaita and Breeze do.

## VM test of the look (task 5.1, 2026-12-15)
`tests/installer/look-check.sh` (sourced by `tests/installer/agama-vm-test.sh`, helper
`tests/installer/look_vm.py`). Developed in the look VM with our local RPMs and a new user; all its
checks pass there.

Full install runs, 2026-12-15, with the five packages from task 4.4 served locally:
`MIRROR=1 LOCAL_RPMS="build-out/klassy build-out/plasma-panel-colorizer
build-out/beautyline-icon-theme build-out/plasma-theme build-out/desktop-kde"
[SECUREBOOT=0] tests/installer/agama-vm-test.sh` (stock Agama ISO).

| Run | Boots checked | Result |
|---|---|---|
| Secure Boot on | kernel-default 7.3.8-1, then kernel-cachyos 7.3.8-1 | 89 pass, 0 fail |
| `SECUREBOOT=0` | kernel-cachyos 7.3.8-1 | 68 pass, 0 fail |

On each boot: theme, Klassy style and title bars, colors, panel theme and BeautyLine icons in
use; the top bar's widgets in order and the dock; exactly two panels; pins `steam`, Lutris,
Konsole, Dolphin (the installed default apps); a maximized Konsole at y=36 reaching the bottom
edge; dock hidden (1 color in its box), then back (1292 colors); no core dumps. Screenshots
(`build-out/vm/agama-run{,-nosb}/*-plasma.ppm`, `*-maximized.ppm`, `*-dock-back.ppm`) show the
pills, the centered clock and the dock as designed, and match across all three boots.

Seen in the screenshots, not part of the look's checks: Konsole's terminal keeps Breeze's
default background (the look sets no Konsole profile), and under kernel-cachyos the shell prompt shows
the host name `cachyos`. The installed system sets no host name, so the kernel's built-in
default shows: `kernel-cachyos/config.cachyos` has `CONFIG_DEFAULT_HOSTNAME="cachyos"`, and the
same install's journal says `localhost` under kernel-default. Not a look issue; a fix belongs in
`kernel-cachyos/config.varanus` (docs/roadmap.md).

Rerun for task 5.4, 2026-12-15, the same command, with the 0.2.0 `desktop-kde` RPMs (clock
centered, no input method widget, Konsole profile, plain desktop) and the extended
`look-check.sh`:

| Run | Boots checked | Result |
|---|---|---|
| Secure Boot on | kernel-default 7.3.8-1, then kernel-cachyos 7.3.8-1 | 101 pass, 0 fail |
| `SECUREBOOT=0` | kernel-cachyos 7.3.8-1 | 74 pass, 0 fail |

On each boot, besides the checks above: the top bar in full order (launcher, open apps, clock
between two spacers, system monitor, tray, Panel Colorizer); no pins in the top bar's open apps;
only the plain desktop (`org.kde.desktopcontainment`); five pills with their top border at
y=2; the clock's pill 2.0 px left of center; Konsole on the Varanus profile; the dock pins
`steam`, Lutris, Konsole, Dolphin; the dock back with 1284 colors. The screenshots
(`build-out/vm/agama-run{,-nosb}/`) match across the three boots: no input method cell in the
tray, the empty open-apps pill holds Konsole once it opens, navy Konsole background. Logs:
`build-out/vm/look-54-sb2.out`, `look-54-nosb.out`. A first Secure Boot run
(`look-54-sb.out`) failed only the pin check on both boots, a test bug: the pill measurement
reused the variable that held the panel read. Its logged panel line showed the right four pins;
the check now reads the dock's own `launchers` line.

From the published repos (task 6.1, 2026-12-16): the four packages and `varanus-desktop-kde`
0.2.0 built on OBS (`:Core`, `x86_64_v3`; rpmlint clean except Klassy's upstream
`gzipped-svg-icon`), `tests/installer/mirror-repos.py`, then `MIRROR=1
tests/installer/agama-vm-test.sh` with no `LOCAL_RPMS`: Secure Boot on, kernel-default 7.3.8-1
then kernel-cachyos 7.3.8-1 (OBS rebuild 7.3.8.1-1.6), 100 pass, 0 fail. The same checks as the
5.4 rerun, less the one for unsigned local packages. The mirror's log shows `klassy-6.7.3-1.1`,
`plasma-panel-colorizer-8.3.0-1.1`, `beautyline-icon-theme-3.0.5-1.1`,
`varanus-plasma-theme-...-1.1` and `varanus-desktop-kde{,-look,-settings}-0.2.0-2.1` fetched
from it. Log: `build-out/vm/look-61-repos.out`. The install took 98 minutes, slow Tumbleweed
mirrors (docs/research/mirrors.md).

| What | How it is read |
|---|---|
| Theme in use | `kreadconfig6` in the user's systemd manager, whose `XDG_CONFIG_DIRS` starts with `~/.config/kdedefaults`; `org.kde.klassy.so` mapped in `kwin_wayland`, `klassy6.so` in Konsole |
| Panels and pins | `AppletOrder`, `location` and `launchers` in `plasma-org.kde.plasma.desktop-appletsrc` |
| Maximized window | a KWin script over D-Bus (`/Scripting` `loadScript`, then `run`) maximizes Konsole; a second one `print()`s its geometry to the journal: 1280x764 at 0,36 on 1280x800 |
| Dock hides and comes back | distinct colors in the dock's box (320x56 at the bottom center) of the screenshot: 1 when hidden, 1660 when shown |

- Pointer: QEMU's HMP `mouse_move` and the guest's vmmouse (the active absolute mouse with
  `-vga std` on q35) don't move KWin's pointer. A hot-plugged `usb-tablet` moved with QMP
  `input-send-event` does. The dock comes back after about one second of sliding along the
  bottom edge; separate short moves only show the edge glow.
- Tumbleweed's `uptime` has no `-s`; the core dump check uses `/proc/stat` `btime` as `-S @<epoch>`.

## Scenarios by hand (task 5.2, 2026-12-15)
In the look VM, `build-out/vm/look/`: an overlay on a copy of the `SECUREBOOT=0` run's installed
disk above (kernel-cachyos, the five local packages). Helpers: `env.sh` and `login.sh` there
(`loginas USER`, `state USER`, `png NAME`); screenshots in `build-out/vm/look/shots/` and `review/` (the set for task 5.3). Each
"logs in again" is a fresh SDDM login after the user's sessions were ended.

| Scenario (spec) | What was done | Result |
|---|---|---|
| All installed (Pinned apps) | stub `brave-browser.desktop` and `com.discordapp.Discord.desktop` in `/usr/share/applications`, then a new user's first login | dock pins Brave, Steam, Lutris, Discord, Konsole, Dolphin in that order, BeautyLine icons for all six (`pins-six.png`) |
| Changed panels | that user unpins Discord (plasmashell `evaluateScript`); the Varanus layout script gets an extra Trash widget in the dock; log in again | five pins, no Trash widget: the user's panels stay |
| Another global theme | a new user (Varanus at first login) runs `lookandfeeltool -a org.kde.breezedark.desktop`; log in again | Breeze Dark, Breeze style and title bars, `breeze-dark` icons, default panel theme; still two panels |
| Back to Varanus | the same user runs `lookandfeeltool --apply io.github.nwyfre.varanus.desktop --resetLayout`; log in again | Klassy, Varanus colors and panel theme, BeautyLine, top bar and six pins (`back-to-varanus.png`) |
| User from before this change | `rpm -e --nodeps varanus-desktop-kde-look`, a new user logs in (Breeze, one bottom panel, pins System Settings, Discover, file manager); the look RPM goes back in (`rpm -V` clean); log in again | panels and pins unchanged; the theme switches to Varanus, since the user never picked one (`old-before.png`, `old-after.png`) |
| Flatpak app | `flatpak install flathub org.kde.kcalc` (runtime `org.kde.Platform` 6.11), run in a Varanus session | starts; maps the runtime's `plugins/styles/breeze6.so`, so Breeze widgets in the Varanus colors, Klassy title bar from KWin; no core dump (`flatpak-kcalc.png`) |
| Remove Klassy | `zypper -n rm klassy`; log in again | removes exactly `klassy`, `varanus-desktop-kde`, `varanus-desktop-kde-look` (package lists before and after); vendor `kdeglobals` and `klassyrc` gone; Plasma starts with Breeze style, title bars, colors and icons, no Klassy in `kwin_wayland`, no core dump; the user's two panels stay (`no-klassy.png`) |

- Remove Klassy again (task 5.4, 2026-12-15), with the 0.2.0 RPMs where `varanus-desktop-kde`
  requires Klassy, not the look (task 4.5), on a reset overlay and a new user `rk`:
  `zypper -n rm klassy` removes exactly `klassy` and `varanus-desktop-kde` (package lists before
  and after); all 87 other requirements of the meta-package are still installed; the look's
  files stay. Logged in again: the settings still name Klassy (theme defaults), but neither
  `kwin_wayland` nor Konsole maps it, so title bars and style are Breeze; Varanus colors, panel
  theme, BeautyLine, both bars, the plain desktop and Konsole's Varanus profile stay; no core
  dump (`build-out/vm/look/shots/no-klassy-5.4.png`).
- With BeautyLine gone, the Brave stub's pin is blank: its `Icon=brave-browser` exists in
  BeautyLine only. The real Brave RPM ships its own icon (not checked here).
- Klassy: each user's `~/.config/klassy/klassyrc` holds only `[Global] LookAndFeelSet=...`, not
  a copy of the vendor values. Whether saving Klassy's settings dialog copies them is not tested.

## Ship (task group 6, 2026-12-16)
- 6.1, from the published repos: see "VM test of the look" above (100 pass, 0 fail).
- 6.3, Recommends after publishing: `tools/recommends-drift` on snapshot 20261214 printed
  `review=0 stale=0` (digest `d8156bae0c4243d3`), with `varanus-base` 0.6.4 built in `:Core`
  (`x86_64_v3`, `varanus-base-0.6.4-1.1`). Its one item from the first run,
  `tuned-bash-completion`, is now required (`Requires: (tuned-bash-completion if tuned)`).
- 6.2, on hardware: not yet. Open: GPU use in the system monitor pill on AMD, Intel and NVIDIA;
  blur behind popups (the VM showed none, "Sweet's SVGs" above); whether a hybrid laptop's
  second GPU still sleeps with the pill on. The spec marks the GPU scenario "not yet".

## To verify before shipping
All six were done before shipping; hardware checks are under "Ship" above.


1. Done 2026-12-14: Helium's license (above).
2. Done 2026-12-14: the Sweet panel theme works on Plasma 6.8 (VM trial above).
3. Done 2026-12-14: Klassy 6.7.3 works on Plasma 6.8.4 (VM trial above).
4. Done 2026-12-14: Panel Colorizer with the pill preset (VM trial above).
5. Done 2026-12-14: the vendor `kdeglobals` (VM trial above).
6. Done 2026-12-15: contrast of `desktop-kde/Varanus.colors`. `python3 -I tests/varanus-desktop-kde/contrast-test.py` checks 130 text and background pairs; the lowest
   is 4.74:1 (red negative text on checked buttons). A copy with white text on the teal selection fails
   (2.97:1 and 2.59:1), and so does a copy with a key left out. Steel `#6a8599` is 3.88:1 on surface, so
   inactive text uses `#8aa3b5`.
   Done 2026-12-15 (task 3.3): the same script checks Konsole's `desktop-kde/Varanus.colorscheme`
   (with no argument it checks both files): the foreground, intense foreground and the normal and
   intense colors on the background, 17 pairs, black (`Color0`) and the faint colors exempt. The lowest
   is 4.83:1 (bright black, `Color0Intense`, kept in the check because shells use it as gray text). A
   copy with a dark red `Color1` (`128,0,0`) fails at 1.71:1, and so does a copy with a key left out.

## klassy build race (2026-12-26)

OBS `:Core` klassy 6.7.3 failed once on 2026-12-25 23:04 UTC (a dependency rebuild, after ten
successful builds of the same source since 2026-12-16): `libbreezecommon/breeze.h:14:10: fatal
error: breezesettings.h: No such file or directory` while compiling `kstyle/config`. Cause, read
in upstream `v6.7.3`: `libbreezecommon/CMakeLists.txt` generates `breezesettings.h`
(`kconfig_add_kcfg_files`) for target `klassycommon6`; `kstyle/config/CMakeLists.txt` adds
`${CMAKE_BINARY_DIR}/libbreezecommon6` to its include path but never links or depends on
`klassycommon6`, so ninja may compile `klassystyleconfig` first. `v6.7.4` has the same file.
A local build the same day (`tools/local-build klassy`, `-j24`, cmake 4.5.1, ninja 1.13.2,
kf6-kconfig 6.33.0, the toolchain of the failed OBS build) succeeded: a race, not a broken
dependency. A failed klassy holds every release (`release.yml` "a build is not settled").

Fix (2026-12-26): `klassy/klassy-styleconfig-build-order.patch` adds
`add_dependencies(klassystyleconfig klassycommon6)` to `kstyle/config/CMakeLists.txt`. Test,
deterministic instead of waiting for the race: a throwaway spec with the same BuildRequires
whose `%build` runs `%cmake_kf6` and then `ninja klassystyleconfig` only, in a fresh tree.
Without the patch it fails with the OBS error (`breeze.h:14:10: fatal error:
breezesettings.h: No such file or directory`); with it the target builds. The full patched
package builds too (`tools/local-build klassy`, rpmlint 0 errors). Drop the patch when
upstream adds the dependency (check at each klassy bump).

## BeautyLine's fallback chain (2026-12-29)

On the user's machine every KDE program started from a terminal logged
`kf.iconthemes: Icon theme "AdwaitaLegacy" not found.` (seen under `gh auth refresh`, through
`xdg-open`). BeautyLine says `Inherits=hicolor,Adwaita,breeze`; Adwaita 51.0's `index.theme` says
`Inherits=AdwaitaLegacy,hicolor`. KIconThemes 6.33 builds the whole chain when a program first
loads an icon (`kiconloader.cpp` `initIconThemes` → `addThemeByName`), and `kicontheme.cpp`
logs the warning for a theme it can't find, so it shows whether or not an icon falls back.
`adwaita-icon-theme-legacy` (46.2, 2.1 MiB) holds AdwaitaLegacy; nothing in Tumbleweed requires
or recommends it (`tools/tw-pkg rdeps`), so stock Tumbleweed has the same gap.

Fix: `beautyline-icon-theme` requires `adwaita-icon-theme-legacy`. rpmlint's branding check
reads its name as a "legacy" flavor of Adwaita (`branding-requires-specific-flavor`), filtered.

Run: `tools/local-build beautyline-icon-theme`, then
`tar -cC build-out/beautyline-icon-theme . | tools/tw bash -c "$(cat tests/beautyline-icon-theme/chain-test.sh)"`
(onlyRequires; `kiconfinder6 folder` with BeautyLine as the theme).

| Case | Result |
|---|---|
| Built RPM by `rpm -i --nodeps` (legacy theme not installed) | warning shown once |
| Built RPM through zypper | `adwaita-icon-theme-legacy` installed, AdwaitaLegacy `index.theme` present, no theme-not-found warning, `folder` from BeautyLine |

Qt writes its log to the journal, not stderr, when stderr isn't a terminal: the test sets
`QT_FORCE_STDERR_LOGGING=1`, else the warning never shows in a piped run.

## Window Buttons and Window Title (2026-12-30)

Packages `applet-window-buttons6` 0.14.0 and `plasma6-window-title-applet` 0.9.0
(openspec/changes/add-window-applets). Upstream state and the source choice: that change's
proposal.md and design.md.

Review of Window Buttons PR #31 (task 1.2, 2026-12-30), four commits: menu code in
`ColorsComboBox.qml` and `DecorationsComboBox.qml` reads model rows by role number instead of
delegate role names; C++ standard 14 to 20; one `org.kde.kwin.aurorae.v2` comparison in
`decorationsmodel.cpp`; README text. Nothing runs commands or touches files. The role numbers it
uses (`Qt.UserRole + 4/5/6`) match `decorationsmodel.cpp` (plugin, theme) and `schemesmodel.cpp`
(file, backgroundColor, textColor) at the v0.14.0 tag. It applies to v0.14.0 with line offsets
only (`git apply --check`). Window Title PR #41 deletes one import; `AppMenuPrivate` is used
nowhere else in v0.9.0's tree.

QML Requires: both specs use `qml-autoreqprov`. In a noarch build root it generates nothing
unless `qt6-declarative-tools` is a BuildRequires (it only comes with `libQt6Qml6`).

| Test (2026-12-30) | Result |
| --- | --- |
| `tools/local-build applet-window-buttons6` | builds; rpmlint 1 warning, `unstripped-binary-or-object` (local builds only, above) |
| `tools/local-build plasma6-window-title-applet` | builds; rpmlint clean |
| `tests/desktop-kde-widgets/install-test.sh` (run line in its header) | 11 pass, 0 fail: 17 and 14 QML imports all installed, plugin libraries resolve |
| `tests/varanus-desktop-kde/install-test.sh` with `varanus-desktop-kde` 0.7.0 and both local RPMs (task 3.1) | 162 pass, 0 fail: both widgets installed with the meta; a dry-run `zypper rm` of either removes only it and the meta; after a real `zypper rm plasma6-window-title-applet` (meta already gone) nothing requires it and a dry-run dup doesn't bring it back |

In a Plasma session (task 3.3, 2026-12-31): `MIRROR=1 LOCAL_RPMS="build-out/installer
build-out/desktop-kde build-out/applet-window-buttons6 build-out/plasma6-window-title-applet"
tests/installer/agama-vm-test.sh` (stock Agama ISO, Secure Boot on, Plasma 6.8.4, KWin 6.8.4).
Then by hand in the installed VM, with the widgets on a bottom panel and clicks sent from a uinput
pointer in the guest (QEMU's monitor `mouse_move` reached no guest device under `-display gtk`).

| Check (2026-12-31) | Result |
| --- | --- |
| `agama-vm-test.sh` | 272 pass, 2 fail. Both fails are Qt deprecation warnings (old-style `Connections` handlers, Window Buttons `main.qml:220`, `:225`) on each boot; `widgets-check.sh` now lists those as notes. Replayed on the run's journals: 0 errors |
| Both widgets on a new top panel with Kate open | Plasma puts that panel over the left end of the default top bar; buttons and "Kate : Welcome" drawn |
| Click on Window Buttons' close | Kate closes |
| Window Title with Dolphin, Kate, then Dolphin active | Follows each: "Dolphin - Home", "Kate : Welcome", "Dolphin - Home"; "Default" (the activity) with no window |
| Window Buttons settings | Decoration menu lists Breeze, Klassy, Plastik; Colors "Plasma Theme" |
| Buttons in Klassy's style | **No: Breeze.** `decorationsmodel.cpp` reads the current decoration from kwinrc group `org.kde.kdecoration3`, but KWin keeps it in `org.kde.kdecoration2` (`kreadconfig6` in the session gives `org.kde.klassy`), so the widget always falls back to `org.kde.breeze`. Upstream PR #38 fixed this and was closed unmerged 2026-11-19 (upstream looks unmaintained) |

Shelved 2026-12-31 (user's choice): the change is archived unfinished
(`openspec/changes/archive/2026-12-31-add-window-applets/`), the meta doesn't require the
widgets, and neither package is on OBS. A revival needs PR #38's kwinrc group fix.
