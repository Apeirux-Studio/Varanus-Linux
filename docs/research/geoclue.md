# geoclue2: turning location sources off with a drop-in (tested 2026-12-13)

Run it yourself: `docker run --rm -v "$PWD/tests/geoclue:/t:ro" opensuse/tumbleweed bash /t/test.sh`

Question: can a drop-in turn every geoclue location source off, and can a user's drop-in
turn them back on? It decides where the drop-in for decisions.md "Location service off by
default" lives (OpenSpec change `add-desktop-kde`, task 1.2).

Setup: geoclue2 2.8.2-1.3 from Tumbleweed Oss in a throwaway container. A private system
bus (`dbus-daemon --system`), and geoclue run as `srvGeoClue` with `G_MESSAGES_DEBUG=all`.
Its debug log prints the merged configuration, one line per source. A location request
comes from the `where-am-i` demo. The demo agent authorizes it, as on Plasma (Tumbleweed
autostarts that agent in every desktop but GNOME). The Varanus drop-in
`20-varanus-location.conf` sets `enable=false` for `network-nmea`, `3g`, `cdma`, `modem-gps`,
`wifi` and `ip`. The user's file sets `enable=true` for `wifi` and `ip`.

| Case (`/etc/geoclue/conf.d/`) | Sources enabled | beaconDB lookups | where-am-i |
|---|---|---|---|
| empty (stock) | Network NMEA, 3G, CDMA, Modem GPS, WiFi, Static, IP | 22 | location, 25 km accuracy |
| `20-varanus-location.conf` | Static | 0 | no location |
| + user `90-location.conf` | WiFi, Static, IP | 14 | location, 25 km accuracy |
| + user `10-location.conf` instead | Static | 0 | no location |
| Varanus file + `/etc/geolocation` written | Static | 0 | location from the file (1000 m) |

- geoclue reads only `/etc/geoclue/geoclue.conf` and `/etc/geoclue/conf.d/*.conf`. Those
  are the only config paths in the binary; there is no `/usr` location. So the Varanus
  drop-in has to be a file in `/etc`.
- `conf.d` files load in name order after `geoclue.conf`, and a later file overrides an
  earlier one key by key. A user file that sorts after ours (`90-`) turns sources back on.
  One that sorts before it (`10-`) is overridden by ours.
- Tumbleweed's build looks up both Wi-Fi and IP locations at `https://api.beacondb.net`
  (`WiFi locate URL` in the debug log; IP method `ichnaea`, URL "method default"). With
  sources on, geoclue starts those lookups as soon as it starts. That happens before an agent has authorized
  any client. With the Varanus drop-in it made none.
- The static source stays on. It reads only `/etc/geolocation`, which no package ships. So
  a location is given out only if the user writes that file.
- Inferred, not tested: under systemd geoclue starts only through D-Bus activation, when an app
  asks. Here it was started by hand.

What "location off" means for users: apps that ask for a location (browsers, Plasma's
Night Light in its automatic mode, weather widgets) get none, and fall back to whatever
manual setting they have.

Night Light in Plasma 6.8 asks GeoClue, through Qt Positioning (`knighttimed`; the GeoClue
plugin is in `qt6-positioning`, which plasma6-workspace requires). Without a location its
default automatic mode uses fixed times, 18:00 to 06:00. Manual coordinates or own times in
System Settings work with location off. Read from the source, not tested:
`src/daemon/kdarklightmanager.cpp` and `kdarklightsettings.kcfg` in KDE/knighttime, branch
Plasma/6.8, 2026-12-14.

To turn location on, create
`/etc/geoclue/conf.d/90-location.conf`:

```ini
[wifi]
enable=true
[ip]
enable=true
```

Sources: the geoclue2 2.8.2-1.3 package (`/etc/geoclue/geoclue.conf`, `geoclue.service`,
the strings in `/usr/libexec/geoclue`) and geoclue's own debug log in the runs above.
