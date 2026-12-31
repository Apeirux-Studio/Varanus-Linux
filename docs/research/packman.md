# Packman Essentials and NVIDIA's repo for the first-boot helper (2026-12-22)

Question: how should the first-boot helper (decisions.md "Codecs and NVIDIA") move a Varanus
system's codecs to Packman Essentials, what comes along, and do they stay on Packman? And
where should NVIDIA's repo and keys come from?

Run: `docker run --rm -v "$PWD/tests/packman:/t:ro" opensuse/tumbleweed bash /t/test.sh`
(snapshot of 2026-12-22, libzypp 17.38.19). Key renewal ("Key renewal" below):
`docker run --rm -v "$PWD/tests/packman:/t:ro" opensuse/tumbleweed bash /t/key-update.sh`
(2026-12-22, libzypp 17.38.19, zypper 1.14.103, rpm 4.20.1).

## Setup

- `solver.onlyRequires = true` (Varanus' setting).
- Installed from Tumbleweed: the 23 packages of a Varanus KDE install (ISO Build6.1 install
  journal, `build-out/vm/varanus-iso/6.1/install-sb/installer-journal.log`) that Packman
  Essentials also has: `libavcodec62` `libavfilter11` `libavformat62` `libavutil60`
  `libswresample6` `libswscale9` (each also `-32bit`), `libfdk-aac2` (+`-32bit`), `libheif1`,
  `libheif-dav1d`, `libheif-ffmpeg`, `libvlc5`, `libvlccore9`, `vlc`, `vlc-noX`,
  `vlc-plugins-desktop`, `vlc-qt`. Plus `python313-docutils`, a non-codec package Essentials
  also carries (as it does `python313-Cython`, `r8168`, `b43legacy-firmware`).
- Packman Essentials `https://ftp.fau.de/packman/suse/openSUSE_Tumbleweed/Essentials/` at
  priority 90, its key imported only after its fingerprint matched the pin.

## Results

| Case | Vendor changes | New packages | Notes |
|---|---|---|---|
| a: `zypper dup` | none | none from Packman | Tumbleweed's dup keeps vendors by default |
| a2: `zypper dup --allow-vendor-change` | all 24 (bystander too) | 33 | |
| b: `zypper dup --from packman --allow-vendor-change` (what `opi codecs` runs) | all 24 (bystander too) | 32 | |
| c: `zypper in --from packman <the 23>` | exactly the 23 | 32 | bystander stays Tumbleweed's |
| d: `zypper in ffmpeg-8` / `--from packman ffmpeg-8` | — | — | **fails**: Packman's `ffmpeg-8` requires `libswscale9 = 8.1.3-1699.10.pm.47`; vendor stickiness won't switch the installed Tumbleweed lib |
| e: `zypper dup` after the switch (b done for real) | none | — | all 24 stay Packman's |
| f: `zypper dup --allow-vendor-change` after | none | — | stay |
| g: `zypper up` after | none | — | stay |
| h, i: as e and f with Packman at priority 99 | none | — | stay |

The 32 new packages in b and c: the encoders Packman's ffmpeg links (`libx264-165`,
`libx265-215`, `libvvenc1_14`, `libSvtAv1Enc3`, 64- and 32-bit), `libnuma1`,
`libcpuinfo-suse0`, and a 32-bit chain from Packman's `libavformat62-32bit` (samba client
libs, `libldap2`, `libsasl2-3`, `libsystemd0`, `systemd-32bit`, `pam-32bit`, ...).

Keys:

| Repo | Signing key | Expires | Checked against |
|---|---|---|---|
| Packman (all of `openSUSE_Tumbleweed/`, Essentials too) | `F887 5B88 0D51 8B6B 8C53 0D13 45A1 D067 1ABD 1AFB`, rsa4096 2006 | **2027-03-31** | FAU and GWDG mirrors give the same key; repomd.xml signature good. Packman's `rpmkey-packman` is in Essentials |
| NVIDIA `https://download.nvidia.com/opensuse/tumbleweed` | `2FB0 3195 DECD 4949 2BD1 C17A B1D0 D788 DB27 FD5A`, rsa4096 2022 | never | openSUSE wiki SDB:NVIDIA_drivers gives the same fingerprint; repomd.xml signature good |

The key files in `firstboot/vendor-repos/{packman,nvidia}/keys/` are each repo's
`repodata/repomd.xml.key`, fetched 2026-12-22 (Packman from FAU Essentials; GWDG's copy is
byte for byte the same) and matched against the fingerprints above. Packman's copy has a
self-signature of 2026-12-21, still with the 2027-03-31 expiry. `tools/vendor-keys-check`
watches both (add-first-boot-helper task 2.2; `tests/installer/vendor-keys-test.sh` 13 pass,
2026-12-22). With the 2010 copy from `rpmkey-packman` as the shipped file, the check fails
with "expired 2010-09-21 ...; the vendor's copy expires 2027-03-31: refresh the key file".
On GitHub (task 2.3): `vendor-keys.yml` run 51400772246, started by hand 2026-12-23 on
b367c7c, passed: `ok brave-browser`, `ok nvidia` (repomd.xml signed by `2FB0...D788DB27FD5A`),
`ok packman` (signed by `F887...D0671ABD1AFB`); no issue opened.

## Design D3's steps

Run: `docker run --rm -v "$PWD/tests/packman:/t:ro" opensuse/tumbleweed bash /t/test.sh <MODE>`
with MODE `d3`, `other-alias` and `same-alias` (2026-12-22). Same setup as above (the 23
packages plus `python313-docutils`, key checked against the pin). Then design
add-first-boot-helper D3: add `packman` (Essentials, priority 90) unless the alias exists,
refresh, take the installed packages matching the `codecs` globs that alias `packman` has, run
one `zypper -n in --from packman <them> gstreamer-plugins-bad-codecs
gstreamer-plugins-ugly-codecs`, then `zypper -n in mozilla-openh264 'libgstopenh264.so()(64bit)'`.

| Mode | Before D3 | Step 3 list | Vendor changes | Afterwards |
|---|---|---|---|---|
| `d3` | nothing | the 23 | exactly the 23 | docutils Tumbleweed's |
| `other-alias` | full Packman (GWDG) as `packman-gwdg`, priority 90 | the 23 | exactly the 23 | same |
| `same-alias` | full Packman (GWDG) as `packman`, priority 90 (kept) | the 23 | exactly the 23 | same |

In every mode:

- 131 new packages, because the container has no GStreamer: GStreamer and its plugins from
  Tumbleweed, the 32-bit chain from case c, and from Packman 11 packages beyond the 23:
  `gstreamer-plugins-bad-codecs` and `-ugly-codecs` (`1.28.10-1699.1.pm.1`), `libx264-165`,
  `libx265-215`, `libvvenc1_14` (each also `-32bit`), `libSvtAv1Enc3`, `libde265-0`, `libfaac0`.
  A Varanus KDE install already has GStreamer, so it gets fewer new packages there (not measured).
- `mozilla-openh264` `2.6.0` came from `repo-openh264` (vendor openSUSE). `libgstopenh264.so`
  is in Tumbleweed's `gstreamer-plugins-bad`, already pulled in by the codecs plugins.
- Step 4 run again: nothing to do.
- `zypper dup` and `zypper up` afterwards: no vendor change (only the image's own updates,
  14 upgrades and `libcurl-mini4` to `libcurl4`).
- A second Packman repo under another alias caused no problem. Neither did an existing
  `packman` alias pointing at full Packman: `--from packman` then takes the codec builds from it.

### Tumbleweed ships a newer build first (MODE `newer-tw`)

Run: `docker run --rm -v "$PWD/tests/packman:/t:ro" opensuse/tumbleweed bash /t/test.sh newer-tw`
(2026-12-23, snapshot 20261222; log `build-out/packman/newer-tw.out`). No real Tumbleweed
FFmpeg update has come since the switch was designed (Tumbleweed, Packman and multimedia:libs
all on 8.1.3 on 2026-12-23), so the test makes one: before the switch, the 14 installed
Tumbleweed builds of FFmpeg's libraries and fdk-aac (each also `-32bit`) are repackaged with
`rpmrebuild`, version raised by one (8.1.3-5.1 to 8.1.4-5.1, fdk-aac 2.0.3 to 2.0.4) in
`Version:` and the versioned Provides/Requires, vendor `openSUSE` kept, into an unsigned local
repo `tw-newer` at priority 99 (Tumbleweed's). Then D3 as in mode `d3`.

| Step | Result |
|---|---|
| Control, before the switch: `zypper up -D` | upgrades all 14 to the repackaged builds: the solver sees them and prefers them |
| D3 switch | the 23 switched, as in mode `d3` |
| `zypper dup -D`, `zypper up -D` after | none of the 14, no vendor change |
| `zypper dup -D --allow-vendor-change` after | none of the 14; only `python313-docutils` moves (to Packman, priority 90) |
| Real `zypper up`, then `zypper dup` | all 14 still Packman's 8.1.3 builds (`1699.12.pm.1`, 32-bit `1699.10.pm.47`, fdk-aac `1699.2.pm.5`) |

So the switched packages hold against a newer Tumbleweed build (vendor stickiness) until
Packman ships its own. Test details: `rpmrebuild` needs `LC_ALL=C.UTF-8` (in the C locale
rpmbuild rejects the changelog's non-ASCII names), and the doc lines are dropped from the
spec because the image installs no docs.

### Tumbleweed moves a library before Packman rebuilds

On 2026-12-28, the codecs button failed on the user's machine with exit 5 (`EXIT_SOLVER`).
zypper's problem was that Packman's `libavcodec62` `8.1.3-1699.12.pm.6` needed
`libcodec2.so.1.2`, which Tumbleweed no longer had. This was seen on that machine only; no
log was kept in the repo.

Run again on 2026-12-30: `docker run --rm --security-opt label=disable -v
"$PWD/tests/packman:/t:ro" opensuse/tumbleweed bash /t/test.sh d3`. The container was
Tumbleweed 20261228 with Packman from FAU.

| Check | Result |
|---|---|
| Tumbleweed's codec2 | `libcodec2-1_3` `1.3.0-1.1` only, no `libcodec2-1_2` |
| Packman's `libavcodec62` | `8.1.3-1699.12.pm.7`, requires `libcodec2.so.1.3()(64bit)` |
| D3 switch | the 23 switched, 131 new, none removed, as in mode `d3` above |
| Step 4 again, `zypper dup`, `zypper up` | no vendor change |

So when Tumbleweed bumps a library's soname, Packman's builds fail to install until Packman
rebuilds them. That took at most two days here (`pm.6` failed 2026-12-28, `pm.7` worked
2026-12-30); the exact gap wasn't measured. The helper reported it as a plain
"zypper found a dependency problem", with nothing about the cause or that waiting fixes it.

What zypper prints in that case, made on purpose (2026-12-30, MODE `lag`: `bash
/t/test.sh lag` in the same `docker run`). After the 23 are installed and Packman is added,
`repo-oss` is disabled, so Tumbleweed's GStreamer and other libraries that Packman's builds
need are gone. Then D3 step 4 runs for real with `LC_ALL=C.UTF-8`, as the root helper runs it.

| Check | Result |
|---|---|
| Exit code of `zypper -n install --from packman ...` | 4 |
| Problem lines | `Problem: 1: nothing provides 'libgstreamer-1.0.so.0()(64bit)' needed by the to be installed gstreamer-plugins-ugly-codecs-1.28.10-1699.1.pm.1.x86_64`, and so on, numbered |
| A 32-bit library | `nothing provides 'libsmbclient.so.0' needed by ... libavformat62-32bit-...pm.7.x86_64`: no `()(64bit)` suffix |
| Vendors afterwards | all 24 still openSUSE: nothing was installed |

So a missing library shows as `nothing provides 'lib<name>.so.<n>[()(64bit)]'` after
`Problem: <n>: `, and `zypper -n` changes nothing when the solver stops.

## rpmkey-packman

Read on 2026-12-22 from the FAU mirror's Essentials `noarch/` (both builds there,
`1.0.0-1699.7.pm.11` and `.pm.53`), unpacked in a Tumbleweed container:

- The two payloads are identical and built 2015-01-08; Packman only re-signs the package
  (signatures of 2025-03-17 and 2026-08-27).
- Files: `/usr/lib/rpm/gnupg/packman.gpg` and three `.asc` files, an empty
  `/usr/lib/rpm/gnupg/pubring.gpg`, and `/etc/yum.repos.d/packman.repo` (a yum file, with
  broken `file://Sr/lib/...` key paths; zypper doesn't read `yum.repos.d`).
- Keys it carries: `F887…1AFB` with its 2006 self-signature, **expired 2010-09-21**;
  `945C…DC43` (rsa2048 2014, expired 2017-05-05); `2A6B…5806` (dsa1024 2007).
- `%post` copies the keys from `packman.gpg` into the gpg keyring
  `/usr/lib/rpm/gnupg/pubring.gpg` and into root's `~/.gnupg/pubring.gpg` (copying over it
  when root has none). It never runs `rpm --import`, so the rpm database (what zypper and rpm
  trust) is untouched.
- Requires `gpg`, `mktemp`, `fileutils`, `sh-utils` (all provided on Tumbleweed; `gpg` by `gpg2`).

So `rpmkey-packman` doesn't keep Packman's key current, and installing it adds nothing useful.

## Key renewal

`tests/packman/key-update.sh` signs local repos with test keys and extends a key's expiry with
a new self-signature (same fingerprint), as Packman does with `F887…1AFB`:

| Case | Refresh | Exit | Trusted copy in the rpm database |
|---|---|---|---|
| 1: trusted key valid, repo publishes the extended key | `zypper -n ref -f` | 0 | updated to the new expiry |
| 2a: trusted key already expired, nothing new published | `zypper -n ref -f` | 0 | unchanged; warning "The gpg key signing file 'repomd.xml' has expired", refresh goes on |
| 2b: then the repo publishes the extended key | `zypper -n ref -f` | 0 | updated to the new expiry |
| 3: as 1, metadata changed (new revision) | plain `zypper -n ref` (what autorefresh does) | 0 | updated to the new expiry |

zypper reads `repodata/repomd.xml.key` on every refresh that downloads metadata and replaces
the trusted copy when it is the same key with newer self-signatures. No key question, no
`--gpg-auto-import-keys`. Not tested: whether rpm accepts package signatures made by a key
after that key expired (Packman's packages are signed while it is valid).

## Tumbleweed's NVIDIA repo package

`openSUSE-repos-Tumbleweed-NVIDIA` (20260423.1a6a0f3-2.3, Oss, from `openSUSE-repos`):
installs a local zypp service `NVIDIA` whose repoindex has one repo, alias `repo-non-free`,
`https://download.nvidia.com/opensuse/tumbleweed`, enabled, autorefresh, **no `gpgkey`**.
Its posttrans runs `zypper addservice` and `refresh-services`, and moves a user's
`/etc/zypp/repos.d/NVIDIA.repo` (the wiki's name) to `.rpmsave`. Requires
`openSUSE-repos-Tumbleweed`. `Supplements: namespace:modalias(pci:v000010DEd*sv*sd*bc03sc*i*)`
(any NVIDIA display controller). `openSUSE-build-key` ships no NVIDIA or Packman key.

## NVIDIA's license

NVIDIA's `repodata/susedata.xml.gz` (280 KB, 19 MB unpacked, 2026-12-13) gives one EULA, "License
For Customer Use of NVIDIA Software" (5,725 characters), to its G04 to G07 driver packages,
`nvidia-video-G07`, `nvidia-gl-G07`, `nvidia-compute-G07`, `nvidia-compute-utils-G07`,
`nvidia-common-G07` and `nvidia-open-driver-G07-signed-kmp-meta` among them. `zypper -n in
varanus-nvidia` answers "no" to "Do you agree with the terms of the license?" and aborts
(exit 4) unless `--auto-agree-with-licenses` is given; it doesn't print the text in
non-interactive mode. Seen in `tests/varanus-firstboot/root-test.sh`'s first run, 2026-12-22.
Decision: decisions.md "NVIDIA's license".

Where the window reads it (checked 2026-12-22): `repodata/repomd.xml.asc` is a good signature
by the pinned NVIDIA key `2FB0…FD5A`, and `repomd.xml` gives susedata's sha256. All 3,256
packages in `susedata.xml.gz` (74 names) carry the same EULA text, so the window takes the first
package whose name contains `-G07` (`nvidia-open-driver-G07-signed-kmp-meta` doesn't end in
`-G07`). `vf.nvidia_license()` returns 5,723 characters (leading blank lines and trailing
whitespace stripped).

## Root helper

Facts the root helper (`firstboot/root`) is built on, 2026-12-22, rpm 4.20.1, in throwaway
`opensuse/tumbleweed` containers:

- `zypper -n refresh packman` with Packman's key not trusted: the key question is answered
  "reject", "Signature verification failed for repomd.xml", exit 4.
- Then `zypper -n install --from packman libfdk-aac2` doesn't fail: Packman is skipped and
  **Tumbleweed's** `libfdk-aac2` is installed, exit 106. So the helper stops when the Packman
  refresh exits non-zero, and checks each package's vendor afterwards.
- An unresolvable host: "Download (curl) error for '<url>' ... Could not resolve host", exit 4.
- `rpm --import` of a key rpm already has: exit 0, no second `gpg-pubkey` entry. rpm refuses
  the 2010 copy from `rpmkey-packman` ("Unknown critical packet in signature"). The helper
  imports only when `gpg-pubkey-<short id>` is missing, so it never puts its shipped copy over
  one a refresh has extended.
- A bind mount over `/sys/bus/pci/devices` in `docker run` shows an empty directory, so the
  test gives the helper its sample sysfs tree through `VARANUS_FIRSTBOOT_SYSFS`.
- All five mirrors of opi's list (FAU, Aachen, GWDG, Karneval, Aliyun) serve Essentials with
  the pinned key's `repomd.xml.key`.
- Packman's own mirror list (`http://packman.links2linux.de/mirrors`, read 2026-12-30; the
  site's HTTPS fails with "unsupported protocol" in curl) has the same five and no others:
  three in Germany, one in the Czech Republic, one in China. None is in North America, so the
  helper has none to add for a user there.
- No unlisted North American mirror carries it either (2026-12-31): a HEAD request for
  `<base>/suse/openSUSE_Tumbleweed/Essentials/repodata/repomd.xml` gave 404 on Princeton, MIT,
  Waterloo CSC, UMD, kernel.org, OCF Berkeley, OSUOSL, Leaseweb US, Rackspace, XMission and FCIX
  (each with `/packman` or `/pub/packman` as base). A web search found none.

## NVIDIA GPU detection

Run: `docker run --rm -v "$PWD/tests/packman:/t:ro" opensuse/tumbleweed bash /t/nvidia-gpus.sh`
(2026-12-22). It reads `supported-gpus.json` from the newest `nvidia-common-G07` in NVIDIA's
repo (`620.85.02-16.1`; the file is in `nvidia-common-G07`, not `nvidia-video-G07`).
In that file a chip this driver branch supports has no `legacybranch`; older chips name the
last branch that supports them.

| Check | Result |
|---|---|
| Entries / current-branch entries | 2332 / 843 (299 device IDs) |
| Current-branch ID range | `0x1E02` (TITAN RTX, Turing) to `0x31C3` (GB300) |
| Current-branch IDs below `0x1e00` | none |
| Legacy IDs at or above `0x1e00` | none |
| Current-branch entries without `kernelopen` | none |
| Legacy entries with `kernelopen` | 305, all `580.xx`, `0x1340` to `0x1DF6` (Maxwell to Volta) |
| Newest legacy chip | `0x1DF6` Tesla V100S (`580.xx`) |

So "device ID `>= 0x1e00`" matches the file exactly. `kernelopen` alone doesn't tell support:
the 580 legacy entries carry it too. The rule holds for as long as G07 keeps Turing. When a
later branch drops a generation, its chips get a `legacybranch` and the threshold moves;
rerunning the script shows it.

## PySide6 on a KDE install

Run: `docker run --rm -v "$PWD/tests/varanus-firstboot:/t:ro" opensuse/tumbleweed bash /t/pyside6-plan.sh`
(2026-12-22). Base: `varanus-desktop-kde-0.4.0-3.1` from `:Core` with Requires only, 1544
packages. Sizes are the repo's "Installed Size" of the new packages.

| Install on top | New packages | Installed | Brings |
|---|---|---|---|
| `python313-pyside6` 6.12.0 | 31 | 187.1 MiB | itself 64.4 MiB; `libclang-cpp23` 79.3 MiB and `libclang13` (for `python313-shiboken6`); 24 Qt 6 modules (3D, Charts, DataVisualization, Pdf, Designer, Bluetooth, Nfc, Sensors, ...); `libassimp6`; `iio-sensor-proxy` (through `qt6-sensors`); `libpcsclite1` |
| `python313-PyQt6` 6.12.1 | 14 | 36.7 MiB | 10 Qt 6 modules (Bluetooth, Designer, Help, Nfc, RemoteObjects, Sensors, SerialPort, StateMachine, WebSockets), `python313-PyQt6-sip`, `iio-sensor-proxy`, `libpcsclite1`; 3D, Charts, Pdf, WebEngine and others are separate `python313-PyQt6-*` packages |
| `libQt6Widgets6` (what a C++ Qt Widgets program needs) | 0 | 0 | already there |

- Tumbleweed has no smaller PySide6 package: only `python313-pyside6` and its `-devel`.
- With PySide6 installed, `from PySide6.QtWidgets import QApplication` works offscreen.
- License tags: `python313-PyQt6` "GPL-3.0-only OR SUSE-GPL-2.0-with-FLOSS-exception OR NonFree";
  `python313-pyside6` "(GPL-2.0-only AND ... GPL-3.0-only WITH Qt-GPL-exception-1.0) OR LGPL-3.0-only".
  What that means for an MIT program that imports them is not checked here.
- Decision (user, 2026-12-22): the window uses PyQt6 (design add-first-boot-helper D1).

## Conclusions

- Switch with an explicit list, not `dup --from packman`: case c moves only what is named,
  case b also moves non-codec packages Essentials happens to carry.
- The list must hold every installed package Packman has a codec build of, libraries and
  programs together in one transaction (case d): a Packman program can't be installed while
  its libraries are still Tumbleweed's.
- Once switched, packages stay Packman's on `dup` and `up`, with or without vendor change and
  at priority 90 or 99. So the repo needs no priority above Tumbleweed's to keep them.
  When Tumbleweed ships a newer build first, `dup` and `up` keep the Packman package (vendor
  stickiness) until Packman catches up, which is the usual Packman lag: seen with repackaged
  newer builds (mode `newer-tw`), not yet with a real Tumbleweed update.
- A new package from Packman's set installed later (a new soname such as `libavcodec63`
  after an ffmpeg bump) comes from whichever repo the solver picks; not tested here.
- Packman's key expires 2027-03-31. `rpmkey-packman` doesn't help ("rpmkey-packman"): its
  copy expired in 2010 and it never touches the rpm database. zypper's own refresh takes the
  extended key from Packman's `repomd.xml.key` ("Key renewal"), so installed systems get the
  new expiry date with their next refresh after Packman extends the key, even when the trusted
  copy has already expired. A helper whose shipped key file is out of date still works for the
  same reason. Inferred: Packman extends this key before it expires, as it has since 2010.
- NVIDIA's repo through `openSUSE-repos-Tumbleweed-NVIDIA` has no `gpgkey`, so the first
  non-interactive refresh would stop on an unknown key (as Brave's did, docs/research/brave.md);
  the helper must import the pinned key first.
- Untestable in a container: whether the package's `Supplements` (NVIDIA modalias) installs it
  by itself with `solver.onlyRequires`. libsolv's "ignore recommended" also drops
  supplements (inferred); the helper installs it explicitly either way.

## Sources

- `tests/packman/test.sh` and `tests/packman/key-update.sh` output, 2026-12-22.
- `rpmkey-packman-1.0.0-1699.7.pm.{11,53}.noarch.rpm` from
  `https://ftp.fau.de/packman/suse/openSUSE_Tumbleweed/Essentials/noarch/` (file list, `%post`,
  keys).
- `opi` 5.17.0 `opi/__init__.py` (`add_packman_repo`) and `opi/plugins/packman.py`.
- `openSUSE-repos-Tumbleweed-NVIDIA` RPM scriptlets and repoindex.
- openSUSE wiki SDB:NVIDIA_drivers (MediaWiki API, as in docs/research/installer-app-selection.md).
