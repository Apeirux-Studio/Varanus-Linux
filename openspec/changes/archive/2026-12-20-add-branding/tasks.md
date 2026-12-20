# Tasks

## 1. Facts first

- [x] 1.1 /decide: record "Branding packages" in docs/decisions.md (design.md D1: Tumbleweed's `*-branding-*` model, Plymouth on by default, `GRUB_THEME` set by the package unless the admin's). Verify `tools/check docs/`
- [x] 1.2 /experiment (container): Plymouth's `splash` match on `splash=silent` (source or `plymouthd --debug` with a fake command line); whether `grub2-branding-openSUSE` and `-upstream` share a provide or conflict (`rpm -qp --provides --conflicts`); what `plymouth-dracut` copies for a two-step theme and its `Font=` (`lsinitrd` after `dracut -f` with the spinner theme). Verify the results and a repro script are in docs/research/branding.md (`tests/branding/`) and adjust design.md D1 and D3 if a fact differs
- [x] 1.3 Look VM (reset its overlay first): install `plymouth plymouth-dracut plymouth-theme-spinner`, set the theme with `plymouth-set-default-theme -R spinner`, and boot kernel-default and kernel-cachyos. Verify the splash shows, Esc toggles the messages, and the initrd size and `systemd-analyze` with and without Plymouth are in the research note
- [x] 1.4 Look VM: the spinner theme at 1920×1080 and 3840×2160 (`-device virtio-vga,xres=,yres=` or OVMF GOP): is the watermark scaled by a device scale factor, and how sharp is it? Verify the screenshots and the D3 choice (two-step or the script fallback) are in the research note
- [x] 1.5 Look VM: a test GRUB theme with Noto Sans `.pf2` at 16, 20 and 24 px. Take screenshots at 1080p and 4K, Secure Boot on and off. Verify the chosen size, that the fonts and PNGs load under Secure Boot, and the screenshots are in the research note
- [x] 1.6 Look VM: with a new user, does Plasma 6.8 use `[Wallpaper]` from the global theme's `contents/defaults`, and `[kscreenlockerrc]` there for the lock screen? Test with a throwaway wallpaper package. Verify the result in the research note and that D5 names the mechanism that works
- [x] 1.7 Look VM: an SDDM theme folder with its own `metadata.desktop` and `theme.conf` and links to Breeze's QML files. Does SDDM load it with the custom background, and does System Settings > Login Screen list it? Verify the screenshot and the D6 choice (links or the copy) are in the research note

## 2. Art

- [x] 2.1 (user OK) Install the art tools on the host or in a throwaway container: Real-ESRGAN (ncnn-vulkan release), Inkscape, an OFL display font for the tagline. Verify the versions and licenses are in docs/research/branding.md
- [x] 2.2 `branding/art/head.png` and `swoosh.png` (design.md D2): cut from `docs/branding/splash-2026-12.webp`, upscaled 4× with `realesrgan-x4plus`, cleaned (alpha edge, amber eye, logo area of the swoosh filled with navy). Verify by eye at 100% in a 3840×2160 render, and that the exact commands are in the research note
- [x] 2.3 `branding/art/wordmark.svg`, `tagline.svg` (outlines), `mark.svg`, and `make-hexagons.py` → `hexagons.svg`. Verify by an overlay render against the reference at the same scale (`branding/art/render --compare`) and by `mark.svg` rendered at 16, 24, 32 and 48 px, with each size readable by eye
- [x] 2.4 `branding/art/render`: the compositions (`logo.svg`, `background.svg`, `icon.svg`, a wrapper per size for the wallpapers and GRUB) and every PNG size from design.md D1, D3, D4, D5, with `rsvg-convert` only. Verify that it runs in the tools container from a clean tree, that `tools/check branding/` passes (shellcheck or ruff), and that no rendered PNG is committed

## 3. `varanus-branding` package

- [x] 3.1 /new-package `branding/` → `varanus-branding` 0.1.0 (noarch, `License: MIT AND CC-BY-SA-4.0`, SPDX headers) with the four subpackages of D1. `%build` runs `branding/art/render`, and `%check` checks every listed size exists. Verify `tools/local-build branding` (rpmlint clean)
- [x] 3.2 `plymouth-branding-varanus`: `plymouthd.defaults`, the `varanus` theme (D3: watermark, navy, spinner frames, Noto Sans prompt font), `Requires: plymouth-plugin-two-step` (or the script plugin per 1.4), and `%regenerate_initrd_posttrans`. Verify 3.5's checks for it
- [x] 3.3 `grub2-branding-varanus`: `theme.txt`, the backgrounds, highlight and scrollbar pixmaps (truecolor PNGs), the built-in Unifont 16 (no `.pf2`, task 1.5), and `activate-theme` (D4). Verify 3.5's checks for it
- [x] 3.4 `varanus-wallpapers` (D5 sizes, `metadata.json`) and `varanus-logos` (hicolor sizes, `%icon_theme_cache_post` if needed). Verify 3.5's checks for them
- [x] 3.5 `tests/varanus-branding/install-test.sh` (container, from `build-out/branding`; no `--privileged` needed):
  - the provides and conflicts against the openSUSE and upstream branding packages;
  - `plymouth-set-default-theme` prints `varanus`, and `lsinitrd` lists the theme and its font;
  - the `GRUB_THEME` cases (missing, commented, ours, Tumbleweed's, admin's own) after install and after update;
  - removal deletes `/boot/grub2/themes/varanus` and our `GRUB_THEME` only;
  - an admin's `plymouth-set-default-theme -R spinner` survives a reinstall.

  Verify all pass

## 4. `varanus-base` and `varanus-desktop-kde`

- [x] 4.1 `varanus-base`: Requires `plymouth`, `plymouth-dracut`, `plymouth-branding-varanus`, `(grub2-branding-varanus if grub2-common)` (check that `grub2-x86_64-efi-bls` doesn't also pull it in); new minor version and `.changes`. Remove `plymouth-dracut` from the drift on-hold list. Verify `tools/local-build base`, its install test, and `tools/recommends-drift --local build-out/base --local build-out/branding` (`review=0 stale=0`)
- [x] 4.2 `varanus-desktop-kde` 0.4.0:
  - the `varanus` SDDM theme and `Current=varanus` in the look's `60-varanus-look.conf` (D6, per 1.7);
  - `contents/splash/Splash.qml` and `[ksplashrc] Theme=` (D7);
  - `[Wallpaper] Image=Varanus` in the theme's defaults and `/usr/etc/xdg/kscreenlockerrc` for the lock screen (D5, task 1.6);
  - `varanus-launcher.svg` replaced with the simplified mark;
  - `/usr/etc/xdg/kcm-about-distrorc`;
  - `-look` Requires `varanus-wallpapers` and `varanus-logos`.

  Verify `tools/local-build desktop-kde` (rpmlint clean)
- [x] 4.3 `tests/varanus-desktop-kde/install-test.sh`: the SDDM theme's files and links resolve, `Splash.qml` loads (`qml` tool with `QT_FORCE_STDERR_LOGGING=1`, no errors), `kcm-about-distrorc` names an installed icon, and the removal cases in "A removed theme part" still hold with the new Requires. Verify it passes against `build-out/`
- [x] 4.4 `look-check.sh` and `agama-vm-test.sh`:
  - QMP screenshots of the GRUB menu, splash and login screen during boot;
  - the new user's wallpaper, lock screen, splash and launcher settings, and screenshots of the desktop, lock screen and About page;
  - `ENCRYPT=1` (encrypted root, password typed at GRUB's prompt, a wrong one first; the splash doesn't ask: changed 2026-12-20, design.md D8);
  - `SCREEN=WxH`.

  Verify by `bash -n`, `tools/check tests/`, and a dry run against the look VM

## 5. Ship and VM

- [x] 5.1 Look VM from the `build-out/` RPMs before pushing: install `varanus-branding`'s packages and the new `varanus-base` and `varanus-desktop-kde`, then reboot. Verify by screenshots: GRUB, splash, login, Plasma splash, desktop, lock screen and About page, at 1024×768, 1920×1080, 2560×1080 and 3840×2160. Results in the research note; fix and rebuild before 5.2
- [x] 5.2 (user OK) `obs/packages/varanus-branding.meta.xml`, the workflow step, and pushing `varanus-branding`, `varanus-base` and `varanus-desktop-kde`. Verify all three build and publish in `:Core`
- [x] 5.3 (user OK) Request an ISO rebuild (roadmap "ISO rebuilds"). Verify `tests/installer/agama-vm-test.sh` from the published repos passes three runs: Secure Boot on (both kernels), `SECUREBOOT=0`, and `ENCRYPT=1`
- [x] 5.4 VM by hand: the "admin's choice" and "user's choice" scenarios (own GRUB theme, own Plymouth theme, own wallpaper, own splash, own login theme), each followed by a `zypper dup` with a rebuilt package of a higher release. Verify each choice stays, with results in the research note
- [x] 5.5 (hardware) The splash on an NVIDIA system with `varanus-nvidia`, and the splash, GRUB and wallpaper on a real 4K screen. Verify each by the user's report in the research note, or marked "not yet". Marked "not yet" (user, 2026-12-20): no hardware run; the specs and docs/research/branding.md "Hardware checks (task 5.5, not yet)" list the open checks

## 6. Docs

- [x] 6.1 Fill each "Verified by:" in the three delta specs from 5.1 to 5.5, or "not yet" with the reason; verify `openspec validate add-branding --strict`
- [x] 6.2 docs/branding/README.md: the layers, how to re-render, and the D3 splash choice; README.md layout table (`branding/`); verify `tools/check docs/ README.md`
- [x] 6.3 docs/system-config.md: tick the login screen, splash and wallpaper items; docs/roadmap.md: tick the branding follow-up, and move the ISO boot menu theme to the KIWI ISO item. Verify `tools/check docs/`
