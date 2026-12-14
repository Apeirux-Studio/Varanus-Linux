# Tasks

## 1. Location service off by default (varanus-settings)

- [x] 1.1 Record the decision "Location service off by default" with /decide (design.md D3: drop-in in varanus-settings, user override by a later drop-in, alternatives: mask, per-desktop copy, no geoclue); verify `tools/check docs/decisions.md` passes
- [x] 1.2 /experiment in a throwaway Tumbleweed container (`tests/geoclue/`): which directories geoclue2 2.8.2 reads drop-ins from (`/etc/geoclue/conf.d/`, any `/usr` path), in what order, and whether a later file re-enables a source the earlier one disabled; with all sources off, `where-am-i` gets no location and makes no outgoing request. Record it in `docs/research/geoclue.md` with the repro command; verify the script's results table matches the note
- [x] 1.3 Add the drop-in to `settings/` at the path 1.2 found (`%config(noreplace)` with `%dir` if under `/etc`, no Requires on geoclue2), bump varanus-settings with a `.changes` entry; verify `tools/check settings/` and `tools/local-build settings` pass
- [x] 1.4 Extend `tests/varanus-settings/install-test.sh`: with geoclue2 installed, the drop-in is in place and a user drop-in `90-location.conf` still overrides it after `rpm -Uvh --replacepkgs` of varanus-settings; verify the test passes in a container
- [x] 1.5 Fill the two "Verified by:" lines in `specs/location-service/spec.md` with the research note and test from 1.2 and 1.4; verify `openspec validate add-desktop-kde --strict`

## 2. varanus-desktop-kde package

- [x] 2.1 Build the Requires list (design.md D2): the Requires-only closure of `patterns-kde-kde_plasma` minus pattern packages and the system-config.md "Left out" skips (`tools/tw-pkg info` on each KDE pattern), the 49 `(planned)` baseline entries, and the "Desktop Recommends" set plus flatpak, flatpak-remote-flathub, discover6-backend-flatpak, google-noto-coloremoji-fonts; verify each name with `tools/tw-pkg search`. Final list, triage and evidence: docs/research/desktop-kde.md; Myrlyn chosen (decisions.md "Graphical package manager")
- [x] 2.2 Scaffold `desktop-kde/` with /new-package (noarch meta, `:Core`, Requires `varanus-base` and `varanus-needs-x86-64-v3-cpu`, not `varanus-gaming`; summary and text say "Varanus OS"); verify `tools/check desktop-kde/` and `tools/local-build desktop-kde` pass and rpmlint is clean
- [x] 2.3 Write `tests/varanus-desktop-kde/install-test.sh` (container, Requires only, local varanus-base/settings/marker RPMs): every default app from `specs/desktop-kde` installed; gvfs, xdg-desktop-portal-gtk, udisks2, gstreamer good and bad with `gst-inspect-1.0` listing vp9dec and opusdec; `flatpak remotes --system` lists flathub; no `PackageKit` package; `systemctl is-enabled display-manager.service` and `systemctl get-default`; `zypper rm kate` removes only kate and varanus-desktop-kde. Verify it passes, or record a failing display-manager or target check as the trigger for 2.4
- [x] 2.4 Not needed (2.3 on 2026-12-14: both are on without it). Only if 2.3 shows `display-manager.service` not enabled or the default target not graphical (design.md D4): add the preset line to varanus-desktop-kde and `systemctl set-default graphical.target` to `installer/varanus-post.sh`; verify 2.3 again (the target part waits for the ISO test, 3.4)
- [x] 2.5 Completeness: `tools/tw-pkg plan ./build-out/desktop-kde/varanus-desktop-kde-*.noarch.rpm` (plus varanus-base and varanus-gaming); give each package stock would add through Recommends a Requires or a baseline skip with a reason; verify a second `plan` run reports nothing untriaged
- [ ] 2.6 Ask for a review by the `package-reviewer` agent before the first OBS submission, and fix what it finds; verify `tools/check desktop-kde/`
- [x] 2.7 Add `desktop-kde/` to the README layout table and `obs/packages/varanus-desktop-kde.meta.xml`; verify `tools/check README.md obs`. The `.obs/workflows.yml` step waits for 3.3 (a step for a package OBS lacks breaks every sync)
- [x] 2.8 varanus-base 0.6.3 (added 2026-12-14, gaps found in 2.1 and 2.5): require `pkexec` (GameMode's helpers), `xdg-utils` (Wine and Lutris open links with `xdg-open`), `mokutil-bash-completion` if mokutil, and the x86-64-v3 builds of libtesseract5 and libwavpack1; verify `tools/check base`, `tools/local-build base` and `tests/varanus-base/install-test.sh` pass

## 3. Installer and ISO

- [x] 3.1 Add `varanus-desktop-kde` and `varanus-gaming` to `mandatory_packages` in `installer/varanus.yaml`, bump varanus-installer with a `.changes` entry; verify `tools/check installer/`, `tools/local-build installer` and `tests/installer/install-test.sh` pass
- [ ] 3.2 Extend `tests/installer/agama-vm-test.sh`: varanus-gaming and varanus-desktop-kde installed; `systemctl get-default` is graphical.target; SDDM up (`display-manager.service` active, greeter running); log in at the SDDM screen with `typetext` and check over ssh that the first user has a `wayland` session with `plasmashell`; one screenshot with `shot`; the geoclue drop-in present; `udisksctl` mounts an attached test disk as the first user with no password; verify `bash -n` and `tools/check tests/installer/`
- [ ] 3.3 (user OK) Push varanus-settings 0.7.0, varanus-base 0.6.3, varanus-desktop-kde (apply `obs/packages/varanus-desktop-kde.meta.xml`, then add its `.obs/workflows.yml` step) and varanus-installer 0.2.5 to `:Core` and confirm the builds succeed in `x86_64_v3`; request the ISO rebuild (`tools/tw osc rebuild home:johnny_swingdice:Varanus:Images agama-installer:Varanus_KDE x86_64_v3 x86_64`)
- [ ] 3.4 Run the ISO test on the new build with Secure Boot on and with `SECUREBOOT=0` (`MIRROR=1 ISO=... tests/installer/agama-vm-test.sh`); verify every check passes, including "no patterns installed" and the first boot on kernel-default (SB on) and kernel-cachyos (SB off)
- [ ] 3.5 Fill the "Verified by:" lines of `specs/installer-software` and `specs/desktop-kde` with the 2.3 and 3.4 results (build number, pass count); mark a GTK file dialog check done by hand in the VM in the "GTK apps" line; verify `openspec validate add-desktop-kde --strict`

## 4. Drift tracking

- [ ] 4.1 After 3.3, empty `VARANUS_EXTRA` in `tools/recommends-drift` (the product file names both metas, design.md D5); verify `tools/recommends-drift` runs and solves `varanus-desktop-kde` from `:Core`
- [ ] 4.2 Delete the `(planned)` baseline entries the drift run lists as stale, and triage anything new it reports; verify a second run reports no stale and no untriaged packages, and `tools/check docs/recommends-baseline.txt`

## 5. Docs

- [ ] 5.1 Research note: add the varanus-desktop-kde results (container test, ISO runs, what location-off means for Plasma features, how to turn location on) to `docs/research/installer.md` or a new `docs/research/desktop-kde.md`; verify `tools/check docs/`
- [ ] 5.2 Roadmap: link `openspec/changes/add-desktop-kde/` from "Next up" while active, tick the Phase 5 varanus-desktop-kde item when 3.4 passes, and add the follow-up changes (Brave, Baloo default, fontconfig, branding); verify `tools/check docs/roadmap.md`
- [ ] 5.3 system-config.md: tick the shipped "varanus-desktop-kde" items (package list, Desktop Recommends set, Flatpak with Flathub), leaving Baloo and Brave open; verify `tools/check docs/system-config.md`
