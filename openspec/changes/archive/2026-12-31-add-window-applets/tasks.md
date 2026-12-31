# Tasks

Dropped 2026-12-31 (user's choice) at 7/14 and archived without syncing its delta spec: no
`desktop-kde-widgets` main spec. 3.3's VM checks found Window Buttons drawing Breeze instead of
Klassy (docs/research/desktop-look.md "Window Buttons and Window Title"). `desktop-kde/` was
reverted to 0.6.0 in 3948cc2; the two package dirs stay in the repo, not on OBS.

## 1. Window Buttons package

- [x] 1.1 `/new-package applet-window-buttons6`: `_service` (`obs_scm` on tag `v0.14.0`,
  as `plasma-panel-colorizer`), spec with `%cmake_kf6`, the BuildRequires from upstream's
  CMakeLists, `Requires(pre): varanus-cpu-check`, `%check` for the plugin's `qmldir` and
  `metadata.json` (design.md D4). Verify: `tools/check applet-window-buttons6` passes.
- [x] 1.2 Download PR #31 as `applet-window-buttons6-pr31.patch` and review it line by line:
  only menu and plugin-ID changes, nothing that runs commands or touches files outside its
  config. Note the findings in the research note. Drop its README and `CMakeLists.txt`
  version hunks if they don't apply cleanly (design.md D1). Verify: `tools/local-build
  applet-window-buttons6` builds with the patch applied, rpmlint clean or each warning filtered with a reason.
- [x] 1.3 Runtime Requires: list the QML modules the widget imports (`grep -rh '^import'
  package/`) and find each provider with `tools/tw-pkg provides 'qt6qmlimport(...)'` or its
  file. Verify: `tests/desktop-kde-widgets/install-test.sh` (one test for both widgets) installs the local RPM
  in a Tumbleweed container with Recommends off, and every imported module's `qmldir` exists.

## 2. Window Title package

- [x] 2.1 `/new-package plasma6-window-title-applet`: `_service` (`obs_scm` on tag `v0.9.0`),
  noarch spec that copies `metadata.json` and `contents/` into
  `%{_kf6_plasmadir}/plasmoids/org.kde.windowtitle/`, PR #41 as
  `plasma6-window-title-applet-pr41.patch` (design.md D1, D4). Verify: `tools/check
  plasma6-window-title-applet` passes, `tools/local-build plasma6-window-title-applet` builds,
  and `main.qml` in the RPM has no `org.kde.plasma.private.appmenu` import.
- [x] 2.2 Runtime Requires for its imports (`org.kde.taskmanager`, `org.kde.activities`,
  Kirigami, Plasma components), as in 1.3. Verify:
  `tests/desktop-kde-widgets/install-test.sh` passes the same checks as 1.3.

## 3. Desktop and session test

- [x] 3.1 `desktop-kde/varanus-desktop-kde.spec`: `Requires: (applet-window-buttons6 if
  varanus-needs-x86-64-v3-cpu)` and `Requires: plasma6-window-title-applet`, with a comment
  line (design.md D3). Version 0.6.0 to 0.7.0, `.changes` entry. Verify: `tools/check
  desktop-kde`; `tests/varanus-desktop-kde/install-test.sh` with the three local RPMs shows
  both widgets installed, and `zypper rm plasma6-window-title-applet` removes only it and the
  meta (spec "A removed widget stays removed").
- [x] 3.2 `tests/installer/agama-vm-test.sh`: in the user's session, add each widget to a new
  panel with `org.kde.PlasmaShell.evaluateScript`, check no QML error names
  `org.kde.windowbuttons` or `org.kde.windowtitle` in the journal, take a screenshot, then
  remove the panel. Check the default panels hold neither widget (design.md D5). Verify:
  `tools/check tests/installer`.
- Dropped: 3.3 VM run with the local RPMs (stock Agama ISO, as add-timezone-offer 4.1). Verify:
  0 fail; the screenshot shows the buttons in Klassy's style and Kate's title. Then the user
  checks in the VM (user OK to use their time): a click on close closes Kate, the settings'
  decoration and color menus list choices, the title follows Dolphin.

## 4. Release

- Dropped: 4.1 (user OK) Apply both metas (`tools/tw osc meta pkg -F obs/packages/<name>.meta.xml
  home:johnny_swingdice:Varanus:Core <name>`) and add their `.obs/workflows.yml` steps. Then
  re-apply 3.1, which `df5ad94` pushed too early and a later commit reverted on 2026-12-31
  (`git log --oneline -- desktop-kde/`, `git revert` that commit). Push, then `tools/tw osc results home:johnny_swingdice:Varanus:Core` for
  the three packages. Verify: all succeeded, with the versions above.
- Dropped: 4.2 (user OK) Release run (`.github/workflows/release.yml`, dispatched), after
  `tools/obs-release status` shows them built. Verify: all three in `:Release`.
- Dropped: 4.3 ISO test run on the published ISO (no rebuild: none of the three is on the ISO,
  `images/agama-installer.kiwi`). Verify: `ISO=... tests/installer/agama-vm-test.sh`
  passes with 0 fail and the widget checks from 3.2.

## 5. Docs

- Dropped: 5.1 Research note `docs/research/desktop-look.md`, section "Window Buttons and Window
  Title": upstream state, PR review (1.2), test dates, commands and results (1.3, 2.2, 3.3,
  4.3). Set each requirement's "Verified by:" line in the delta spec.
- Dropped: 5.2 `/decide`: the upstream-plus-PR choice over the fork (design.md D1) as a line in
  decisions.md "Desktop look", with the date.
- Dropped: 5.3 `docs/roadmap.md`: bump f done. `docs/system-config.md`: the two widgets in the KDE
  list if it keeps one.

## Workflow follow-up

- Archive the change (`/opsx:archive`) after 4.3 and group 5: the new `desktop-kde-widgets`
  spec is created.
