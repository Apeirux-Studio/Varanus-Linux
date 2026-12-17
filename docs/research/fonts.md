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

**CachyOS, for comparison** (this repo's host, CachyOS with KDE, read 2026-12-17, not a
Tumbleweed result): `/etc/fonts/conf.d` has only fontconfig's own defaults
(`10-hinting-slight`, `10-yes-antialias`, `11-lcdfilter-default`, no sub-pixel file), so text
is antialiased in grayscale. Fonts: `noto-fonts` (106.8 MiB, every Noto script but CJK) and
`noto-fonts-cjk` (298.8 MiB) are "Explicitly installed", that is by CachyOS's installer.

Not checked yet: how Plasma's Fonts settings page and Qt on Wayland treat a fontconfig rgba
default; what a user's choice there writes and whether it overrides a vendor file in
`/etc/fonts/conf.d`.
