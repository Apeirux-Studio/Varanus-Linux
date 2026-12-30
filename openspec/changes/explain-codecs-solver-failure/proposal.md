# Proposal

## Why

On 2026-12-28, the codecs offer failed on the user's machine. Tumbleweed had moved to
`libcodec2-1_3`, and Packman's `libavcodec62` `pm.6` still needed `libcodec2.so.1.2`.
The window said only "zypper found a dependency problem. The log shows zypper's message."
That doesn't say what went wrong or that waiting fixes it. Packman's `pm.7` fixed it by
2026-12-30 (docs/research/packman.md "Tumbleweed moves a library before Packman rebuilds").
Tumbleweed will move libraries ahead of Packman again, so the helper should say so plainly
(roadmap bump c). Also, the Packman repo the run added stays configured after the failure.
Only a failed refresh removes it today.

## What Changes

- When the codecs install stops because a Packman build needs a shared library that no
  repo provides, `firstboot/root` names the library and exits with a new code,
  `EXIT_PACKMAN_BEHIND` (10).
- The window says Packman hasn't rebuilt its codecs for this Tumbleweed yet, that nothing
  was installed, and to try again in a day or two. Other dependency problems keep today's
  text.
- When the codecs install step fails and no package came from Packman, the root helper
  removes the Packman repo it added in that run, as it already does when the refresh fails.
  A repo that was there before the run stays.
- Packman's pinned key, once imported, stays imported (unchanged). The user picked the
  offer, and a retry needs the key.
- No mirror change. Packman's own mirror list has the same five mirrors as the helper and
  none in North America (packman.md "Root helper", read 2026-12-30).

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `first-boot-helper`: "Progress and failures are shown" gains a scenario for a codecs
  failure caused by Packman lagging Tumbleweed.
- `media-codecs`: a new requirement, "A failed codecs offer leaves no new Packman repo".

## Impact

- Package: `varanus-firstboot` (`firstboot/`), 0.1.3 to 0.1.4, built in
  `home:johnny_swingdice:Varanus:Core`, released to `:Testing` and `:Release` by the release
  flow. It isn't on the ISO (`images/agama-installer.kiwi`), so no ISO rebuild is needed.
- Files: `firstboot/root` (classify, cleanup after the install step),
  `firstboot/varanus_firstboot.py` (the new exit code), `firstboot/varanus-firstboot`
  (advice and fallback text).
- Tests: `tests/varanus-firstboot/root-test.sh`, `tests/varanus-firstboot/ui-test.py`.
- decisions.md entries relied on: "Codecs and NVIDIA: first-boot opt-in", "First-boot
  helper: a PyQt6 window with a pkexec root helper", "Packman codecs: Essentials, an explicit
  switch list in one transaction". No new decision is needed.
