# Proposal

## Why

The user wants two Plasma panel widgets on the KDE edition (roadmap bump f, 2026-12-30):
Window Buttons, which draws the active window's close, maximize and minimize buttons in a
panel, and Window Title, which shows its title and icon there. Neither is in Tumbleweed.
Both upstreams are unmaintained and break on current Plasma (Tumbleweed has 6.8.4), so
a user who adds them from the KDE Store today gets a widget that doesn't load or doesn't
draw. Varanus packages its own pinned copies of third-party desktop parts
(decisions.md "Desktop look", "Packaging").

## What Changes

- New package `applet-window-buttons6`, from `moodyhunter/applet-window-buttons6` v0.14.0
  (GPL-2.0, C++ with KDecoration3, plugin `org.kde.windowbuttons`). It ships upstream pull
  request #31 as a patch. That PR fixes the settings' decoration and color menus, broken
  since Plasma 6.6 (upstream issue #30). It also makes the widget recognize Plasma 6.8's
  Aurorae plugin ID `org.kde.kwin.aurorae.v2` (issue #37). Built for x86-64-v3.
- New package `plasma6-window-title-applet`, from `dhruv8sh/plasma6-window-title-applet`
  v0.9.0 (GPL-2.0, QML only, plugin `org.kde.windowtitle`, noarch). It ships upstream pull
  request #41 as a patch. That one-line patch drops an import of
  `org.kde.plasma.private.appmenu`, a module Plasma 6.6 removed; without it the widget
  doesn't load (issue #40).
- `varanus-desktop-kde` requires both, like a default app: installed by default
  (user, 2026-12-30), and a user can remove either one. Version 0.6.0 to 0.7.0.
- Both widgets show up in Plasma's "Add Widgets" list. The default panel layout is
  unchanged: neither widget is placed on the top bar or the dock by this change.
- Source choice (recommended to the user 2026-12-30): upstream plus patches, not the
  `ciolansteen/plasma-applet-window-buttons6` fork. The fork has the same menu bug (its
  issue #2) and lacks the Aurorae fix (its PR #3, open). Its other changes alter which window
  the buttons follow.

## Capabilities

### New Capabilities

- `desktop-kde-widgets`: the extra Plasma widgets the KDE edition installs (beyond
  Plasma's own), and that each one loads and works on the shipped Plasma.

### Modified Capabilities

None. `desktop-kde` "A removed default app stays removed" already covers removing a
package the meta requires; the new spec states it for the widgets.

## Impact

- Packages: `applet-window-buttons6/` and `plasma6-window-title-applet/` (new), both built in
  `home:johnny_swingdice:Varanus:Core`. `varanus-desktop-kde` (`desktop-kde/`) in `:Core`.
  All released to `:Testing` and `:Release` by the release flow. None is on the ISO, so no
  ISO rebuild is needed.
- Upstream sources: GitHub tags via `obs_scm`, as `plasma-panel-colorizer` does.
- Tests: an install test per package (`tests/<package>/`), and a VM check that both widgets
  load in a Plasma 6.8 session (added to a panel, no QML errors in the journal).
- Rebuilds: Window Buttons links `libPlasma` and `libkdecorations3`; a Plasma soname bump in
  Tumbleweed (as 6.6 and 6.8 did) needs a rebuild, which OBS does by itself.
- decisions.md entries relied on: "Desktop look" (our own pinned packages for third-party
  look parts), "CPU check" (v3 builds come through the CPU marker), "Patterns and
  recommends", "Desktop: KDE Plasma first". A new entry may record the upstream-plus-patch
  choice (design D1).
