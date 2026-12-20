---
paths:
  - "images/**"
---

# KIWI images

- One KIWI description, one profile per desktop (`kde` now). Shared parts stay
  desktop-agnostic.
- The ISO package is a `_link` to `openSUSE:Factory/agama-installer` (decisions.md "ISO
  type", "ISO sources"). `images/` holds the `_link`, our full `agama-installer.kiwi` (it
  replaces Factory's; SPDX `GPL-2.0-only`) and our own files. Don't copy Factory's
  `config.sh`, `fix_bootconfig` or `live-root.tar.xz` into the repo: they come through the link.
  The exception is `config-cdroot/` (decisions.md "ISO sources", changed 2026-12-20): Factory's
  `fix_bootconfig.x86_64` with only the theme line changed, packed by `tools/push-images`.
  When the push stops on drift, carry Factory's change into our copy and update
  `config-cdroot/UPSTREAM`. Don't reformat their code.
  The package isn't scmsync: push it with `tools/push-images` after committing `images/`
  (`-n` for a dry run; the push is an OBS write and needs the user's OK).
- Keep our kiwi file close to Factory's so upstream changes carry over: its header lists
  every deliberate difference. Diff it against `osc cat openSUSE:Factory agama-installer
  agama-installer.kiwi` when Agama changes.
- The installer ISO's package list is the live system, not the installed one (Agama installs
  from the repos), so it keeps Factory's selection (`patterns-openSUSE-base`, kiwi's default
  Recommends handling). The Varanus package rules apply to `installer/varanus.yaml`.
- Images that *are* the installed system (a live KDE ISO, later): explicit package lists
  only. No patterns (`namedCollection`) and no recommends, so the installed system matches
  what `varanus-base` + the desktop package require.
- The ISO must check for x86-64-v3 (`/lib64/ld-linux-x86-64.so.2 --help` lists
  supported glibc-hwcaps) and refuse unsupported CPUs with a clear message.
- The v3 packages (arch `x86_64_v3`) install only when kiwi runs without
  `--target-arch` on a v3+ CPU: the `:Images` prjconf has `Target: x86_64-linux` (the
  x86_64_v3 Target inherited from `:Core` makes obs-build cross-build, which fails) and
  `Constraint: hardware:cpu:flag x86-64-v3` (decisions.md "CPU check", 4.).
- With `onlyRequired`, list `systemd` and `udev` explicitly (else the solver picks
  `systemd-mini`, which fails). Put `zypper` in the bootstrap (on OBS kiwi gets only the
  packages the description names, verified 2026-12-09), and `ca-certificates-mozilla`
  too when building locally from https repositories.
- No Packman or NVIDIA blob content; the first-boot helper offers them as opt-in.
- Changes must pass the QEMU boot test before `osc release` into `:Release`.
- Validate locally with `tools/tw kiwi-ng ... ` where feasible; heavy image builds run on OBS.
