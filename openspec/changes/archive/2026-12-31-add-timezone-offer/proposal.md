# Proposal

## Why

Agama never guesses the time zone. Unless the user opens "Language and region", every install
gets a hardcoded `Europe/Berlin`. That happened on the user's machine on 2026-12-28
(docs/research/installer.md "Time zone"). So a user outside Central Europe sees a clock that is
hours off, and nothing tells them why. Decided 2026-12-30 (decisions.md "Time zone"): Varanus
Setup asks at the first login when the installer's default was kept. The decision leaves three
things to this change: how the installer records the case, the lookup service, and the root verb.

## What Changes

- The installer's post script notes when no time zone was picked. It reads Agama's config
  (`agama config show`, as step 1 already does). When `l10n.timezone` is absent, it writes a
  marker on the installed system holding the zone Agama set.
- Varanus Setup gets a third offer, "Time zone". It applies while the marker exists and the
  system's zone is still the one in the marker. So a zone changed any other way (System
  Settings, `timedatectl`) also ends it. A zone picked in the installer never brings it up.
- The offer shows the current zone, a searchable list of zones, Set, Keep, and Detect.
  - Set changes the system's zone with a new root verb, `root timezone --set <zone>`. The
    verb accepts only a zone that `timedatectl list-timezones` lists, then removes the marker.
  - Keep removes the marker (`root timezone --keep`), so no admin user is asked again. It
    takes the admin password once, like the other offers (user's choice, 2026-12-30).
  - Detect looks up the country from the IP address, only when the user clicks it. It asks
    `download.opensuse.org/rest/myip` (MirrorCache), the server every Varanus system already
    contacts on each refresh, so no new party learns the address (user's choice, 2026-12-30).
    The window names that server beside the button. tzdata's `zone.tab` turns the country
    into its zones. A country with one zone is preselected. For a country with several, the
    list shows only that country's zones with tzdata's labels, and its first zone is preselected.
    Detect never sets anything by itself: the user still clicks Set.
- No location lookup happens without the click. GeoClue stays off (location-service spec,
  unchanged).

## Capabilities

### New Capabilities

- `system-time-zone`: the installed system's time zone is the one the user meant. That covers
  the installer recording an unpicked zone, the first-login offer, its Set, Keep and Detect,
  and the rule that no lookup happens unasked.

### Modified Capabilities

None. `first-boot-helper` requirements are written per offer in general ("at least one of
its offers applies"), so the time zone offer falls under them as they stand. Its Purpose line
names codecs and NVIDIA's driver; the archive step updates that line.

## Impact

- Packages:
  - `varanus-installer` (`installer/`), 0.4.0 to 0.5.0: `varanus-post.sh` writes the marker.
    Built in `home:johnny_swingdice:Varanus:Core`, released by the release flow. It is on the
    ISO (`images/agama-installer.kiwi`), so the ISO must rebuild after the release
    (release-flow.md "ISO from :Release").
  - `varanus-firstboot` (`firstboot/`), 0.1.4 to 0.2.0: the offer, the root verb, the marker's
    directory, and `Requires: timezone` (it reads `zone.tab` and `iso3166.tab`). Built in
    `:Core`; not on the ISO.
- Files: `installer/varanus-post.sh`; `firstboot/varanus_firstboot.py` (state, zone tables,
  lookup), `firstboot/root` (the verb), `firstboot/varanus-firstboot` (the panel),
  `firstboot/org.varanus.firstboot.policy` (its description names the new offer),
  `firstboot/varanus-firstboot.spec`, the desktop files' comments.
- Tests: `tests/varanus-firstboot/state-test.py`, `root-test.sh`, `ui-test.py`, `vm-test.sh`;
  `tests/installer/agama-vm-test.sh` (a `TIMEZONE=` input, marker checks).
- Network: one HTTPS request to `download.opensuse.org` per Detect click; none otherwise.
- decisions.md entries relied on: "Time zone" (this change settles its open points),
  "First-boot helper: a PyQt6 window with a pkexec root helper, opened by XDG autostart",
  "Installer: stock Agama with a Varanus product file, image profile and post script",
  "Location service off by default". No new decision is needed. The "Time zone" entry gets
  a line naming the service picked here.
