# Design

## Context

See proposal.md "Why". `varanus-desktop-kde` already requires helpers that stock
Tumbleweed gets only through Recommends, and a few it doesn't get at all (the list in the
spec file's comments; decisions.md "Desktop Recommends"). `wl-clipboard` is one more of
those. Tumbleweed facts, from `tools/tw-pkg info wl-clipboard` and `rdeps` (2026-12-29,
snapshot 20261227):
- `wl-clipboard` 2.3.0-1.5, 174.6 KiB. Requires glibc and `libwayland-client.so.0`.
- It recommends `shared-mime-info`, `xdg-utils` and `mailcap`. Recommends are off on
  Varanus, so these come only if something else requires them.
- Neither KDE's packages nor its patterns recommend it.

## Goals / Non-Goals

**Goals:**
- `wl-copy` and `wl-paste` on every KDE install, working in the Plasma session.

**Non-Goals:**
- X11 clipboard tools (`xclip`, `xsel`). Varanus ships Wayland sessions only. A program
  that only knows X11 tools still reaches the clipboard through XWayland, but that is out
  of scope here.
- Clipboard history or GUI tools: Plasma's Klipper already has that.
- Other desktops. Each future desktop meta package adds the same Requires when it's built.

## Decisions

### D1: Requires in `varanus-desktop-kde`, not `varanus-base`
The tool is only useful with a Wayland compositor. In `varanus-base` it would pull
libwayland onto installs without a desktop. Putting it in the desktop meta package
follows decisions.md "Desktop: KDE Plasma first" (one meta package per desktop).
Alternative: a shared `varanus-desktop-common` package. It's not worth a new package for
one line now. Reconsider when the second desktop is packaged.

### D2: wl-clipboard's own Recommends, resolved by the install test
`wl-copy` guesses the MIME type of data that isn't plain text. Upstream documents that it
uses `xdg-mime` and the shared MIME database for this, and `mailcap`'s `/etc/mime.types`
for file names (upstream README; not verified on Tumbleweed). Plain text, the case in
the spec, needs none of them. Task 1.2 checks which of the three a KDE install already
has. Any that's missing and that `wl-copy` or `wl-paste` needs for text becomes a
Requires, with the reason in the spec file's comments. The others stay out and are
listed in the drift baseline if `tools/recommends-drift` reports them.

### D3: The round-trip test runs as the user inside the Plasma session
`tests/installer/agama-vm-test.sh` already runs commands in the user's session with
`systemd-run --user -M user@` (its `as_user` helper). Plasma imports `WAYLAND_DISPLAY`
into the user manager, so `wl-copy` finds the compositor. That import is inferred, not
verified: task 2.3 checks it first. KWin offers a data-control protocol, so `wl-copy`
needs no focused window. That is also unverified. If it fails, the test falls back to
running in a Konsole window.

## Risks / Trade-offs

- [`gh` may not use `wl-copy`] → The bump was seen with `gh`, but which clipboard tool
  `gh` calls isn't verified. Task 2.4 checks it against gh's source, and the scenario
  doesn't depend on `gh` alone.
- [175 KiB more on every KDE install] → Accepted (user's choice, 2026-12-29).
- [KWin changes its data-control support] → The VM round-trip test catches it on the
  next ISO test.
