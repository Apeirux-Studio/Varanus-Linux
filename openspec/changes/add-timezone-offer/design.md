# Design

## Context

See proposal.md "Why" and decisions.md "Time zone". What exists today:

- `installer/varanus-post.sh` runs in the live installer after the packages and Agama's
  finishing step, with the new system at `/mnt`. Step 1 already reads `agama config show` with
  `jq` for the first user.
- Varanus Setup (`firstboot/`) is a PyQt6 window running as the user, plus a root helper
  started with `pkexec` that takes only a verb and fixed options (decisions.md "First-boot
  helper"). `system_state()` reads every offer's state from the system each time, with no
  marker of its own (add-first-boot-helper design D5). `offers_left()` decides whether
  `--autostart` opens the window. One polkit action, `org.varanus.firstboot.setup`
  (`auth_admin_keep`), covers the helper by its exec path.

Tumbleweed and Agama behavior relied on:

| Fact | Where verified |
|---|---|
| Agama's default zone is a hardcoded `Europe/Berlin`; with nothing picked, `agama config show` before the install has no `l10n` | installer.md "Time zone" (2026-12-30) |
| `agama config show` after the install has `l10n.timezone` when a zone was picked, and none when not | **not yet**: task 1.1 |
| `/mnt/etc/localtime` exists when the post script runs, as a link into `zoneinfo/` | **not yet**: task 1.1 |
| `/etc/localtime` is a relative link, `../usr/share/zoneinfo/<zone>` | user's machine, 2026-12-30 (`ls -l`) |
| `timezone` ships `/usr/share/zoneinfo/zone.tab` and `iso3166.tab`; `varanus-base` requires `timezone` | host, `rpm -qf`, `rpm -q --whatrequires timezone`, 2026-12-30 |
| `zone.tab`: 247 countries, 216 with one zone; the first row of a several-zone country is its main zone (`US` → `America/New_York` "Eastern (most areas)", `DE` → `Europe/Berlin` "most of Germany") | host, timezone 2026e, 2026-12-30 |
| `timedatectl list-timezones` runs without root (599 zones) | host, 2026-12-30 |
| That list is tzdata.zi's `Z` and `L` names plus `UTC`: the same 599 zones read directly; in a container with no timedated `timedatectl list-timezones` fails ("Host is down") | host, systemd 262, timezone 2026e, and a Tumbleweed container, 2026-12-30 (`state-test.py` `test_known_zones_as_timedatectl`) |
| `https://download.opensuse.org/rest/myip` answers `{"country":"US","ip":"…","region":"NA"}` as JSON; so do `mirrorcache.opensuse.org`, `mirrorcache-us` and `cdn.opensuse.org` | curl from the host, 2026-12-30; route `my_ip#show` in MirrorCache `lib/MirrorCache/WebAPI.pm` |
| `timedatectl set-timezone` as root changes `/etc/localtime` at once, and Plasma's clock follows without a new login | **not yet**: task 4.1 |

## Goals / Non-Goals

**Goals:**
- An offer that shows up only when the installer's default was kept, ends for every user once
  answered, and ends by itself when the zone was changed some other way.
- Detect makes one request to a server the system already uses, only on a click.

**Non-Goals:**
- Changing Agama: no zone guess in the installer (decisions.md "Time zone", alternatives).
- The hardware clock in local time (dual boot with Windows). That is its own question.
- Locale or keyboard follow-ups from the detected country.
- Updating the zone when the user travels. The offer is a one-time question.

## Decisions

### D1: The installer writes a marker holding Agama's zone

After step 1 the post script checks `jq -e '.l10n.timezone // empty'`. When it is absent, it
writes `/mnt/var/lib/varanus-firstboot/timezone-default`, mode 0644, one line: the zone
`/mnt/etc/localtime` links to (the part after `zoneinfo/`). If that link is missing or
unreadable, it writes `Europe/Berlin`, Agama's hardcoded default. A `RESULT timezone` line logs
which case ran. A picked zone writes nothing. A failure never stops the install, as with the
other steps.

`varanus-firstboot` owns the directory (`%dir`) and the file (`%ghost`), so `rpm -qf` names
it and removing the package removes it. The post script still runs `install -d`, so the step
works even if the package is missing. Then no window would read the marker, which is harmless.

Why a marker: the installed system alone can't tell a kept default from a German user who
picked Berlin. Only the installer knows. Why the zone in it: see D2.

Alternatives: compare the current zone with `Europe/Berlin` in the window, with no marker.
That would ask every user who picked Berlin in the installer, and anyone who set it later. Rejected. A systemd-firstboot style prompt on the console. Rejected: Varanus
Setup is where first-login questions go (decisions.md "First-boot helper").

### D2: The offer applies while the marker exists and the zone still matches it

`system_state()` gains `timezone`: `None` without a marker, else `{"default": <marker zone>,
"current": <zone /etc/localtime links to>}`. `offers_left()` lists `timezone` when both are
equal. So a zone changed in System Settings or with `timedatectl` ends the offer with no root
step (spec: "A zone changed elsewhere ends the offer"). The window reads both files without
root.

Alternative: the offer applies while the marker exists, whatever the zone. Rejected: a user
who fixed the zone in System Settings would still be asked.

### D3: One root verb, `timezone`, with `--set` or `--keep`

`root timezone --set <zone>`: the zone must be one `timedatectl list-timezones` lists, or the
helper exits `EXIT_USAGE` and changes nothing. The helper and the window read that list from
tzdata.zi as systemd does (`known_zones()`), so the check needs no running timedated
(changed during apply, 2026-12-30: see "Context"). It then runs `timedatectl set-timezone <zone>`,
checks `timedatectl show -p Timezone --value`, and removes the marker. `root timezone --keep`
removes the marker; with no marker it is a no-op that exits 0. Output follows the helper's
`::`, `$`, `!!` lines, so the window's log shows the same commands a user could run.

`timedatectl` and not a direct link to `zoneinfo/`: timedated updates `/etc/localtime`, and
watchers see the change through its D-Bus signal.

Keep goes through root too (user's choice, 2026-12-30): the marker is system-wide, so no other
admin user is asked again.

Alternatives: Set runs `timedatectl set-timezone` as the user, through timedated's own polkit
action (`auth_admin_keep`). With D2 that ends the offer without removing the marker. Rejected:
Keep needs the root helper anyway, and two password paths for one panel is worse. Also, a stale
marker would bring the offer back if the user set the zone back to it. Keep in the user's
config, without a password. Rejected by the user: other admin users would be asked too.

### D4: One polkit action, with its message widened

pkexec picks the action by the helper's exec path, so the verb shares
`org.varanus.firstboot.setup`. Its description becomes "Set up media codecs, the NVIDIA driver
and the time zone". Its message becomes "Authentication is required to install software or
change system settings". `auth_admin_keep` stays, so one password covers several offers for a
few minutes.

Alternative: a second action matched by `org.freedesktop.policykit.exec.argv1`. Not verified
for Tumbleweed's pkexec, and one helper with one action is the rule today. Not worth it for a
message.

### D5: Detect asks MirrorCache for the country, then tzdata's `zone.tab` gives the zones

On a click the window starts a thread, as the NVIDIA license download does. It runs
`GET https://download.opensuse.org/rest/myip` with a 10 s timeout and reads at most 4 KiB. It
sends no cookies, no query and no headers beyond urllib's defaults. The window shows and logs
only the country: `ip` is never displayed or logged. The country must match `^[A-Z]{2}$`.
`zone.tab` rows for it, kept only when `timedatectl list-timezones` lists them, become the
list. `iso3166.tab` gives the country's name ("Detected: United States").

- One zone: the list shows all zones as before, with that zone selected.
- Several zones: the list shows only that country's zones as "<zone>: <tzdata comment>", with
  the first row selected, and an "All zones" entry to go back.
- No country, `Unknown`, or no row in `zone.tab`: "The location is unknown", selection kept.
- Network error, timeout, an HTTP error or bad JSON: "Couldn't reach download.opensuse.org"
  (or the parse error), selection kept.

The button reads "Detect", and beside it "Asks download.opensuse.org for your country". A host
name is not a Varanus name, so naming it is fine (trademark rule: upstream hosts may be named).

Why MirrorCache: every Varanus system sends its address to `download.opensuse.org` on each
refresh. So Detect tells no new party anything (user's choice, 2026-12-30). Why `zone.tab` over
`zone1970.tab`: `zone1970.tab` merges countries with the same clocks since 1970, so Denmark
would get `Europe/Berlin` and look wrong. `zone.tab` has a row per country (`DK` →
`Europe/Copenhagen`), and `timedatectl` lists those zones.

Alternatives: `geoip.fedoraproject.org/city` gives the exact zone, but it is a third party
Varanus otherwise never contacts. `geoip.ubuntu.com/lookup` is the same, with a known bug on
accented names. Neither publishes terms (checked 2026-12-30). ip-api.com's free tier is
non-commercial only. GeoClue stays off (decisions.md "Location service off by default"), and its
IP source would be a third party too.

### D6: The panel

A "Time zone" box comes first in the window, above codecs. It is the quickest and touches every
user. It holds a line "Current time zone: Europe/Berlin (the installer's default)", an editable
combo box of zones that filters as the user types, Detect with its server line, Set and Keep,
and a status line. Done texts: "Done. The time zone is now America/Chicago." and "Done. The time
zone stays Europe/Berlin." Once answered, the box shows "Time zone: <zone>" and nothing else.
Without a marker the box is hidden.

The intro line widens from software to settings. Failures use `failure_text()` with
`OFFER_NAME["timezone"] = "The time zone"`, so canceled authentication reads as it does for the
other offers.

### D7: Versions and release

`varanus-firstboot` 0.2.0, with `Requires: timezone` (it reads `zone.tab` and `iso3166.tab`;
`varanus-base` brings it today, but the helper must not rely on that) and `Requires: systemd`
(for `timedatectl`). `varanus-installer` 0.5.0. Both in `:Core`, released together, then the
ISO rebuilt from `:Release`. An installer without the step writes no marker, so a firstboot
0.2.0 on an old install shows no time zone offer. That is how existing systems stay unasked.

## Risks / Trade-offs

- [After the install, `agama config show` may not keep `l10n.timezone` for a picked zone, or may
  keep one for an unpicked zone] → Task 1.1 checks both cases in the VM before the step is
  written. If neither config nor anything else tells them apart, stop and bring it back to the
  user. The decision rests on telling them apart.
- [`/mnt/etc/localtime` may not exist yet when the post script runs] → The fallback writes
  `Europe/Berlin` (D1). Task 1.1 records which case is true.
- [A several-zone country needs one more click, and the first row may be wrong (US users in
  Chicago get New York preselected)] → The list shows only that country's zones with tzdata's
  area labels. Nothing is set without Set.
- [MirrorCache's `/rest/myip` is undocumented and may change or vanish] → The failure path keeps
  the picker usable. The parse is strict, so a changed reply fails cleanly. Swapping the server
  is one constant.
- [GeoIP can be wrong: VPNs, travel, carrier-grade NAT] → Detect only preselects.
- [`vm-test.sh` ends with "no offer left, so no window opens"] → With the marker, the time zone
  offer must be answered first in that run (task 4.1).
- [Plasma's clock may keep the old zone until a new login] → Task 4.1 checks it. If it does, the
  done text says to log out.

## Migration Plan

Existing installs have no marker, so nothing changes for them (D7). Rollback: release the
previous `varanus-firstboot`. A leftover marker is then ignored, and rpm removes the ghost file
only on erase.
