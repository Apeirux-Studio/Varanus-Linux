# Tumbleweed mirrors and download speed

## Measured 2026-12-16
During a VM install (`tests/installer/agama-vm-test.sh`, `MIRROR=1`) the package download ran at
about 22 packages and 23 MB a minute. The guest's journal named the hosts its downloads went
to: `cdn.opensuse.org` 1475 requests, `mirror.umd.edu` 1024, a few others.

The same file (`/tumbleweed/repo/oss/x86_64/kernel-default-7.3.8-1.1.x86_64.rpm`, 205 MB) from
the host, twice, 15 to 30 s each:
`curl -sL -o /dev/null --max-time 15 -w '%{http_code} %{speed_download}\n' <mirror><path>`

| Mirror | Speed |
|---|---|
| `cdn.opensuse.org` (redirected to `mirror.umd.edu`) | 0.36 to 0.41 MB/s |
| `mirror.umd.edu/opensuse` | 0.38 to 0.42 MB/s |
| `mirror.us.leaseweb.net/opensuse` | 0.42 MB/s |
| `download.opensuse.org` | 0.25 MB/s |
| `ftp.fau.de/opensuse` | 26 to 27 MB/s |

So the host's line is not the limit; the mirrors MirrorCache picked were, by about 65 times.
Earlier VM installs took 19 to 75 minutes (`build-out/vm/look-5*.out`, "install took").
One location and one day: not a ranking of mirrors in general. Whether the host used IPv6
that day was not recorded.

## Measured 2026-12-17, IPv4 only
The user turned IPv6 off on the host (no global IPv6 address, no IPv6 default route) after
seeing a Tumbleweed ISO download run much faster without it (the user's own test, before and
after). Then, on an idle line: `tests/mirrors/speed-test.sh` (the current DVD ISO,
Snapshot20261215, 20 s per try, two tries; log `build-out/mirror-speed-20261217-*.log`).

| Mirror | Connect time | Speed, one connection |
|---|---|---|
| `download.opensuse.org` (redirected to `mirror.umd.edu`) | | 2.4 to 2.9 MB/s |
| `cdn.opensuse.org` (redirected to `mirror.umd.edu`) | | 3.4 to 3.8 MB/s |
| `mirror.umd.edu/opensuse` (US) | 52 ms | 3.4 to 3.5 MB/s |
| `mirror.siena.edu/opensuse` (US) | | 2.7 to 3.5 MB/s |
| `mirror.us.leaseweb.net/opensuse` (US) | 27 ms | 3.4 to 3.9 MB/s |
| `mirrors.nxthost.com/opensuse` | 129 ms | 19 to 23 MB/s |
| `ftp.fau.de/opensuse` (Germany) | 102 ms | 17 to 25 MB/s |

- The same U.S. mirrors are about 9 times faster than on 2026-12-16 (0.4 MB/s). That IPv6
  was the cause is inferred from the user's test and the change, not measured side by side
  here.
- The U.S. mirrors are nearer but still 5 to 7 times slower per connection than the two
  European ones. Speed grows with connections: three parallel range requests to
  `mirror.umd.edu` gave 2.9 + 3.0 + 3.1 = 9.0 MB/s, to `mirror.us.leaseweb.net` 9.1 MB/s. So
  something on those routes or servers limits each connection to about 3 MB/s.
- MirrorCache still sends this host to `mirror.umd.edu` first.

## Our OBS repos, measured 2026-12-21, IPv4 only
Home projects aren't mirrored: `download.opensuse.org` redirects each file to
`downloadcontent2.opensuse.org` (docs/research/installer.md, "Download speed", 37 to 40 KB/s
on 2026-12-10). The same kind of file from the host, IPv6 still off:
`curl -sL -o /dev/null --max-time 25 -w '%{url_effective} %{speed_download}\n' <url>`, then
twice more with `-4` against `downloadcontent2` directly, 20 s each.

| File | Speed, one connection |
|---|---|
| `Kernel/x86_64_v3/x86_64/kernel-cachyos-7.3.8.1-1.10.x86_64.rpm` (227 MB) | 21.5 MB/s, whole file in about 11 s |
| the same, `-4`, two tries | 26.4 to 26.8 MB/s |

- About 650 times faster than on 2026-12-10. A 40 KB/s limit per connection is not there now.
  Whether IPv6 was the cause on 2026-12-10 is not known: `-6` can't be tried with IPv6 off.
  One host, one day.
- So the installer can keep downloading our packages from OBS; carrying them on the ISO is
  no longer needed for speed (roadmap "Later", decided with the user 2026-12-21).

## Tools (looked up 2026-12-16, not tried)
- zypper has no command that ranks mirrors. Mirror choice is server-side: `download.opensuse.org`
  and `cdn.opensuse.org` run MirrorCache, which redirects each file.
- `mirrorsorcerer` 0.1.3 is in Tumbleweed (`repo-oss`, no Recommends): a systemd service and
  a fixed `pool.json`. Per its README it times only openSUSE's MirrorCache instances
  (`mirrorcache`, `-au`, `-us`), which still redirect each file to a mirror; it rewrites the
  files in `/etc/zypp/repos.d/` (backups `*.msbak`) and also edits `/etc/zypp/zypp.conf`
  (metadata refresh 10 minutes to 18 hours). Both clash with Varanus's vendor config rule.
  Last push 2025-06-25.
- `rankmirror` (Ruby gem, last push 2017-03-07) and `rankmirror-ng` (Go, 2021-07-04) rank by
  download speed among other measures and write the chosen mirror into the repo files. Not in
  Tumbleweed.
- `download.min_download_speed` in zypp.conf: tested 2026-12-26, see "A minimum speed drop-in".

## A minimum speed drop-in, tested 2026-12-26
Question: does a vendor drop-in setting `download.min_download_speed` make zypper leave a
slow mirror for another, and can a drop-in make zypp prefer IPv4? libzypp 17.38.19,
zypper 1.14.103, curl 8.23.0 (`opensuse/tumbleweed` image of 2026-12-26).

Run from the repo root (about 4 minutes):
`docker run --rm -v "$PWD/tests/mirrors:/t:ro" opensuse/tumbleweed bash /t/slow-mirror-test.sh`

Setup: `download.opensuse.org` is mapped to 127.0.0.1, where `tests/mirrors/fake-mirror.py`
plays MirrorCache. It serves the repodata itself, redirects every RPM to a slow mirror (16
KB/s a connection), and answers `?mirrorlist` in MirrorCache's JSON format. 6 unsigned
packages of 3 MB each. The drop-in is
`/usr/etc/zypp/zypp.conf.d/90-speed.conf`: `download.min_download_speed = 200000`,
`download.min_download_speed_time = 5`. Each zypper run is killed after 90 s.

| Case | Mirror list | Drop-in | Result |
|---|---|---|---|
| baseline | slow, fast | no | killed at 90 s, 2 of 6 RPMs (from the fast mirror); the slow transfers never fail |
| min-speed (`--download-only`) | slow, fast | yes | 11 s, 6 of 6; 5 transfers cut ("Operation too slow"), "trying next mirror" |
| min-speed-install | slow, fast | yes | 11 s, 6 of 6 installed, exit 0 |
| allslow (`--download-only`) | slow, slow | yes | 30 s, **exit 0** with 0 of 6 RPMs downloaded |
| allslow-install | slow, slow | yes | 30 s, exit 4, "Installation has completed with error", nothing installed |

What libzypp does (source of 17.38.19, matched by the run's `/var/log/zypper.log`):
- For a repo whose single baseurl is on `download.opensuse.org` or `cdn.opensuse.org`, libzypp
  fetches `<baseurl>?mirrorlist` by itself ("Detected opensuse.org baseUrl with no mirrors",
  `RepoInfo.cc`) and adds those URLs as the repo's mirrors.
- `zypper in`/`up`/`dup` downloads packages with the commit preloader, over
  `download.max_concurrent_connections` connections (default 5). It spreads them over the
  baseurl and the mirror list. A failed transfer, a cut slow one included (curl
  `OPERATION_TIMEDOUT`), taints that mirror and the file is retried on the next one.
- If a file fails on every mirror, the commit is aborted ("Some packages could not be
  provided"). There is no fallback to a slower path.
- `download.min_download_speed` is curl's `LOW_SPEED_LIMIT` in bytes a second, averaged over
  `download.min_download_speed_time` (default 60 s). The default is 0, off. With no minimum, a
  transfer that sends nothing for `download.transfer_timeout` (180 s) fails, and each transfer
  is capped at 3600 s (`zypp-curl/ng/network/request.cc`).
- IPv4: zypp.conf has no key for it. Only the environment variable
  `ZYPP_MEDIA_CURL_IPRESOLVE=4` (or `6`) sets curl's `IPRESOLVE`, so a zypp.conf.d drop-in
  can't do it.
- GeoIP: `download.use_geoip_mirror` is on by default. `https://download.opensuse.org/geoip`
  answered `cdn.opensuse.org` (region `na`) for this host, and libzypp rewrites the host to it.

Real mirror lists, 2026-12-26 (`curl 'http://download.opensuse.org/tumbleweed/repo/oss/?mirrorlist'`):
- Tumbleweed oss: JSON with 4 distinct U.S. mirrors (`mirror.siena.edu`, `mirror.clarkson.edu`,
  `mirrors.acm.wpi.edu`, `opensuse-mirror-gce-us.susecloud.net`), each listed twice;
  `cdn.opensuse.org` gave the same kind of list. No European mirror is in it.
- Our repos (`/repositories/home:/johnny_swingdice:/Varanus:/Release/x86_64_v3/?mirrorlist`):
  HTTP 425 "The file is unknown, retry later"; the project directory gave 204, empty. So
  our repos have no mirrors; libzypp lets an automatic mirror list fail.

Conclusions:
- The drop-in works as libzypp documents it: a vendor file under `/usr/etc/zypp/zypp.conf.d/`
  is read, and a slow mirror is left for the next one in MirrorCache's list.
- The next mirror is only one of the few nearby mirrors MirrorCache lists. It can't reach the
  far, faster mirrors measured on 2026-12-16 and 2026-12-17.
- When every mirror is below the minimum, a slow download becomes a failed one: `zypper in`
  exits 4 with nothing installed, and `--download-only` even exits 0 with nothing downloaded.
  That can happen on a slow line (the minimum is per connection, so with 5 connections a line
  below 5 times the minimum), or on our own repos, which have no second mirror (OBS gave 40
  KB/s on 2026-12-10).
- Without the setting the preloader already spreads its 5 connections over the listed mirrors
  (baseline: the fast mirror served 2 of the first 4 files that started).
- Not tried: PackageKit (Discover) and Agama use libzypp too, so the same rules should apply
  (inferred). IPv4 versus IPv6 speed was not compared side by side.

## cdn.opensuse.org, checked 2026-12-26
`cdn.opensuse.org` is a Fastly CDN that openSUSE switched the core repos to in 2023 (openSUSE
news, 2023-07-31). `openSUSE-repos-Tumbleweed` 20260423 (what `varanus-base` requires) has
`disturl="http://cdn.opensuse.org"`, so Varanus systems already use it for Tumbleweed's repos.
Our own repos (`repos/repoindex.xml`) use `https://download.opensuse.org/repositories/...`.
Headers from `curl -sS -o /dev/null -D - <url>`, IPv4 only:

| Request | Answer |
|---|---|
| `cdn.opensuse.org/tumbleweed/repo/oss/repodata/repomd.xml` | 200 from Fastly (`via: 1.1 varnish`, `x-served-by: cache-iad-…`, `x-cache: HIT`, `age: 573`) |
| `cdn.opensuse.org/tumbleweed/repo/oss/x86_64/kernel-default-7.3.9-1.1.x86_64.rpm` | 302 through Fastly (MISS) to `mirror.stadtwerke-soest.de`, the same redirect `download.opensuse.org` gave |
| our `:Release/x86_64_v3/x86_64/kernel-cachyos-7.4.0.1-2.1.x86_64.rpm` via `cdn.opensuse.org` or `download.opensuse.org` | 302 to `ftp.gwdg.de` from both |
| that RPM (227 MB), whole file, two tries each | `cdn.opensuse.org` 31.6 and 34.1 MB/s, `download.opensuse.org` 25.0 and 39.8 MB/s |

- Fastly caches the metadata; RPMs are still redirected by MirrorCache to a mirror, the same
  one whichever host is asked. So the CDN shortens metadata fetches but doesn't choose a
  faster mirror.
- Our home project's RPMs now come from a mirror (`ftp.gwdg.de`); on 2026-12-21 they came from
  `downloadcontent2.opensuse.org`. Its `?mirrorlist` still gives 425 or an empty 204, so zypp
  has no second mirror for our repos (see "A minimum speed drop-in").

## In the VM test
`TW_MIRROR=<mirror base URL>` (`tests/installer/agama-vm-test.sh`) points the product's oss,
non-oss and update repos at one mirror, for test runs only. From 2026-12-17 the add-brave
runs (tasks 4.1, 4.1b, 4.1c) leave it unset and download through MirrorCache, as a user's
install does.

## Sources
- https://news.opensuse.org/2023/07/31/try-out-cdn-with-opensuse-repos/
- libzypp 17.38.19 source, https://github.com/openSUSE/libzypp/tree/17.38.19:
  `zypp/zypp/target/commitpackagepreloader.cc`, `zypp/zypp/RepoInfo.cc` (`mirrorUrls`),
  `zypp/zypp/repo/RepoMirrorList.cc`, `zypp/zypp/media/MediaHandlerFactory.cc`,
  `zypp-logic/zypp-media/mediaconfig.cc`, `zypp-logic/zypp-curl/ng/network/request.cc`
- https://github.com/Firstyear/mirrorsorcerer
- https://github.com/marguerite/rankmirror
- https://github.com/marguerite/rankmirror-ng
- https://lists.opensuse.org/archives/list/factory@lists.opensuse.org/thread/M66UUZ6FS3WQTCXB5YYX7WP2C7HSFVUN/
- https://forums.opensuse.org/t/how-to-rank-mirrors-for-updates/140276
