# Fonts on Varanus (tested 2026-12-17)

Started from a gap seen in task 4.2 of `add-brave`: example.org in Brave shows boxes for
Arabic and CJK text on a Varanus install (docs/research/brave.md).

## Which fonts an install gets, by language

Run it yourself (needs network; log of the 2026-12-17 run in `build-out/fonts-locale-test.log`):
`docker run --rm -v "$PWD/tests/fonts:/t:ro" opensuse/tumbleweed bash /t/locale-test.sh`

Setup: a plain `opensuse/tumbleweed` container (Recommends off, `solver.onlyRequires` as on
Varanus) with `fontconfig` and `google-noto-sans-fonts`, as `varanus-desktop-kde` has them.
"Covered" means `fc-list :lang=XX` lists at least one font.

| Language | English only | After `zypper addlocale` |
|---|---|---|
| English | covered | |
| Japanese | no font | `google-noto-sans-jp-fonts`, `google-noto-serif-jp-fonts`, 9 IPA and other Japanese fonts; covered |
| Simplified Chinese | no font | `google-noto-sans-sc-fonts`, `google-noto-serif-sc-fonts`, Source Han CN, `wqy-zenhei-fonts`, `arphic-ukai-fonts` |
| Arabic | no font | 7 `arabic-*-fonts` packages; covered |
| Korean, Hebrew, Hindi, Thai | no font | not tried |

Results: 8 pass, 0 fail.
- Locale packages come through `Supplements: namespace:language(...)`, and they are
  installed with Recommends off too. A user who installs in Japanese or Chinese gets fonts for
  that language. A user who installs in English gets none for any other script, and stock
  Tumbleweed KDE is the same: the `tools/recommends-drift` solve of snapshot 20261215
  (`build-out/drift-5.4-keep/stock.res`) has no CJK, Arabic or Indic font either.
- `addlocale ja` also installed 381 packages in total, among them `ibus`, `ibus-mozc`, `mozc` and
  `mlterm`. Varanus uses fcitx5 on Plasma. Not checked: whether an Agama install in Japanese
  takes the same path as `addlocale` (Agama sets the locale on the target; not tried in a VM).

## Fonts stock gets that Varanus doesn't

Same drift solve (snapshot 20261215), stock KDE against Varanus: stock also has `dejavu-fonts`,
`google-carlito-fonts` and `ghostscript-fonts-std`. They come from patterns, not from
Recommends (`tools/tw-pkg rdeps`, 2026-12-17): `patterns-fonts-fonts` requires `dejavu-fonts`;
`patterns-microos-desktop-kde` requires all three; `libreoffice` recommends Carlito. So the
Recommends audit (docs/recommends-baseline.txt) never listed them.
`patterns-fonts-fonts` requires `xorg-x11-fonts-core`, `dejavu-fonts`, `google-roboto-fonts`,
`liberation-fonts` and `intlfonts-euro-bitmap-fonts`, and recommends `pattern() = fonts_opt`,
which recommends `noto-sans-fonts` (provided by `google-noto-sans-fonts`), Source Code/Sans/Serif
Pro, STIX and the Noto symbol fonts.

## Noto packages per script (Tumbleweed, 2026-12-17)

`tools/tw-pkg info` / `files`. Each CJK package ships one variable font that covers all of CJK
(`/usr/share/fonts/truetype/NotoSansCJKjp-VF.otf` in the JP package), with that region's glyph
forms. The other scripts ship one static file per weight and width (Devanagari: Black, Bold,
Condensed, ...); Tumbleweed has no variable-font builds of them.

| Package | Installed size | Supplements |
|---|---|---|
| `google-noto-sans-cjk-fonts` | 4.2 KiB | none; requires the jp, kr, sc and tc packages |
| `google-noto-sans-jp-fonts` | 29.3 MiB | `namespace:language(ja)` |
| `google-noto-sans-kr-fonts` | 29.3 MiB | `namespace:language(ko)` |
| `google-noto-sans-sc-fonts` | 29.3 MiB | `zh_CN` or `zh_SG` |
| `google-noto-sans-tc-fonts` | 29.3 MiB | `zh_TW` |
| arabic, hebrew, armenian, georgian | 8.3, 1.0, 1.0, 1.9 MiB | none |
| devanagari, bengali, gurmukhi, gujarati, oriya | 16.4, 7.3, 3.8, 13.5, 1.5 MiB | none |
| tamil, telugu, kannada, malayalam, sinhala | 5.1, 15.9, 12.8, 7.8, 21.1 MiB | none |
| thai, lao, khmer, myanmar, ethiopic | 1.3, 1.2, 3.9, 6.9, 12.7 MiB | none |
| symbols, symbols2 | 2.0, 0.7 MiB | none |

All of the above: about 270 MiB (117 MiB of it CJK). `dejavu-fonts` is 11.4 MiB.

## Rendering defaults

Run it yourself (log in `build-out/fonts-render-defaults.log`):
`docker run --rm -v "$PWD/tests/fonts:/t:ro" opensuse/tumbleweed bash /t/render-defaults.sh`

`fonts-config` 20231210 fills `/etc/sysconfig/fonts-config` from
`/usr/share/fillup-templates/sysconfig.fonts-config` and generates
`/etc/fonts/conf.d/10-rendering-options.conf` from it. Defaults:

| Setting | Tumbleweed (`fonts-config`) | Resolved for `sans-serif` (Noto Sans) |
|---|---|---|
| `FORCE_HINTSTYLE` | `hintslight` | hinting on, hintstyle 1 (slight) |
| `USE_RGBA` | `rgb` | rgba 1 (rgb), then 5 (none) from fontconfig's own `10-sub-pixel-none.conf`; the first value wins |
| `USE_LCDFILTER` | `lcddefault` | lcdfilter 1 (default) |
| `FORCE_AUTOHINT` | `no` | autohint off |
| `USE_EMBEDDED_BITMAPS` | `yes`, for `ja:ko:zh-CN:zh-TW:zh-HK:zh-SG` | off for Noto Sans |

`fonts-config` also ships `22-noto-cjk-rendering.conf` (full hinting for CFF CJK fonts in
`zh`, `ja`, `ko`) and `21-emoji-rendering.conf`.

### Load order and the fontconfig condition (`add-fonts` task 1.1, 2026-12-17)

Same script and run (fontconfig 2.18.4, `fonts-config` 20231210):
- `/etc/fonts/conf.d` loads in name order. The last `1x-` file is `13-selective-rendering.conf`;
  then come `2x` to `49-`, then `55-local.conf` and `56-user.conf`, then `58-` to `90-`. So a
  file at `11-` reads after `fonts-config`'s `10-rendering-options.conf` and before both.
- `55-local.conf` is a symlink to `../local.conf`, that is `/etc/fonts/local.conf` itself.
  `56-user.conf` links to `/usr/share/fontconfig/conf.avail/50-user.conf`, which includes the
  user's `$XDG_CONFIG_HOME/fontconfig/conf.d` and `fontconfig/fonts.conf`.
- fontconfig links its own snippets with a relative path:
  `10-sub-pixel-none.conf -> ../../../usr/share/fontconfig/conf.avail/10-sub-pixel-none.conf`.
- `libfontconfig1` has `Requires: fontconfig`. Any app linked to fontconfig brings the
  `fontconfig` package, so `(font if fontconfig)` holds on every graphical install
  (design.md D1).

### Grayscale file and overrides (`add-fonts` task 1.2, 2026-12-17)

Run it yourself (log in `build-out/fonts-grayscale-test.log`):
`docker run --rm -v "$PWD/tests/fonts:/t:ro" -v "$PWD/settings:/s:ro" opensuse/tumbleweed bash /t/grayscale-test.sh`

Setup: `fonts-config`, `fontconfig`, Noto Sans, and the JP and SC CJK fonts. The script
copies `settings/11-varanus-grayscale.conf` to `/usr/share/fontconfig/conf.avail/` and links it
from `/etc/fonts/conf.d/` the way fontconfig links its own. Values are the first one
`fc-match -v` gives; rgba 1 is rgb, 5 is none.

| Case | rgba | Other |
|---|---|---|
| Stock (no Varanus file) | 1 (rgb) | `lang=ja` hintstyle `3 3 3 1` |
| Varanus file | 5 (none), the only value | Noto Sans; hinting on, hintstyle 1, lcdfilter 1, antialias on; no Fontconfig errors |
| Varanus file, `sans-serif:lang=ja` | 5 | Noto Sans CJK JP; hintstyle `3 3 3 1`, as stock |
| Varanus file, `sans-serif:lang=zh-cn` | | Noto Sans CJK SC |
| Plus rgb in `/etc/fonts/local.conf` | 1 | back to 5 when removed |
| Plus rgb in `~/.config/fontconfig/fonts.conf` | 1 | back to 5 when removed |

Results: 16 pass, 0 fail.
- The file changes only `rgba`. Hinting, the LCD filter and the CJK hinting of
  `22-noto-cjk-rendering.conf` stay as stock.
- An admin's `local.conf` and a user's own `fonts.conf` both win over it.
- Not checked here: what Plasma's Fonts settings write, and what X11 apps get through
  XSETTINGS (task 4.2).

### Who brings `fonts-config` and `fontconfig` (2026-12-17)

- `fontconfig` doesn't require `fonts-config`. `xorg-x11-fonts-core` and the other
  `xorg-x11-fonts*` packages require it; `patterns-base-x11_enhanced` recommends it
  (`tools/tw-pkg rdeps fonts-config`). The Varanus KDE solves (`build-out/drift-2.10/`,
  `build-out/drift-5.4-keep/`) have `fonts-config` and `xorg-x11-fonts-core`, as stock does.
  Without `fonts-config`, fontconfig's own `10-sub-pixel-none.conf` already gives grayscale.
- `varanus-base` brings `fontconfig` itself, so `(font if fontconfig)` is true on every
  install: `pipewire` -> `pipewire-spa-plugins-0_2` -> `libavfilter11` -> `libass9` ->
  `libfontconfig1` -> `fontconfig` (`rpm -q --whatrequires` in a container with the
  `varanus-base` 0.7.0 RPM).

### Package install test (`add-fonts` task 2.2, 2026-12-17)

`tests/varanus-base/install-test.sh` with the local `varanus-base` 0.7.0 and
`varanus-settings` 0.8.0 RPMs (run command in the script's header; log in
`build-out/install-test-base-0.7.0.log`): 133 pass, 0 fail. Font checks:
- All 25 fonts come with `varanus-base`, and `fc-list :lang=XX` lists a font for every script
  in the spec (en, el, ru, zh-cn, zh-tw, ja, ko, ar, he, hy, ka, hi, bn, pa, gu, or, ta, te, kn,
  ml, si, th, lo, km, my, am).
- With Noto Sans and `fonts-config` added as on the desktop: `sans-serif` is Noto Sans, rgba
  5 (none), hintstyle 1 (slight); `lang=ja` and `lang=zh-cn` pick Noto Sans CJK JP and SC.
- `zypper rm google-noto-sans-thai-fonts` removes exactly it and `varanus-base`; the 24
  other fonts stay. A `zypper dup` dry run after that doesn't plan the Thai font.

**CachyOS, for comparison** (this repo's host, CachyOS with KDE, read 2026-12-17, not a
Tumbleweed result): `/etc/fonts/conf.d` has only fontconfig's own defaults
(`10-hinting-slight`, `10-yes-antialias`, `11-lcdfilter-default`, no sub-pixel file), so text
is antialiased in grayscale. Fonts: `noto-fonts` (106.8 MiB, every Noto script but CJK) and
`noto-fonts-cjk` (298.8 MiB) are "Explicitly installed", that is by CachyOS's installer.

Not checked yet: how Plasma's Fonts settings page and Qt on Wayland treat a fontconfig rgba
default; what a user's choice there writes and whether it overrides a vendor file in
`/etc/fonts/conf.d`.

### Recommends drift (`add-fonts` task 2.3, 2026-12-17)

`tools/recommends-drift --local build-out/base --local build-out/settings` on snapshot 20261215
(solver output in `build-out/drift-fonts-2.3/`): review=0 stale=0. The Varanus solve installs
the local `varanus-base` 0.7.0 and `varanus-settings` 0.8.0 and all 25 fonts.

### On OBS (`add-fonts` task 3.1, 2026-12-17)

Pushed in 140d157. `varanus-base` 0.7.0-1.1 and `varanus-settings` 0.8.0-1.1 built and published
in `home:johnny_swingdice:Varanus:Core` (`x86_64_v3`), about 15 minutes after the push.

### VM install (`add-fonts` task 4.1, 2026-12-17)

ISO Build15.3 with the published repos (`MIRROR=1`, mirror refreshed after 3.1), Secure Boot
on: `ISO=build-out/vm/varanus-iso/15.3/varanus-installer.x86_64-0.1.0-Varanus_KDE-Build15.3.iso
MIRROR=1 tests/installer/agama-vm-test.sh`. Log and screenshots: `build-out/vm/fonts-4.1/`.
- 143 pass, 2 fail, 1 NOTE (the known logout portal dump). Both boots (kernel-default,
  kernel-cachyos): all 25 fonts, a font for each of the 26 scripts, `sans-serif` Noto Sans
  with rgba none and slight hinting as the user, `lang=ja` and `lang=zh-cn` JP and SC.
- The 2 fails were the test: the colored-pixel count (`tests/fonts/fringe-count.py`) also
  counted Brave's first-run analytics notice bar (blue "Got it" button). Recounted on the same
  screenshots without the top 60 rows: grayscale 0 colored of 27471 inked pixels; with rgb in
  the user's `~/.config/fontconfig/fonts.conf` (control) 16020 of 32287 (0.50). The VM test
  now passes that crop.
- By eye (`boot2-fonts-gray.png`): every script shows as text, no boxes. Chromium on Wayland
  follows fontconfig's rgba, so the user's own fontconfig file wins in Brave.
- `SECUREBOOT=0` with the fixed test (same ISO and mirror, add `SECUREBOOT=0`; one boot,
  kernel-cachyos; install 26 min): 101 pass, 0 fail. Grayscale ratio 0.0000; the rgb control
  0.4962; `sans-serif` Noto Sans with rgba none and slight hinting; `lang=ja` and `lang=zh-cn`
  JP and SC; no core dumps. Log `agama-test-nosb.out`, screenshots `nosb-*.png`. By eye: every
  script is text, no boxes.
- A clean Secure Boot rerun with the fixed test was not done: the fix only crops the counted
  area, and the recount above covers both of that run's boots.

### X11 apps and Plasma's Fonts settings (`add-fonts` task 4.2, 2026-12-17 and 2026-12-18)

VM: an overlay on a copy of the 4.1 `SECUREBOOT=0` install (`build-out/vm/fonts-4.2/`,
`env.sh` and `login.sh` as the look VM, port 2224). Test window: `tests/fonts/gtk3-text.py`
(full screen, black text on white), run as the session user with `GDK_BACKEND=x11` or
`wayland`, counted with `tests/fonts/fringe-count.py`. Steam's sign-in window is light text on
dark: counted on three text crops, colored = channel spread over 40 (the same counter gives
0.70 on an inverted RGB screenshot, so it sees fringes). Screenshots in `shots/`.

What Plasma 6.8.4 hands X11 apps with nothing set: no `Xft/RGBA` in
`~/.config/xsettingsd/xsettingsd.conf`, no `gtk-xft-rgba` in GTK's `settings.ini`, but
`xrdb -query` on XWayland's display (`:1`) gives `Xft.rgba: rgb`. Plasma's built-in
`XftSubPixel` default is RGB: its Fonts page shows "None" (from fontconfig), and after picking
RGB and Apply the Defaults button turns gray.

| Case | GTK3, XWayland | GTK3, Wayland | Steam (CEF, X11) | Konsole (Qt, Wayland) | Brave (Wayland) |
|---|---|---|---|---|---|
| Nothing set | 0.67 (RGB) | 0 | 0 | 0 | 0 (task 4.1) |
| RGB picked in Plasma's Fonts page, app restarted | 0.67 | 0 | 0 | 0.42 | 0.50 |
| `XftSubPixel=none` added to `/usr/etc/xdg/kdeglobals` (by hand), new user | 0 | 0 | not run | not run | not run |
| Same, then RGB picked and logged in again | 0 (choice lost) | not run | not run | not run | not run |

Konsole (2026-12-18, a fresh overlay): full screen with a black-on-white color scheme
(`VTest`: Background 255,255,255, Foreground 0,0,0, in `~/.local/share/konsole/`), Hack 16,
`konsole --fullscreen --hide-menubar --hide-tabbar -p ColorScheme=VTest -p Font=Hack,16 -e
SCRIPT` where the script `cat`s two lines of text; counted without the top 50 rows (toolbar
icons). Brave: as the VM test (`--kiosk`, its own `--user-data-dir`, `tests/fonts/scripts.html`),
top 60 rows left out.

- Picking RGB in Plasma's Fonts page writes `~/.config/fontconfig/fonts.conf` (`rgba` rgb,
  plus hinting, hintstyle and antialias) and nothing in `kdeglobals`, since RGB is the page's
  own default. So a vendor `XftSubPixel=none` makes X11 apps grayscale but also wins over a
  user's later RGB choice there.
- The session sets no `GDK_BACKEND`: GTK3 apps run on Wayland unless forced. Only X11-only
  apps (older toolkits, Java, some Electron apps; Wine not checked) get Plasma's RGB default.
- GTK3 on Wayland stays grayscale even after the user picks RGB.
- Decision (user, 2026-12-17): leave Plasma's default; no `XftSubPixel` in
  `varanus-desktop-kde`. X11-only apps on Plasma get RGB; a choice in Plasma's Fonts page works
  for them.
- Qt apps (Konsole) and Brave follow fontconfig: grayscale with nothing set, RGB after the
  user picks it in Plasma's Fonts page.

### How a user switches to RGB (2026-12-18)

All three were checked in a container or VM (tasks 1.2 and 4.2):
- Plasma: System Settings, Fonts page (`systemsettings kcm_fonts`), "Sub-pixel rendering"
  RGB, Apply, then restart the apps. The page writes `~/.config/fontconfig/fonts.conf`; Qt apps
  and Brave turn RGB. GTK3 apps on Wayland stay grayscale; X11-only apps already get RGB.
- Any desktop, one user: put this in `~/.config/fontconfig/fonts.conf`:
  `<?xml version="1.0"?><!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd"><fontconfig><match target="pattern"><edit name="rgba" mode="assign"><const>rgb</const></edit></match></fontconfig>`
- Every user (admin): the same `<match>` in `/etc/fonts/local.conf`.

Back to grayscale: pick None on the Fonts page, or delete the file.

### Real screen (`add-fonts` task 4.3)

Not yet (user, 2026-12-18): text on a real RGB LCD and an OLED screen, checked by eye for
color fringes.

## Roboto and the default sans-serif (tested 2026-12-26)

openspec/changes/archive/2026-12-27-add-heroic design.md D4. Run from the repo root:
`docker run --rm -v "$PWD/tests/fonts:/t:ro" -v "$PWD/settings:/s:ro" opensuse/tumbleweed bash /t/roboto-test.sh`
(`fonts-config` 20231210+git0.f7216ba-1.9, `google-roboto-fonts` 2.138-2.12).
Found first in the kept disk of add-heroic task 4.2's second run
(`build-out/vm/agama-run-nosb-heroic`, booted through an overlay).

| Case | `sans-serif` | `lang=ja` / `zh-cn` / `ar` / `hi` | `Roboto` by name |
|---|---|---|---|
| fontconfig, Noto and Roboto installed | Noto Sans | | |
| plus `fonts-config` | Roboto | Noto Sans CJK JP / CJK SC / Arabic / Devanagari | |
| plus `59-varanus-sans.conf` | Noto Sans | the same | Roboto |

15 pass, 0 fail. The installed 4.2 system gave the same (by hand, as user `gamer`): Roboto
before the file, Noto Sans with it, and `en`, `ru`, `el`, `zh-tw`, `ko`, `he`, `th` as the
table's languages, unchanged. The VM test then passed with the file (add-heroic task 4.2's third
run, docs/research/installer-app-selection.md "Heroic"): `sans-serif` is Noto Sans with Roboto
installed.
- The cause is `fonts-config`, which `xorg-x11-fonts-core` requires: its static
  `/usr/share/fonts-config/conf.avail/60-family-prefer.conf` (linked in `/etc/fonts/conf.d`)
  lists Roboto first in the `sans-serif` prefer list, then the Noto Sans families. Without
  Roboto, the list falls through to Noto Sans; `nodejs-electron` 37.10.2 (Heroic) requires
  `google-roboto-fonts`. A plain container without `fonts-config` picks Noto Sans either way.
- Stock Tumbleweed KDE has Roboto through `patterns-fonts-fonts`, so its `sans-serif` is
  Roboto (inferred from the same file, not run on a stock install).
- fontconfig puts earlier files' prefers first: at 59, after `fonts-config`'s
  `59-family-prefer-lang-specific*.conf`, our prefer puts Noto Sans ahead of Roboto and leaves the
  language picks alone. `55-local.conf` and `56-user.conf` read earlier still, so an admin's
  or user's preference wins (from fontconfig's ordering, not run with such a file).
- Also seen: `serif` is Liberation Serif and `monospace` Source Code Pro on that system
  (fonts-config's lists); not changed.
