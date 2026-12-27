# Installer app selection and vendor repo keys (tested 2026-12-16)

Context: the `add-brave` review (task 3.4) found that the installer can't trust Brave's key.
Then an explore session looked at letting the user pick apps in the installer. Nothing is
decided yet: see docs/roadmap.md "Next up".

## How Agama trusts repo keys

Agama build on `build-out/vm/agama/agama.iso` (squashfs created 2026-11-19). The live root
is `build-out/vm/agama/extract/sq/LiveOS/rootfs.img` (ext4). Read it with
`debugfs -R 'dump /usr/bin/agama-web-server OUT' rootfs.img`, then `strings`.

| Finding | How it was seen |
|---|---|
| `ZyppServer::import_gpg_keys` imports `/usr/lib/rpm/gnupg/keys/gpg-*` ("Importing GPG key: ...") | `strings agama-web-server` |
| It runs only when `agama-web-server` starts (12:19:00, and 13:19:07 after the test's restart), before the repos are added (13:19:12). There is no import later, and none during the install. | `build-out/vm/agama-run/installer-journal.log`, run of 2026-12-16 |
| `gpgFingerprints` only answers libzypp's "trust this key?" question. That question comes up only for a key libzypp already holds, which normally comes from `repomd.xml.key`. | `strings`: "The key {0} ({1}) with fingerprint {2} is unknown. Do you want to trust this key?", and a separate `unknownGpg` case |
| `RepositoryConfig` has 8 fields (`alias`, `url`, `productDir`, `enabled`, `allowUnsigned`, `gpgFingerprints` and two more). None of them is `gpgkey`. | `strings` |

Consequence: a repo with no `repomd.xml.key` can't be verified during the install unless
its key is already in `/usr/lib/rpm/gnupg/keys/` when the web server starts. A key fetched
once the network is up (for example after the user sets up Wi-Fi in Agama) arrives too
late. Not tested: whether the software page's "Try again" re-imports keys.

## Vendor repos

`curl` on 2026-12-16; keys read with `gpg --show-keys`, signer with `gpg --list-packets` on
`repomd.xml.asc`.

| Repo | `repomd.xml.key` | Signing key | Expires | Packages |
|---|---|---|---|---|
| Brave `https://brave-browser-rpm-release.s3.brave.com/x86_64/` | 404 | `DBF1A116...20038257` (2 newer keys in `brave-core.asc`) | 2032-12-24, 2035-03-15, 2035-07-27 | 3 names |
| Vivaldi `https://repo.vivaldi.com/archive/rpm/x86_64/` | 404 | `8D1FA52A...16BD9233` ("KEY11") | **2027-02-07** | not checked |
| LibreWolf `https://repo.librewolf.net` | 404 | subkey `4DD4BBEC...3D0E1C63` of `662E3CDD...2B12EF16` | never | `librewolf` only (x86_64, aarch64); no Recommends, Supplements or Suggests |

LibreWolf's `librewolf.repo` sets `priority=10`. Its documented commands (`rpm --import
https://repo.librewolf.net/pubkey.gpg`, `zypper ar -ef https://repo.librewolf.net librewolf`)
set no priority and no `gpgkey`. Tumbleweed doesn't package LibreWolf (`tools/tw-pkg search
librewolf`).

`opi` 5.17.0 (Tumbleweed Oss) has plugins for brave, librewolf, vivaldi, chrome and packman
(`tools/tw-pkg files opi`). Its plugins, read from github.com/openSUSE/opi master:
- `brave.py`: URL `.../x86_64/`, `gpgkey=.../brave-core.asc`, name "Brave Browser". It empties
  `/etc/default/brave-browser` "to prevent post install script from messing with our repos".
- `librewolf.py`: URL `https://rpm.librewolf.net`, not `repo.librewolf.net`.
- How it trusts keys: it imports the key from the `gpgkey` URL after asking the user. No
  fingerprint is pinned.

## Agama's pattern selection page

Read from the web UI's source map (`/usr/share/agama/web_ui/index.js.map`,
`src/components/software/patterns-form/Form.tsx`, `src/utils/software.ts`,
`SoftwareIssueActions.tsx`) and from `strings agama-web-server`.

| Feature | Agama behavior |
|---|---|
| Grouping | Under category headings (each pattern's `category`), sorted by `order`, with a search box. Each pattern shows its summary and description. |
| Preselection | In the product file: `user_patterns: - name: X` with `selected: true` (Tumbleweed's product does this for `selinux`) |
| Mandatory patterns and packages | Not listed. The page shows only `user_patterns`. |
| Repos can't be read | The install is blocked. The page offers "Try again" (probes software again) and "Go to network settings". |
| An extra repo that is down | Blocks the install whether or not anything from it is selected (inferred: the repo is loaded with all the others) |

## openSUSE's list of extra repos

Read 2026-12-16 as wikitext through the MediaWiki API, which works where page fetches get 403:
`curl -A curl/8 'https://en.opensuse.org/api.php?action=parse&page=PAGE&prop=wikitext&format=json&formatversion=2&redirects=1'`
for `Additional_package_repositories`, `Package_repositories` and `OpenH264`.

| Repo (Tumbleweed URL) | Wiki says | On Varanus today |
|---|---|---|
| OSS, Non-OSS, Update | Official | Enabled: `openSUSE-repos-Tumbleweed`'s `openSUSE` service (docs/research/installer.md) |
| OpenH264 `http://codecs.opensuse.org/openh264/openSUSE_Tumbleweed` | Cisco-hosted, signed by openSUSE; install `libopenh264-8`, `mozilla-openh264` | Repo enabled by the same service; packages not installed (Recommends off; inferred, not checked) |
| Packman (Essentials, Multimedia, Extra, Games) | Frequent update trouble; add Essentials only | First-boot opt-in (decisions.md "Codecs and NVIDIA") |
| VideoLAN `https://download.videolan.org/SuSE/Tumbleweed/` | Don't mix with Packman | Not used |
| NVIDIA | See SDB:NVIDIA | Opt-in via `varanus-nvidia` |
| Google `https://www.google.com/linuxrepositories/` | Chrome, Earth | Out (Chrome) |
| AMD fglrx | Obsolete, no longer built | Out |
| OBS `games`, `games:tools`, `Emulators:Wine`, `M17N:fonts` | Build Service, "use at your own risk" | Not used |
| OBS `mozilla` | Less relevant now (Tumbleweed is current) | Not used |
| OBS Apache, `Apache:Modules`, `server:php:*`, `server:http`, `server:database`, `science`; ownCloud | Server and science software | Out of scope |
| KDE, GNOME, LXDE, Xfce repos | Semi-official, own wiki pages | Not used |

The wiki's stance: third-party repos aren't supported and are a likely source of update
trouble; for new software it recommends Flatpak or distrobox, and it warns against OBS home
repos. `Package_repositories` adds that Agama's Tumbleweed installs manage repos through
`openSUSE-repos`, whose files in `/etc/zypp/repos.d` must not be edited by hand.
Brave and LibreWolf aren't on the list (`opi` covers them).

User picks (2026-12-16), candidates for `add-app-selection`, each added only when an app from
it is chosen: `games` and `games:tools`, `Emulators:Wine`, `M17N:fonts`, and the OpenH264
packages from the repo already enabled. Not yet checked: which of their packages Tumbleweed
lacks, and the vendor-change risk of the OBS devel repos.

## Task 3.5: Agama VM run (2026-12-16)

Stock Agama ISO (`agama-25+727.31ebf67f3`, `build-out/vm/agama/agama.iso`), Secure Boot on,
`varanus-installer` 0.2.6 (local build) installed over ssh as `tests/installer/agama-vm-test.sh`
does, Brave's published `brave-core.asc` (3 keys in one file) copied to
`/usr/lib/rpm/gnupg/keys/gpg-pubkey-brave-core.asc`, then `systemctl restart agama.service
agama-web-server.service` and the profile unit. Pattern repo: `build-out/patterns` with
`createrepo_c`, served from the host and added with `allowUnsigned`. Run by hand
(scratch helpers, not yet a script); state read from `/api/issues`, `/api/system`,
`/api/proposal`, `agama config show`, the web server's journal and kiosk screenshots
(`build-out/vm/keys-exp/*.png`). Brave "down": `10.0.2.2 brave-browser-rpm-release.s3.brave.com`
in the live system's `/etc/hosts` (connection refused) and Agama's Brave cache removed.

| Question | Result |
|---|---|
| One file holding Brave's 3 keys | All 3 imported at web-server start, into libzypp's trusted keyring and the rpm db of Agama's zypp root (`rpm --root /run/agama/zypp -qa 'gpg-pubkey*'`) |
| Brave's repo with the keys on the ISO | Loads with no question: "Key is trusted: [0686B78420038257…]", 487 solvables. `$basearch` in the URL is expanded to `x86_64` |
| Brave's repo with no key file | Agama asks "The file repomd.xml from brave-browser is digitally signed with the following unknown GnuPG key: 0686B78420038257. Use it anyway?" (default No); `load-profile` waits on it until its unit times out |
| Profile `name` field | Accepted: Agama's state has `name: "Brave Browser"`. But the `.repo` file it writes in its own zypp root has only `enabled`, `autorefresh` and `baseurl` (no `name`, `gpgcheck`, `gpgkey`). The target's file: task 4.1 |
| Pattern from an extra repo | Listed (`/api/system`: `varanus_brave`, category Internet, `preselected: true`). Software page: card "Additional patterns, 1 of 1 selected"; "Change patterns" shows heading "Internet", Brave checked with its description (screenshots `sw1.png`, `sw2.png`) |
| Unchecking Brave | Works: config `patterns: {remove: [varanus_brave]}`, page "None selected" (`sw4.png`) |
| Required space shown | 5.87 GiB with or without Brave (about 4 MB apart). Inferred: Brave's repo has no disk-usage data (Tumbleweed's `susedata` has it), so only Brave's Tumbleweed dependencies are counted; about 480 MB low |
| Brave's server down, Brave unchecked | **Install blocked**: issue "Could not read the repositories … [brave-browser] Failed to retrieve new repository metadata", Install button off, and the software page hides the pattern list ("Software selection is not available") with "Try again" (`blocked1.png`, `blocked2.png`) |
| "Try again" after the server is back | Recovers: no issues, the unchecked choice is kept (`retry1.png`); no key import during it |
| "Try again" imports a key file added after start | Not tested: the pending unknown-key question blocked the run, and after the redesign below Agama loads no vendor repo, so it no longer matters |
| Desktops card | Agama 25's software page also shows "Desktops: No desktops available" for our product |

Outcome (user, 2026-12-16): because an unreadable extra repo blocks every install, Brave's
repo leaves the image profile. The Brave pattern becomes a marker with no Requires, and the
post script adds Brave's repo with the keys from the ISO and installs `brave-browser` after
the install; if that fails, Varanus installs without Brave and the user is told
(openspec/changes/archive/2026-12-17-add-brave/design.md D1, D3, D10).

## Heroic (2026-12-26)

openspec/changes/archive/2026-12-27-add-heroic (decisions.md "Heroic"). `tools/tw-pkg plan heroic-games-launcher`
after `tools/tw --rebuild` (tools image of 2026-12-26): exit 0, `heroic-games-launcher`
2.22.4-1.3 from `openSUSE-Tumbleweed-Oss`, installed size 599.7 MiB. In the bare container
(Requires only) it pulls 240 packages, among them `heroic-gogdl` 1.4.1, `heroic-epic-integration`
0.4, `legendary` 0.21.1, `comet` 0.4.1, `wine-staging` 12.0~rc3, `winetricks` and Mesa; on a
Varanus install `wine-staging` and Mesa are there already (`varanus-gaming` requires them). On 2026-12-05 the same
version could not be installed (it needed `libwoff2dec.so.1.0.2`).

Release test step 5a with a lock (2026-12-26, `tests/release/pattern-lock-test.sh`: 5 pass,
0 fail; zypper 1.14.103, Heroic 2.22.4-1.3; pattern package from a local plaindir repo):
`zypper -n in --dry-run --no-recommends -t pattern varanus_heroic` exits 0 (314 new packages
in a bare container) and, with `zypper al heroic-games-launcher`, exits 4 with "the to be
installed patterns-varanus-heroic-0.2.0-0.noarch requires 'heroic-games-launcher', but this
requirement cannot be provided" and "Solution 2: remove lock". Step 5a's NOTE now quotes those
`- ` lines (its first grep caught only "Problem: 1: Detailed information:"). `zypper rl` leaves
no lock.

Task 4.1, first run (2026-12-26, `MIRROR=1 LOCAL_RPMS="build-out/patterns build-out/installer"
HEROIC=off tests/installer/agama-vm-test.sh`, stock ISO `agama-25+727.31ebf67f3`, Secure Boot
on; log `build-out/vm/agama-test-heroic-off.out`): 188 pass, 7 fail. Heroic checks all pass:
`/api/system` lists `varanus_heroic` with category `Gaming`, `preselected: false`, order 1100,
summary "Heroic Games Launcher"; the config has no `varanus_heroic`; `heroic-games-launcher` not
installed. The overview shows "Software: Using 1 additional pattern" (Brave). The 7 fails all
come from Tumbleweed's mirrors, not from Heroic: the new snapshot's `repomd.xml` (revision
1798185212) names an `appdata-icons.tar.gz` that `downloadcontent.opensuse.org` has but
MirrorCache's pick `mirror.siena.edu` (and `ftp.fau.de`) did not yet, so `repo-oss` failed to
refresh in the post script and on the installed system. With `repo-oss` skipped, Brave
1.101.68 (now `Requires: liberation-fonts`, which no Varanus package pulls in) could not be
installed: the post script kept the repo and keys and showed the notice, as designed (add-brave
D10); `kf6-baloo-tools` and the zypp snapshot check failed the same way.
The kiosk Firefox hides its URL bar: Ctrl+L and a typed URL do nothing, so the pattern-list
screenshot showed the overview. Fixed: Firefox's remote command (`firefox --profile <the
running one's> --new-tab URL`, with the running process's environment from
`/proc/<pid>/environ`) opens `http://localhost/#/software/patterns/select` in a new tab (seen in
the session store during this run's install); the test now does that.

Task 4.2, first run (2026-12-26, `MIRROR=1 LOCAL_RPMS="build-out/patterns build-out/installer"
HEROIC=on SECUREBOOT=0 TW_MIRROR=https://ftp.fau.de/opensuse tests/installer/agama-vm-test.sh`,
stock ISO; log `build-out/vm/agama-run-nosb-heroic`): 152 pass, 7 fail, the same 7 as 4.1's
first run. Every Heroic check passes: `/api/system` as in 4.1, Heroic checked in the config,
`heroic-games-launcher` 2.22.4-1.3 installed, not in AutoInstalled, not unneeded, and it starts
in Plasma. The pattern-list screenshot, now taken in a new Firefox tab, shows "Gaming 1 of 1
selected" with Heroic checked, under "Internet" with Brave: the fix works in a full run. The 7
fails again come from `repo-oss`: `download.opensuse.org`'s `repomd.xml` still named the
1798185212 snapshot while the mirrors had moved on to 1798257385. `TW_MIRROR` does not help
there: it rewrites only the installer's product repos, while the target's Tumbleweed repos are
the `openSUSE` service's `openSUSE:*` aliases on `cdn.opensuse.org`. By the end of the run
`download.opensuse.org` served 1798257385, with every repodata file reachable.

Second runs, the same evening (`MIRROR=1 LOCAL_RPMS="build-out/patterns build-out/installer"`,
stock ISO, no `TW_MIRROR`): task 4.1 (`HEROIC=off`, Secure Boot on, `build-out/vm/agama-run`):
224 pass, 0 fail, Brave installed. Task 4.2 (`HEROIC=on SECUREBOOT=0`,
`build-out/vm/agama-run-nosb-heroic`): 171 pass, 1 fail, Brave and Heroic installed, Heroic
starts. The fail: `fc-match sans-serif` gives Roboto (`/usr/share/fonts/truetype/Roboto-Regular.ttf`),
not Noto Sans. `google-roboto-fonts` 2.138 is required by `nodejs-electron` 37.10.2, which Heroic
needs. The cause (found later the same day, docs/research/fonts.md "Roboto and the default
sans-serif"): `fonts-config`'s `60-family-prefer.conf` lists Roboto first for `sans-serif`.
Fixed by `varanus-settings` 0.9.0 (add-heroic design.md D4).

Third run of task 4.2, the same night (`MIRROR=1 LOCAL_RPMS="build-out/patterns build-out/installer
build-out/settings" HEROIC=on SECUREBOOT=0`, stock ISO; log
`build-out/vm/agama-vm-test-4.2-nosb-heroic3.log`, files in `build-out/vm/agama-run-nosb-heroic`):
173 pass, 0 fail. `/api/system` lists `varanus_heroic` (Gaming, not preselected, order 1100);
the post script marks `heroic-games-launcher` 2.22.4-1.3 user-installed; it is not in
AutoInstalled or unneeded; `sans-serif` is Noto Sans (rgba none, hintstyle slight) with Roboto
installed; Heroic starts. Screenshots checked by eye: the pattern list (Internet: Brave, Gaming:
Heroic, both checked), Heroic's window (its 2.22.4 release notes), Brave's page of 26 scripts
with no boxes.

Task 3.1's host run, 2026-12-27 after the push (5e02124), with the packages built in `:Core`
(`patterns-varanus` 0.2.0-1.1, `varanus-installer` 0.3.1-1.1, `varanus-settings` 0.9.0-1.1):
`CANDIDATE="<obs>/Core/x86_64_v3/ <obs>/Gaming/x86_64_v3/ <obs>/Kernel/x86_64_v3/"
tests/release/ci-vm-test.sh` (log `build-out/vm/ci-release-heroic-3.1.out`): 48 pass, 0 fail,
40 min. Step 5a: `PASS user pattern varanus_heroic can be installed (dry run: 22 new packages to
install.)`. NOTEs as before: the cloud image's default target, and no `xone-kmp-cachyos` build
for 7.4.0-1-cachyos. The forced failure was checked apart (`tests/release/pattern-lock-test.sh`,
above).

## Vendor install retry (2026-12-26)

openspec/changes/archive/2026-12-27-retry-vendor-install task 1.1 (design.md D1 a, c): what zypper does when a
repo's `repomd.xml` names a file its mirror lacks. zypper 1.14.103, libzypp 17.38.19
(`opensuse/tumbleweed` image of 2026-12-26). Run from the repo root (about 2 minutes; two runs
gave the same result lines):
`docker run --rm -v "$PWD/tests/installer:/t:ro" opensuse/tumbleweed bash /t/vendor-fallback-exp.sh`

Setup: `download.opensuse.org` is mapped to 127.0.0.1, where
`tests/installer/vendor-fallback-mirror.py` plays MirrorCache: it serves `repomd.xml`, answers
`?mirrorlist`, and 302s every other file to one mirror. Snapshot snap1 holds `fake-a`; snap2 adds
`fake-b` and an `appdata-icons` file, which the lagging mirror (8001) lacks; mirror 8002 is
complete. Each case is `zypper -n install --no-recommends <pkg>` with autorefresh on, as post
step 6a runs it.

| Case | Cache | Mirror list | Result |
|---|---|---|---|
| A | none | complete | exit 0, installed |
| B | none | lagging | exit 104: "Repository 'fake' is invalid", "Skipping repository 'fake' because of the above error", package not found |
| C1 | snap1, refreshed seconds before | lagging | exit 0, `fake-a` installed: no refresh at all (`repo.refresh.delay`, 10 min) |
| C2 | snap1, `repo.refresh.delay = 0` | lagging | exit 104, as B: the old cache is not used, though `solv` stays on disk |
| C3 | as C2, `fake-b` (snap2 only) | lagging | exit 104 |
| C4 | as C2, `--no-refresh` | lagging | exit 0, `fake-a` installed from the snap1 cache |
| D1 | none, 302 to lagging | lagging, complete | exit 0: 404 on 8001, then the file from 8002 in the same run |
| D2 | after D1 | lagging, complete | exit 0, no repodata fetched (repomd.xml unchanged) |
| E | none, 302 to complete | lagging, complete | exit 0, again 8001 first: libzypp follows the mirror list's order, not MirrorCache's 302 |

- (a) A failed refresh drops the repo for that run: zypper does not fall back to the metadata
  it already has (C2). `zypper --no-refresh` does use it (C4), so a retry with `--no-refresh`
  helps exactly when the target holds Tumbleweed metadata from before (D1 b, task 1.2).
- (c) Within one run libzypp already moves a failed metadata file to the next mirror of the
  list (D1). A second run against the same list does nothing new; it helps only once a listed
  mirror has the file (or MirrorCache's list changes).
- Exit codes: a skipped repo with the package missing is 104; Brave's case on 2026-12-26 was 4
  (Brave found in its own repo, `liberation-fonts` missing). The post script judges by `rpm -q`
  either way.

Live, the same day (`docker run --rm opensuse/tumbleweed`, `zypper -n ref repo-oss`, cache
cleared): `download.opensuse.org`'s `repomd.xml` still had revision 1798185212 while
`mirror.siena.edu` and `ftp.fau.de` had moved on to 1798257385, so the old snapshot's files were
gone from them (siena: 16 of 20 repodata files 404). The refresh still worked (exit 0):
`appdata-icons` failed on siena, clarkson and wpi and came from
`opensuse-mirror-gce-us.susecloud.net`, the fourth in MirrorCache's list. Inferred, not
verified: in task 4.1's first run no mirror in the list had the file yet, so the in-run
fallback had nowhere to go.

From the first 4.2 run's kept disk (booted with `-snapshot`, read over ssh), 2026-12-26:
- The target's `/var/log/zypper.log` has four zypper runs from the install: `addservice` and
  `refresh-services` for the `openSUSE` and `varanus` services, and no file downloads. The post
  script's `zypper --root /mnt` logs to the live system, not here. Inferred, to be checked by task
  1.2's `test-mirror.log` listing: before step 6a the `openSUSE:*` aliases hold no metadata, so
  `--no-refresh` (C4) would have nothing to use.
- MirrorCache's list for `openSUSE:repo-oss` (`raw/openSUSE:repo-oss/mirrorlist`) held
  `mirror.siena.edu`, `mirrors.acm.wpi.edu`, `mirror.clarkson.edu`, `nnenix.mm.fcix.net`, each
  twice; the installed system tried those four and `cdn.opensuse.org`, all without the file. The
  container probe the same day got a list with `opensuse-mirror-gce-us.susecloud.net`, so the
  list varies between requests.
- libzypp keeps a mirror list for `repo.refresh.delay` minutes (default 10): `needRefresh` is
  the cache file's mtime against `repo_refresh_delay() * 60` (libzypp master,
  `zypp/zypp/repo/RepoMirrorList.cc`; not checked against 17.38.19). On the installed system
  the list was reused 27 times between 21:01 and 21:10 ("Mirror cachefile cookie valid and cache
  is not too old"). So design.md D2's retries, 60 s apart, ask the same mirrors again unless the
  retry removes `raw/<alias>/mirrorlist` first or waits out the delay.

Task 1.2 (task 4.1's second run, 2026-12-26, `build-out/vm/agama-run/test-mirror.log`, written by
the `test-mirror` post script just before varanus-post): the target's zypp cache holds `raw` and
`solv` only for `mirror-varanus-release`, `varanus-local` (both written 19 s earlier) and
`@System`. The enabled `openSUSE:repo-oss`, `repo-non-oss`, `repo-openh264` and
`update-tumbleweed` have no cache, so `--no-refresh` has nothing to fall back to (design.md D3).

### Mirror list after a failed refresh (2026-12-27)

Task 3.1. Repro: `docker run --rm -v "$PWD/tests/installer:/t:ro" opensuse/tumbleweed bash
/t/mirrorlist-cache-exp.sh` (zypper 1.14.103, libzypp 17.38.19). A repo with no cache, behind
the fake MirrorCache with a lagging mirror; three failing `zypper install` runs, with post step
6a's `raw/*/mirrorlist*` removal before each.

| Run | Removed before | `raw/repo-oss` after | `?mirrorlist` requests |
|---|---|---|---|
| 1 | 0 | no mirror list (empty folder) | 1 |
| 2 | 0 | `mirrorlist`, `mirrorlist.cookie` | 1 |
| 3 | 2 | `mirrorlist`, `mirrorlist.cookie` | 1 |

- The first failed refresh of a repo with no cache keeps no list: libzypp fetched it into a
  temporary raw folder, which it drops on failure. Later refreshes write it into
  `raw/<alias>/`, which now exists, and it stays there after a failure.
- So step 6a's removal finds a list only before try 3, and every try asks MirrorCache for a
  fresh list. That is what design.md D2 wants.
- With a cache from an earlier good refresh, the list stays after the first failure too, and
  a retry without the removal makes no `?mirrorlist` request (seen once, in a variant of the
  script that kept the image's own `repo-oss` cache and removed nothing; not in the committed
  script).
- `vendor-post-test.sh` `twfail-unreachable` checks this through the post script: 3
  `?mirrorlist` requests, and a removal just before try 3.

### Task 4.1: Agama VM runs (2026-12-27)

Repro (stock Agama ISO, Secure Boot on; the second run adds `BRAVE=unreachable`):
`TW_MIRROR=https://ftp.fau.de/opensuse MIRROR=1 LOCAL_RPMS="build-out/installer build-out/patterns" tests/installer/agama-vm-test.sh`,
with `varanus-installer` 0.3.2 and `patterns-varanus` 0.2.1 from local builds and `:Release`
mirrored the same day. Logs: `build-out/vm/agama-vm-test-rvi-4.1-sb.log`,
`build-out/vm/agama-vm-test-rvi-4.1-unreachable.log`.

| Run | Brave | Tries | Mirror list files removed | Notice | Result |
|---|---|---|---|---|---|
| Brave on | installed (`brave-keyring`, `brave-browser` only) | 1 | none | none | 226 pass, 0 fail |
| `BRAVE=unreachable` | not installed, repo and keys kept | 3 (zypper exit 104 each) | 0 before try 2, 6 before try 3 | Brave's, after the MOK notice | 230 pass, 0 fail |

- Brave's install fetched only Brave's two packages: its Tumbleweed dependencies came with the
  system through `patterns-varanus-brave` 0.2.1 (design.md D3). Step 6c listed it as a vendor
  marker and left those dependencies auto-installed.
- The removals match the container result above: the first failed refresh keeps no list.
- A first attempt without `TW_MIRROR` failed before the install, as in release-package.md:
  `download.opensuse.org` listed snapshot 1798257385, its MirrorCache redirect
  (`mirror.umd.edu`) lacked its `appdata.xml.gz`, Agama's refresh of `agama-0` failed and it
  reported "Failed to find the product Varanus". `ftp.fau.de` had the snapshot,
  `ftp.gwdg.de` had already moved on to 1798345207.
