# Proposal

## Why

On a system installed from the Varanus ISO, GRUB's menu is Tumbleweed's: one top-level entry
and an "Advanced options" submenu that holds every kernel. `varanus-secureboot` saves the
default kernel as a submenu path, so GRUB highlights "Advanced options", not the kernel that
will boot (ISO Build6.1 install test, `boot2-grub.png`, 2026-12-20). The flat menu was decided
on 2026-12-07 as an image setting, but Agama installs from the repos and no image exists for
the installed system, so nothing sets it. The recovery entries also boot with the GPU driver
loaded, so a broken driver can black-screen the repair path too.

## What Changes

- The installer's post script writes `GRUB_DISABLE_SUBMENU=y` and
  `GRUB_CMDLINE_LINUX_RECOVERY="single nomodeset"` into the installed system's
  `/etc/default/grub` and rebuilds `grub.cfg`, before it sets the default boot kernel (its
  step 5). Agama already writes `GRUB_DEFAULT=saved`; the script checks it and sets it if not.
- Result on the installed system: GRUB lists every installed kernel (both flavors, every
  version) as a top-level entry, each followed by its recovery entry, and highlights the
  kernel that boots by default. Recovery entries boot single-user with `nomodeset`.
- The settings stay in `/etc/default/grub`, so later kernel updates rebuild the same layout.
- Test only: the install test also checks that `scx.service` and `ananicy-cpp.service` are
  active on the installed system (the roadmap's KIWI `config.sh` item, closed 2026-12-21).
- Packages: `varanus-installer` 0.2.8 (`installer/`, OBS `:Core`), then an ISO rebuild in
  `:Images`. No other package changes.
- Systems not installed from the ISO (an existing Tumbleweed install that adds our packages)
  keep Tumbleweed's submenu; `varanus-secureboot` already handles both layouts.

## Capabilities

### New Capabilities

- `boot-menu`: the layout of the installed system's GRUB menu: which entries it lists, in
  what order, which one is highlighted, and how recovery entries boot.

### Modified Capabilities

None. `boot-default-kernel` keeps its requirements; the flat menu only changes what GRUB
highlights for the default it already picks.

## Impact

- `installer/varanus-post.sh` (new step before step 5), `installer/varanus-installer.spec`
  and `.changes` (0.2.8).
- `tests/installer/agama-vm-test.sh`: checks on the installed system's `/etc/default/grub`,
  `grub.cfg` (no submenu, recovery lines with `nomodeset`), the GRUB screenshot, a boot of a
  recovery entry, and the two scheduler services.
- Decisions relied on: docs/decisions.md "GRUB menu" (changed 2026-12-21: recovery
  `nomodeset`, settings written by the post script), "Default boot kernel", "Installer",
  "Installer post script".
- OBS: `:Core` (varanus-installer), `:Images` (ISO rebuild). Both writes need the user's OK.
