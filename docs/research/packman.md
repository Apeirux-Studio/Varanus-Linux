# Packman Essentials and NVIDIA's repo for the first-boot helper (2026-12-22)

Question: how should the first-boot helper (decisions.md "Codecs and NVIDIA") move a Varanus
system's codecs to Packman Essentials, what comes along, and do they stay on Packman? And
where should NVIDIA's repo and keys come from?

Run: `docker run --rm -v "$PWD/tests/packman:/t:ro" opensuse/tumbleweed bash /t/test.sh`
(snapshot of 2026-12-22, libzypp 17.38.19).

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

## Tumbleweed's NVIDIA repo package

`openSUSE-repos-Tumbleweed-NVIDIA` (20260423.1a6a0f3-2.3, Oss, from `openSUSE-repos`):
installs a local zypp service `NVIDIA` whose repoindex has one repo, alias `repo-non-free`,
`https://download.nvidia.com/opensuse/tumbleweed`, enabled, autorefresh, **no `gpgkey`**.
Its posttrans runs `zypper addservice` and `refresh-services`, and moves a user's
`/etc/zypp/repos.d/NVIDIA.repo` (the wiki's name) to `.rpmsave`. Requires
`openSUSE-repos-Tumbleweed`. `Supplements: namespace:modalias(pci:v000010DEd*sv*sd*bc03sc*i*)`
(any NVIDIA display controller). `openSUSE-build-key` ships no NVIDIA or Packman key.

## Conclusions

- Switch with an explicit list, not `dup --from packman`: case c moves only what is named,
  case b also moves non-codec packages Essentials happens to carry.
- The list must hold every installed package Packman has a codec build of, libraries and
  programs together in one transaction (case d): a Packman program can't be installed while
  its libraries are still Tumbleweed's.
- Once switched, packages stay Packman's on `dup` and `up`, with or without vendor change and
  at priority 90 or 99. So the repo needs no priority above Tumbleweed's to keep them.
  Inferred, not seen: when Tumbleweed ships a newer build first, dup holds the Packman
  package (vendor stickiness) until Packman catches up, which is the usual Packman lag.
- A new package from Packman's set installed later (a new soname such as `libavcodec63`
  after an ffmpeg bump) comes from whichever repo the solver picks; not tested here.
- Packman's key expires in about 100 days; `rpmkey-packman` should be installed with the repo
  so the key stays current (inferred from its name; its scriptlets not read yet).
- NVIDIA's repo through `openSUSE-repos-Tumbleweed-NVIDIA` has no `gpgkey`, so the first
  non-interactive refresh would stop on an unknown key (as Brave's did, docs/research/brave.md);
  the helper must import the pinned key first.
- Untestable in a container: whether the package's `Supplements` (NVIDIA modalias) installs it
  by itself with `solver.onlyRequires`. libsolv's "ignore recommended" also drops
  supplements (inferred); the helper installs it explicitly either way.

## Sources

- `tests/packman/test.sh` output, 2026-12-22.
- `opi` 5.17.0 `opi/__init__.py` (`add_packman_repo`) and `opi/plugins/packman.py`.
- `openSUSE-repos-Tumbleweed-NVIDIA` RPM scriptlets and repoindex.
- openSUSE wiki SDB:NVIDIA_drivers (MediaWiki API, as in docs/research/installer-app-selection.md).
