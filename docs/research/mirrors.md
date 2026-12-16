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
One location and one day: not a ranking of mirrors in general.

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
non-oss and update repos at one mirror, for test runs only.

## Sources
- https://github.com/Firstyear/mirrorsorcerer
- https://github.com/marguerite/rankmirror
- https://github.com/marguerite/rankmirror-ng
- https://lists.opensuse.org/archives/list/factory@lists.opensuse.org/thread/M66UUZ6FS3WQTCXB5YYX7WP2C7HSFVUN/
- https://forums.opensuse.org/t/how-to-rank-mirrors-for-updates/140276
