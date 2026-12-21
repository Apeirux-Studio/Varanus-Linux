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
- `download.min_download_speed` in zypp.conf: whether libzypp then moves on to another mirror
  from MirrorCache's list, or fails the file, is not verified.

## In the VM test
`TW_MIRROR=<mirror base URL>` (`tests/installer/agama-vm-test.sh`) points the product's oss,
non-oss and update repos at one mirror, for test runs only. From 2026-12-17 the add-brave
runs (tasks 4.1, 4.1b, 4.1c) leave it unset and download through MirrorCache, as a user's
install does.

## Sources
- https://github.com/Firstyear/mirrorsorcerer
- https://github.com/marguerite/rankmirror
- https://github.com/marguerite/rankmirror-ng
- https://lists.opensuse.org/archives/list/factory@lists.opensuse.org/thread/M66UUZ6FS3WQTCXB5YYX7WP2C7HSFVUN/
- https://forums.opensuse.org/t/how-to-rank-mirrors-for-updates/140276
