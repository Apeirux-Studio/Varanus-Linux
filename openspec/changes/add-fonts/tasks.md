# Tasks

## 1. Facts first

- [x] 1.1 /experiment: extend `tests/fonts/render-defaults.sh` to print the full `/etc/fonts/conf.d` order (55-local, 56-user after the 1x files) and whether `libfontconfig1` requires `fontconfig` (design.md D1 condition); verify the results are in `docs/research/fonts.md` and `tools/check tests/fonts/ docs/` passes
- [x] 1.2 Container experiment: with `11-varanus-grayscale.conf` in place (design.md D2), `fc-match sans-serif` gives `rgba` none first; with `rgba` rgb in `/etc/fonts/local.conf`, and then in `~/.config/fontconfig/fonts.conf`, rgb wins; `fc-match 'sans-serif:lang=ja'` and `:lang=zh-cn` give Noto Sans CJK JP and SC. Script in `tests/fonts/`; verify it passes and the results are in the research note

## 2. Packages

- [x] 2.1 Design.md D1: `base/`: the 25 `(google-noto-sans-XX-fonts if fontconfig)` Requires with a comment naming decisions.md "Fonts"; `varanus-base` 0.7.0 with a `.changes` entry. Verify `tools/local-build base` (rpmlint clean)
- [x] 2.2 Design.md D2: `settings/`: `11-varanus-grayscale.conf` in `/usr/share/fontconfig/conf.avail/`, the `/etc/fonts/conf.d/` link, co-owned directories; `varanus-settings` 0.8.0 with a `.changes` entry. `tests/varanus-base/install-test.sh`: with fontconfig, every font installed and `fc-list :lang=XX` non-empty for each script in the spec; without fontconfig, none; `sans-serif` resolves to Noto Sans with `rgba` none and slight hinting; `zypper rm google-noto-sans-thai-fonts` removes only it and `varanus-base`, and a `zypper dup` doesn't bring it back. Verify `tools/local-build settings`, rpmlint clean, the install test passes
- [x] 2.3 `tools/recommends-drift --local build-out/base --local build-out/settings`; verify `review=0 stale=0`

## 3. Ship

- [x] 3.1 (user OK) Push; verify `varanus-base` 0.7.0 and `varanus-settings` 0.8.0 build and publish in `:Core`

## 4. VM

- [x] 4.1 `tests/installer/agama-vm-test.sh`: in `desktop_check`, the fonts and `fc-match` checks of 2.2, and Brave on a local page with every script: screenshot, colored edge pixels in the text area about 0 (design.md D4). Verify a full VM install from the published repos passes with Secure Boot on and with `SECUREBOOT=0`, and the screenshot shows no boxes (by eye)
- [x] 4.2 Design.md D3: in the VM, a GTK app under XWayland and Steam's window render grayscale with no Plasma font setting; then set RGB in Plasma's Fonts settings and check an app restarted renders RGB. If X11 apps get RGB by default, add `XftSubPixel=none` to `desktop-kde/kdeglobals` (new `varanus-desktop-kde` version) and rerun. Verify the results and screenshots are in the research note
- [x] 4.3 (hardware) On a real RGB LCD or OLED screen, text looks clean with no color fringes; verify the result is in the research note, or mark it "not yet" in the spec. Marked "not yet" (user, 2026-12-18): no hardware run; the spec's grayscale requirement says so

## 5. Docs

- [x] 5.1 Fill each "Verified by:" in `specs/system-fonts/spec.md`; verify `openspec validate add-fonts --strict`
- [x] 5.2 `docs/research/fonts.md`: results of tasks 1, 2 and 4, and how a user switches to RGB; verify `tools/check docs/`
- [x] 5.3 `docs/system-config.md`: tick the Fonts item; `docs/roadmap.md`: tick fonts; verify `tools/check docs/`
