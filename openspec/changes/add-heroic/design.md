# Design

## Context

The installer's software step lists Varanus patterns from `patterns-varanus` (`:Core`) that
the product file (`installer/varanus.yaml`) names under `user_patterns`. Today there is one,
`varanus_brave`: a marker that requires nothing, because Brave comes from a vendor repo that
Agama never loads ("Brave install"). The post script then installs the vendor app (step 6a)
and, in step 6c, removes every `patterns-varanus-*` package after taking the packages each
pattern requires out of `/var/lib/zypp/AutoInstalled` (docs/research/unpattern.md). Step 6c
was written for patterns that require their apps; none has done so yet.

`tests/release/ci-vm-test.sh` installs the product's mandatory patterns and packages and the
user patterns it preselects, so an unchecked pattern is never installed by the release test.

## Goals / Non-Goals

**Goals:**
- Heroic is one checkbox in the software step, off by default, installed by Agama's solver
  when checked (with its download in Agama's progress and required-space figures).
- No new installer code: step 6c handles the new pattern as written.

**Non-Goals:**
- A first-boot offer for Heroic, or for other apps (decisions.md "Heroic", alternatives).
- Packaging Heroic ourselves: Tumbleweed's 2.22.4 is current enough.

## Decisions

**D1. The pattern requires the app (not a marker).** `patterns-varanus-heroic` has
`Requires: heroic-games-launcher` and the usual `pattern()`, `pattern-category()`,
`pattern-order()` and `pattern-visible()` provides. Heroic is in Tumbleweed's OSS repo, which
Agama already loads, so nothing can block an install the way Brave's server could. Step 6c
then marks `heroic-games-launcher` as user-installed; its own dependencies stay
auto-installed but are required by it, so none is unneeded.
Alternative: a marker plus a post-script install, as Brave (no progress bar, no
required-space figure, and a second code path for no gain).

**D2. Category `Gaming`.** Agama groups patterns under their `pattern-category()` string as
given (docs/research/installer-app-selection.md: `Internet` showed as a heading). Tumbleweed's
own games pattern uses `Desktop Functions` (`patterns-games-games`, checked 2026-12-26), a
heading users of a gaming distro won't look under. `pattern-order()` 1100 puts it after
Brave's 1000 if both ever share a list. `pattern-icon()` is the freedesktop name
`applications-games`: Heroic installs no icon under `/usr/share/icons` (`tools/tw-pkg files`,
2026-12-26). Not verified: whether Agama's web UI shows pattern icons at all (task 4.1 looks).

**D3. The release test dry-runs the unchecked user patterns.** Since Heroic is not
preselected, `ci-vm-test.sh` would never notice Tumbleweed's Heroic becoming uninstallable
again, as it was on 2026-12-05. The test adds a `zypper --dry-run install -t pattern` of each
user pattern the product does not preselect, and reports a failure as a NOTE, not a FAIL: the
cause is in Factory, not in our candidate, and an install with Heroic unchecked still works.
Alternative: no check (the first sign would be a user's failed install with Heroic checked).

**D4. Noto Sans stays the default sans-serif (added 2026-12-26, user's choice).** Task 4.2's
first runs found `sans-serif` resolving to Roboto with Heroic checked: `nodejs-electron`
requires `google-roboto-fonts`, and `fonts-config` (required by `xorg-x11-fonts-core`) ships a
static `60-family-prefer.conf` whose `sans-serif` prefer list starts with Roboto. Without
Roboto the list falls through to Noto Sans, so the default changed with the user's app choice.
`varanus-settings` 0.9.0 ships `59-varanus-sans.conf`, a `sans-serif` prefer of Noto Sans:
fontconfig puts earlier files' prefers first, and 59 reads after `fonts-config`'s
`59-family-prefer-lang-specific*.conf`, so language-tagged text keeps its font, and after
`55-local.conf` and `56-user.conf`, so an admin's or user's preference wins. It is
desktop-agnostic and matches Plasma's UI font (decisions.md "Fonts").
Alternative: accept Tumbleweed's order (stock Tumbleweed KDE gets Roboto through
`patterns-fonts-fonts`), leaving the default font to depend on which apps are installed.

## Risks / Trade-offs

- [Tumbleweed's Heroic breaks again] → A user who checks it gets Agama's solver problem and
  can uncheck it; the release test's NOTE (D3) tells us first.
- [Heroic leaves Tumbleweed, or is renamed] → The pattern requires a missing package; same as
  above. Removing the choice is a product-file edit.
- [Heroic is ~600 MiB] → Only users who check it pay for it.
- [`fonts-config` changes its prefer list or file numbers] → `tests/fonts/roboto-test.sh`
  checks the order against current Tumbleweed; the VM test checks `sans-serif`.

## Migration Plan

New installs only. Installed systems are unchanged: the pattern is only ever installed by the
installer, and it is removed again by the post script. Roll back by dropping the
`user_patterns` entry (`varanus-installer`); the pattern subpackage can stay.
