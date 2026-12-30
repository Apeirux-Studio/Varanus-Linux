# media-codecs Specification

## Purpose
How a Varanus system gets the media codecs Varanus can't ship: Packman's codec builds and
openSUSE's OpenH264, added only when the user asks, without moving unrelated packages to
Packman.

## Requirements

### Requirement: Codecs only on request
The system SHALL NOT have Packman's repo, Packman's key or any Packman package unless the user
picked the codecs offer.
Verified by: `tests/varanus-firstboot/vm-test.sh`, 33 pass on 2026-12-22 and with 0.1.3 on 2026-12-23
(installed system, Secure Boot on; fresh
install and after a canceled or failed offer: no Packman repo, key or package).

#### Scenario: Offer not picked
- **WHEN** the user closes the helper without picking the codecs offer
- **THEN** the system has no Packman repo, no Packman key and no Packman package

### Requirement: Only Packman's pinned key is trusted
The codecs offer SHALL trust Packman's repo only when it is signed with the key whose fingerprint
Varanus pins, with no key question. If the repo is signed by another key, it SHALL install nothing
from Packman and say so.
Verified by: `tests/varanus-firstboot/root-test.sh`, and through the window `vm-test.sh`
(2026-12-22; docs/research/firstboot.md).

#### Scenario: Pinned key
- **WHEN** the user picks the codecs offer and Packman's repo is signed by the pinned key
- **THEN** the repo is added and read with no key question

#### Scenario: Unknown key
- **WHEN** Packman's repo is signed by a key Varanus doesn't pin
- **THEN** nothing from Packman is installed and the helper reports the codecs offer failed

### Requirement: Only codec packages move to Packman
The codecs offer SHALL switch to Packman's build every installed package that is in Varanus' codec
list and that Packman has, together with the Packman packages those need, and SHALL leave every
other installed package with the vendor it had.
Verified by: `tests/varanus-firstboot/vm-test.sh` (2026-12-23; docs/research/firstboot.md); method
in `tests/packman/test.sh` case c (docs/research/packman.md).

#### Scenario: Codec libraries switch
- **WHEN** the codecs offer runs on a system with Tumbleweed's `libavcodec62` and `vlc`
- **THEN** both come from Packman afterwards

#### Scenario: Non-codec package Packman also carries
- **WHEN** the codecs offer runs on a system with Tumbleweed's `python313-docutils`
- **THEN** `python313-docutils` still comes from Tumbleweed afterwards

### Requirement: Codecs for players and browsers
After the codecs offer, GStreamer and FFmpeg-based apps SHALL decode H.264, H.265 and AAC,
and Firefox SHALL have OpenH264 from openSUSE's OpenH264 repo.
Verified by: `tests/varanus-firstboot/vm-test.sh`, 33 pass on 2026-12-22 and with 0.1.3 on 2026-12-23
(installed system, Secure Boot on; after
the offer through the window `gst-inspect-1.0` lists `avdec_h264` on Packman's `libavcodec62`,
`avdec_h265`, `avdec_aac` and `openh264dec`; `mozilla-openh264` installed).

#### Scenario: H.264 in a GStreamer app
- **WHEN** the codecs offer finished
- **THEN** GStreamer lists `avdec_h264`, whose FFmpeg library comes from Packman, and `openh264dec`

### Requirement: Switched packages stay on updates
After the codecs offer, `zypper dup` and `zypper up` SHALL NOT move the switched packages back
to Tumbleweed's builds, and a refresh SHALL replace the trusted copy of Packman's key with
the extended copy Packman publishes.
Verified by: `tests/packman/test.sh` cases e to i and `newer-tw`, `key-update.sh`
(docs/research/packman.md); `tests/varanus-firstboot/vm-update-test.sh`
(docs/research/firstboot.md); 2026-12-23. Not yet: a real Tumbleweed codec update first;
Packman's own key extension.

#### Scenario: Update after the switch
- **WHEN** the user runs `zypper dup` after the codecs offer
- **THEN** no switched package changes vendor

#### Scenario: Packman extends its key
- **WHEN** Packman publishes its key with a later expiry date and the system refreshes Packman's repo
- **THEN** the rpm database has the key with the later expiry date, with no key question

### Requirement: A failed codecs offer leaves no new Packman repo
When the codecs offer fails after it added Packman's repo, it SHALL remove that repo again,
whether the refresh or the install failed. A Packman repo that was there before the offer
SHALL stay as it was. Packman's pinned key, once imported, MAY stay.
Verified by: `tests/varanus-firstboot/root-test.sh` (2026-12-30; research/firstboot.md).

#### Scenario: Install step fails
- **WHEN** the codecs offer added Packman's repo and the codec install then stops on a dependency problem
- **THEN** the system has no Packman repo afterwards, and no package changed vendor

#### Scenario: Existing Packman repo
- **WHEN** a repo with the alias `packman` was there before the offer and the codec install fails
- **THEN** that repo is still there, unchanged
