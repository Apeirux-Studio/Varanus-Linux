# Design

## Context

See proposal.md "Why". Upstream state, read from GitHub on 2026-12-30:
- Window Buttons: last release v0.14.0 (2025-02-23), 7 commits after it on master, none since
  2025-02-24. CMake with `KDecoration3` (min 6.2.90), `Plasma`, KF6 CoreAddons, Config,
  Declarative, Package, Svg. Pull request #31 (open, 5 files, +109/-25) fixes the settings
  menus (issue #30) and accepts `org.kde.kwin.aurorae.v2` (issue #37). A commenter on #37
  confirmed it on Plasma 6.8.2. The PR was written with an AI tool and nobody has reviewed it.
  Issue #33 (`libPlasma.so.6` not found) is a stale binary after a soname bump; it doesn't
  apply to a package built against the current Plasma.
- Window Title: last release v0.9.0 (2024-07-28), no commits since. QML only, no build
  system (upstream's `install.sh` copies the files). `contents/ui/main.qml` imports
  `org.kde.plasma.private.appmenu` and never uses it. Plasma 6.6 removed that module
  (plasma-workspace!6075), so the widget doesn't load (issue #40). Pull request #41
  deletes the line; it was confirmed on Plasma 6.6.1 and 6.7.5.

Tumbleweed (`tools/tw-pkg provides`, 2026-12-30): `kdecoration6-devel` 6.8.4,
`libplasma6-devel` 6.8.4, `kf6-kdeclarative-devel`, `kf6-kpackage-devel`, `kf6-ksvg-devel`
6.33.0 provide the build dependencies. Neither widget is packaged (`tw-pkg search`).

## Goals / Non-Goals

**Goals:**
- Both widgets load and work on Tumbleweed's Plasma 6.8 and stay buildable from pinned tags.

**Non-Goals:**
- A panel layout that uses them, such as a top bar that hides maximized windows' title bars.
  The layout is the look's (`desktop-kde-look`) and would be its own change.
- The fork's window-targeting rules (buttons follow borderless windows, per screen).
- Translations: neither upstream ships compiled ones, and Window Buttons has none in its tree.

## Decisions

### D1: Upstream tags plus upstream PRs as patches, not the fork
Each package pins the last upstream tag and carries the open upstream PR as a patch file,
downloaded from GitHub's `.patch` URL and named after it
(`applet-window-buttons6-pr31.patch`, `plasma6-window-title-applet-pr41.patch`). The spec
comment and `.changes` name the PR and the issue it fixes. When upstream merges and
tags, the patch goes.
Alternatives: the `ciolansteen` fork (same menu bug, no Aurorae fix, other behavior
changes; proposal.md); our own patches (no better than a PR others have tested); the KDE
Store (unpinned, per user, against decisions.md "Desktop look").
PR #31 gets a line-by-line review before it ships (task 1.2), since nobody upstream has
reviewed it.

### D2: Package names follow the upstream repos
`applet-window-buttons6` and `plasma6-window-title-applet`. Tumbleweed has no naming
pattern for third-party Plasma widgets (only `*-plasmoid` for two KDE ones), and
`plasma-panel-colorizer` already uses its repo name.

### D3: Required by `varanus-desktop-kde`, not by the look
They are apps the user can add, not parts of the default layout. In the look subpackage,
removing one would remove the look. In the meta, removing one removes only the meta, like
any default app (spec "A removed widget stays removed"; decisions.md "Desktop look",
changed 2026-12-15). Window Buttons is a v3 build, so it comes through the CPU marker:
`Requires: (applet-window-buttons6 if varanus-needs-x86-64-v3-cpu)`, as Klassy does.
Window Title is noarch: a plain `Requires:`.

### D4: Window Buttons builds like Panel Colorizer; Window Title installs by hand
Window Buttons: `obs_scm` on the `v0.14.0` tag, `%cmake_kf6`, `Requires(pre):
varanus-cpu-check`, `%check` for the QML plugin's `qmldir` and the plasmoid's
`metadata.json`. Its runtime Requires are the QML modules it imports. `rpm`'s automatic
dependencies cover only the libraries, and with `solver.onlyRequires` a missing module
means a broken widget. Window Title: `obs_scm` on `v0.9.0`, noarch, `%install` copies
`metadata.json` and `contents/` into `%{_kf6_plasmadir}/plasmoids/org.kde.windowtitle/`,
as `install.sh` does. Its QML imports (`org.kde.taskmanager`, `org.kde.activities`,
Kirigami, Plasma components) become Requires on their providers, found with
`tools/tw-pkg provides` (task 1.3).

### D5: The VM test adds the widgets with Plasma's scripting API
`tests/installer/agama-vm-test.sh` adds each widget to a new panel in the user's session
through `org.kde.PlasmaShell.evaluateScript` (as the user, with its `as_user` helper). It
then checks that the journal has no QML error naming the plugin ID, and that the widget's
config reads back its plugin. Clicking a button and reading the title need input in the
session; the test opens Kate, closes it with `kdotool` or the widget's D-Bus path if one
exists, else a screenshot shows the buttons and title, and the user checks the clicks
(task 3.3). Unverified: whether evaluateScript works from `systemd-run --user`.

## Risks / Trade-offs

- [PR #31 is unreviewed, AI-written code in a C++ plugin loaded by plasmashell] → Task 1.2
  reviews it. A crash would take plasmashell down, and the VM test would catch that.
- [Upstreams are dead; Plasma 6.9 may break them again] → The VM test runs on every ISO
  test. When Tumbleweed moves to 6.9, the check fails before a release reaches users.
- [Window Buttons with Klassy] → The applet draws buttons through the chosen decoration's
  KDecoration3 plugin. That Klassy's buttons draw this way is unverified; task 3.3 checks
  it. If they don't, the widget's own Breeze style is the default it falls back to.
- [Soname bumps (libPlasma 7 to 8 at 6.8)] → OBS rebuilds `:Core` against the new
  Tumbleweed by itself; the release flow tests the rebuilt package before `:Release`.

## Migration Plan

New packages, no migration. Existing installs get both with the `varanus-desktop-kde` 0.7.0
update. Rollback: drop the two Requires and release; installed widgets stay until removed.
