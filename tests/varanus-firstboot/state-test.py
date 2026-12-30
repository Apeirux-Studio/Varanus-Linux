#!/usr/bin/python3 -I
# SPDX-License-Identifier: MIT
"""Test varanus-firstboot's state and GPU detection (add-first-boot-helper task 3.2, design
D5), and whether the NVIDIA install waits for the signing certificate (task 3.8, design D8),
with sample sysfs trees and zypper and rpm states, and the time zone offer's state, zone
tables and lookup parse (add-timezone-offer task 3.1); standard library only, no root, no
zypper (the parsers get zypper's real XML, captured 2026-12-22 in a Tumbleweed container).
Needs gpg for the pinned-key and license-signature cases.
  python3 -I tests/varanus-firstboot/state-test.py -v
"""
import base64
import gzip
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "firstboot"))
import varanus_firstboot as vf  # noqa: E402

PACKMAN = "http://packman.links2linux.de"
TW = "openSUSE"
GLOBS = vf.codec_globs(REPO / "firstboot")

REPOS_XML = """<?xml version='1.0'?>
<stream>
<repo-list>
<repo alias="packman" name="packman" type="rpm-md" priority="90" enabled="1" autorefresh="1" gpgcheck="1" repo_gpgcheck="1" pkg_gpgcheck="0">
<url>https://ftp.fau.de/packman/suse/openSUSE_Tumbleweed/Essentials/</url>
</repo>
<repo alias="repo-debug" name="openSUSE-Tumbleweed-Debug" priority="99" enabled="0" autorefresh="1" gpgcheck="1" repo_gpgcheck="1" pkg_gpgcheck="1">
<url>http://download.opensuse.org/debug/tumbleweed/repo/oss/</url>
</repo>
<repo alias="repo-oss" name="openSUSE-Tumbleweed-Oss" type="rpm-md" priority="99" enabled="1" autorefresh="1" gpgcheck="1" repo_gpgcheck="1" pkg_gpgcheck="0">
<url>http://download.opensuse.org/tumbleweed/repo/oss/</url>
</repo>
</repo-list>
</stream>
"""
SEARCH_XML = """<?xml version='1.0'?>
<stream>

<search-result version="0.0">
<solvable-list>
<solvable status="installed" name="libfdk-aac2" summary="A standalone library of the Fraunhofer FDK AAC code from Android" kind="package"/>
<solvable status="not-installed" name="libfdk-aac2-32bit" summary="A standalone library of the Fraunhofer FDK AAC code from Android" kind="package"/>
<solvable status="not-installed" name="libfdk-aac2-debuginfo" summary="Debug information for package libfdk-aac2" kind="package"/>
<solvable status="not-installed" name="ffmpeg" summary="A pattern" kind="pattern"/>
</solvable-list>
</search-result>
</stream>
"""
# What Packman Essentials has, as far as these cases need.
PACKMAN_HAS = {"libavcodec62", "libavcodec62-32bit", "libavcodec63", "vlc", "vlc-qt",
               "libfdk-aac2", "python313-docutils", "gstreamer-plugins-bad-codecs"}


def pci(root, addr, cls, vendor, device):
    d = Path(root) / "bus/pci/devices" / addr
    d.mkdir(parents=True)
    for name, value in (("class", cls), ("vendor", vendor), ("device", device)):
        (d / name).write_text(value + "\n")


class Gpu(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.tmp)

    def support(self, *devices):
        for i, (cls, vendor, device) in enumerate(devices):
            pci(self.tmp, f"0000:0{i}:00.0", cls, vendor, device)
        return vf.nvidia_support(self.tmp)

    def test_no_nvidia(self):
        self.assertEqual(self.support(("0x030000", "0x1002", "0x73bf")), "none")

    def test_pascal_too_old(self):
        self.assertEqual(self.support(("0x030000", "0x10de", "0x1b80")), "old")

    def test_last_legacy_id(self):
        self.assertEqual(self.support(("0x030000", "0x10de", "0x1df6")), "old")

    def test_turing(self):
        self.assertEqual(self.support(("0x030000", "0x10de", "0x1e04")), "supported")

    def test_ampere(self):
        self.assertEqual(self.support(("0x030000", "0x10de", "0x2204")), "supported")

    def test_intel_plus_nvidia_laptop(self):
        # The dGPU of a laptop is often a 3D controller (class 0x0302), not VGA.
        self.assertEqual(self.support(("0x030000", "0x8086", "0x9a49"),
                                      ("0x030200", "0x10de", "0x25a2")), "supported")

    def test_nvidia_audio_function_only(self):
        self.assertEqual(self.support(("0x040300", "0x10de", "0x10fa")), "none")

    def test_turing_with_audio_function(self):
        self.assertEqual(self.support(("0x030000", "0x10de", "0x1e04"),
                                      ("0x040300", "0x10de", "0x10f8")), "supported")

    def test_no_sysfs(self):
        self.assertEqual(vf.nvidia_support(self.tmp + "/missing"), "none")

    def test_unreadable_entry_ignored(self):
        d = Path(self.tmp) / "bus/pci/devices/0000:00:00.0"
        d.mkdir(parents=True)
        (d / "class").write_text("garbage\n")
        self.assertEqual(vf.nvidia_support(self.tmp), "none")

    def test_nvidia_state(self):
        self.assertEqual(vf.nvidia_state("supported", {}), "offer")
        self.assertEqual(vf.nvidia_state("supported", {"varanus-nvidia": "Varanus"}), "set-up")
        self.assertEqual(vf.nvidia_state("old", {}), "old")
        self.assertEqual(vf.nvidia_state("none", {"varanus-nvidia": "Varanus"}), "none")


class Codecs(unittest.TestCase):
    repos = vf.parse_repos(REPOS_XML)

    def set_up(self, installed, repos=None, key=True, packman=PACKMAN_HAS):
        return vf.codecs_set_up(self.repos if repos is None else repos, key, installed,
                                packman, GLOBS)

    def test_globs(self):
        for n in ("libavcodec62", "libavcodec62-32bit", "vlc", "vlc-qt", "libvlc5",
                  "ffmpeg-8", "libheif1", "libfdk-aac2-32bit", "libswscale9"):
            self.assertTrue(vf.is_codec(n, GLOBS), n)
        for n in ("python313-docutils", "gstreamer-plugins-bad", "vlcfoo", "ffmpeg"):
            self.assertFalse(vf.is_codec(n, GLOBS), n)

    def test_not_set_up(self):
        installed = {"libavcodec62": TW, "vlc": TW, "python313-docutils": TW}
        self.assertFalse(self.set_up(installed, repos=[], key=False))
        self.assertEqual(vf.codecs_left(installed, PACKMAN_HAS, GLOBS),
                         ["libavcodec62", "vlc"])

    def test_set_up(self):
        installed = {"libavcodec62": PACKMAN, "libavcodec62-32bit": PACKMAN, "vlc": PACKMAN,
                     "python313-docutils": TW, "libheif-tw-only": TW}
        self.assertTrue(self.set_up(installed))

    def test_codec_library_added_later(self):
        # An FFmpeg bump: an app pulls in the new soname from Tumbleweed.
        installed = {"libavcodec62": PACKMAN, "vlc": PACKMAN, "libavcodec63": TW}
        self.assertFalse(self.set_up(installed))
        self.assertEqual(vf.codecs_left(installed, PACKMAN_HAS, GLOBS), ["libavcodec63"])

    def test_codec_packman_lacks_stays_set_up(self):
        installed = {"libavcodec62": PACKMAN, "libheif-tw-only": TW, "libvlc-tw-only": TW}
        self.assertTrue(self.set_up(installed))

    def test_key_missing(self):
        self.assertFalse(self.set_up({"libavcodec62": PACKMAN}, key=False))

    def test_repo_missing(self):
        others = [r for r in self.repos if r["alias"] != "packman"]
        self.assertFalse(self.set_up({"libavcodec62": PACKMAN}, repos=others))

    def test_packman_never_read(self):
        # Alias there, but zypper's cache has nothing from it yet.
        self.assertFalse(self.set_up({"libavcodec62": TW}, packman=set()))

    def test_offers_left(self):
        self.assertEqual(vf.offers_left({"codecs": False, "nvidia": "offer"}),
                         ["codecs", "nvidia"])
        self.assertEqual(vf.offers_left({"codecs": True, "nvidia": "old"}), [])
        self.assertEqual(vf.offers_left({"codecs": True, "nvidia": "set-up"}), [])
        self.assertEqual(vf.offers_left({"codecs": False, "nvidia": "none"}), ["codecs"])
        tz = {"default": "Europe/Berlin", "current": "Europe/Berlin"}
        self.assertEqual(vf.offers_left({"codecs": False, "nvidia": "offer", "timezone": tz}),
                         ["timezone", "codecs", "nvidia"])
        self.assertEqual(vf.offers_left({"codecs": True, "nvidia": "none", "timezone": None}), [])


CERT = b"0\x82\x03\x10" + os.urandom(300)    # stands in for a DER certificate
OTHER = b"0\x82\x03\x10" + os.urandom(300)
X509_GUID = bytes.fromhex("a159c0a5e494a74a87b5ab155c2bf072")


def efivar(root, name, guid, data, attrs=7):
    d = Path(root) / "firmware/efi/efivars"
    d.mkdir(parents=True, exist_ok=True)
    (d / f"{name}-{guid}").write_bytes(struct.pack("<I", attrs) + data)


def signature_list(*certs):
    """An EFI_SIGNATURE_LIST per certificate, as mokutil --import writes MokNew."""
    out = b""
    for c in certs:
        out += X509_GUID + struct.pack("<III", 28 + 16 + len(c), 0, 16 + len(c))
        out += bytes(16) + c   # owner GUID, then the certificate
    return out


class Cert(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        self.sys = self.tmp / "sys"
        self.certs = self.tmp / "certs"
        self.certs.mkdir()
        (self.certs / "varanus.crt").write_bytes(CERT)
        self.flag = self.tmp / "enroll-needed"
        self.queued = self.tmp / "enroll-queued"

    def waits(self):
        return vf.cert_waits(self.sys, self.flag, self.certs, self.queued)

    def secure_boot(self, on):
        efivar(self.sys, "SecureBoot", vf.EFI_GLOBAL, bytes([1 if on else 0]), attrs=6)

    def test_no_efi(self):
        self.assertIsNone(self.waits())
        self.assertFalse(vf.secure_boot_on(self.sys))

    def test_enrolled(self):
        self.secure_boot(True)
        self.assertTrue(vf.secure_boot_on(self.sys))
        self.assertIsNone(self.waits())

    def test_flagged(self):
        self.secure_boot(True)
        self.flag.write_text(str(self.certs / "varanus.crt") + "\n")
        self.assertEqual(self.waits(), "flagged")

    def test_queued(self):
        self.secure_boot(True)
        efivar(self.sys, "MokNew", vf.SHIM_GUID, signature_list(OTHER, CERT))
        self.assertEqual(self.waits(), "queued")
        self.assertEqual(vf.queued_certs(self.sys, self.certs), [self.certs / "varanus.crt"])

    def test_queued_pem(self):
        (self.certs / "varanus.crt").write_bytes(
            b"-----BEGIN CERTIFICATE-----\n" + base64.encodebytes(CERT)
            + b"-----END CERTIFICATE-----\n")
        self.secure_boot(True)
        efivar(self.sys, "MokNew", vf.SHIM_GUID, signature_list(CERT))
        self.assertEqual(self.waits(), "queued")

    def test_other_cert_queued(self):
        self.secure_boot(True)
        efivar(self.sys, "MokNew", vf.SHIM_GUID, signature_list(OTHER))
        self.assertIsNone(self.waits())

    def test_queued_secure_boot_off(self):
        self.secure_boot(False)
        efivar(self.sys, "MokNew", vf.SHIM_GUID, signature_list(CERT))
        self.assertIsNone(self.waits())

    def test_no_cert_dir(self):
        self.secure_boot(True)
        efivar(self.sys, "MokNew", vf.SHIM_GUID, signature_list(CERT))
        self.assertIsNone(vf.cert_waits(self.sys, self.flag, self.tmp / "missing", self.queued))

    # varanus-secureboot's queued list: what the window reads, since MokNew is mode 0600
    # while it waits (task 3.7).
    def test_queued_list(self):
        self.secure_boot(True)
        self.queued.write_text(str(self.certs / "varanus.crt") + "\n")
        self.assertEqual(self.waits(), "queued")

    def test_queued_list_empty(self):
        self.secure_boot(True)
        self.queued.write_text("\n")
        self.assertIsNone(self.waits())

    def test_queued_list_secure_boot_off(self):
        self.secure_boot(False)
        self.queued.write_text(str(self.certs / "varanus.crt") + "\n")
        self.assertIsNone(self.waits())

    def test_flag_wins_over_queued_list(self):
        self.secure_boot(True)
        self.flag.write_text(str(self.certs / "varanus.crt") + "\n")
        self.queued.write_text(str(self.certs / "other.crt") + "\n")
        self.assertEqual(self.waits(), "flagged")

    @unittest.skipIf(os.geteuid() == 0, "root reads a mode 0600 file")
    def test_moknew_unreadable(self):
        """As a user sees it: MokNew there but mode 0600; only the list tells."""
        self.secure_boot(True)
        efivar(self.sys, "MokNew", vf.SHIM_GUID, signature_list(CERT))
        # Mode 0 stands in for root's 0600: the test user owns the file.
        (self.sys / f"firmware/efi/efivars/MokNew-{vf.SHIM_GUID}").chmod(0)
        self.assertIsNone(self.waits())
        self.queued.write_text(str(self.certs / "varanus.crt") + "\n")
        self.assertEqual(self.waits(), "queued")


ZONE_TAB = """# tzdb timezone descriptions (sample)
#
#country-
#code\tcoordinates\tTZ\tcomments
DE\t+5230+01322\tEurope/Berlin\tmost of Germany
DE\t+4742+00841\tEurope/Busingen\tBusingen
DK\t+5540+01235\tEurope/Copenhagen
US\t+404251-0740023\tAmerica/New_York\tEastern (most areas)
US\t+415100-0873900\tAmerica/Chicago\tCentral (most areas)
US\t+211825-1575130\tPacific/Honolulu\tHawaii
"""
ISO3166 = "# ISO 3166 alpha-2 country codes\nDE\tGermany\nDK\tDenmark\nUS\tUnited States\n"
SYSTEM_ZONE_TAB = Path("/usr/share/zoneinfo/zone.tab")


class TimeZone(unittest.TestCase):
    """add-timezone-offer task 3.1, design D2 and D5."""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        self.marker = self.tmp / "timezone-default"
        self.localtime = self.tmp / "localtime"

    def state(self, marker=None, link=None):
        if marker is not None:
            self.marker.write_text(marker + "\n")
        if link is not None:
            self.localtime.symlink_to(link)
        return vf.timezone_state(self.marker, self.localtime)

    def test_no_marker(self):
        st = self.state(link="../usr/share/zoneinfo/Europe/Berlin")
        self.assertIsNone(st)
        self.assertNotIn("timezone", vf.offers_left({"codecs": True, "nvidia": "none",
                                                     "timezone": st}))

    def test_marker_equal(self):
        st = self.state("Europe/Berlin", "../usr/share/zoneinfo/Europe/Berlin")
        self.assertEqual(st, {"default": "Europe/Berlin", "current": "Europe/Berlin"})
        self.assertEqual(vf.offers_left({"codecs": True, "nvidia": "none", "timezone": st}),
                         ["timezone"])

    def test_absolute_link(self):
        st = self.state("Europe/Berlin", "/usr/share/zoneinfo/Europe/Berlin")
        self.assertTrue(vf.timezone_offered(st))

    def test_marker_different(self):
        """A zone changed in System Settings or with timedatectl ends the offer."""
        st = self.state("Europe/Berlin", "../usr/share/zoneinfo/America/Chicago")
        self.assertEqual(st["current"], "America/Chicago")
        self.assertFalse(vf.timezone_offered(st))

    def test_marker_unreadable_link(self):
        """No link (a plain file, or none): the zone isn't known to be the default."""
        self.assertEqual(self.state("Europe/Berlin"),
                         {"default": "Europe/Berlin", "current": None})
        self.localtime.write_text("TZif")
        st = vf.timezone_state(self.marker, self.localtime)
        self.assertIsNone(st["current"])
        self.assertFalse(vf.timezone_offered(st))

    def test_link_outside_zoneinfo(self):
        self.assertIsNone(vf.zone_from_link("/etc/somewhere"))
        self.assertIsNone(vf.zone_from_link("../usr/share/zoneinfo/"))
        self.assertEqual(vf.zone_from_link("../usr/share/zoneinfo/UTC"), "UTC")

    def test_empty_marker(self):
        self.marker.write_text("")
        self.localtime.symlink_to("../usr/share/zoneinfo/Europe/Berlin")
        self.assertFalse(vf.timezone_offered(vf.timezone_state(self.marker, self.localtime)))

    def tables(self):
        (self.tmp / "zone.tab").write_text(ZONE_TAB)
        (self.tmp / "iso3166.tab").write_text(ISO3166)
        return vf.read_zone_tab(self.tmp / "zone.tab"), vf.read_countries(self.tmp / "iso3166.tab")

    def test_tables(self):
        rows, names = self.tables()
        self.assertEqual(len(rows), 6)
        self.assertIn(("DK", "Europe/Copenhagen", ""), rows)
        self.assertEqual(names, {"DE": "Germany", "DK": "Denmark", "US": "United States"})

    def test_one_zone_country(self):
        rows, _ = self.tables()
        self.assertEqual(vf.zones_for_country("DK", rows), [("Europe/Copenhagen", "")])

    def test_several_zones_first_is_main(self):
        rows, _ = self.tables()
        us = vf.zones_for_country("US", rows)
        self.assertEqual(us[0], ("America/New_York", "Eastern (most areas)"))
        self.assertEqual(len(us), 3)

    def test_unknown_country(self):
        rows, _ = self.tables()
        self.assertEqual(vf.zones_for_country("XX", rows), [])

    def test_zone_missing_from_system_dropped(self):
        rows, _ = self.tables()
        known = ["America/New_York", "Pacific/Honolulu", "Europe/Berlin"]
        self.assertEqual([z for z, _ in vf.zones_for_country("US", rows, known)],
                         ["America/New_York", "Pacific/Honolulu"])
        self.assertEqual(vf.zones_for_country("DK", rows, known), [])

    @unittest.skipUnless(SYSTEM_ZONE_TAB.exists(), "no tzdata zone.tab on this system")
    def test_system_zone_tab(self):
        """The real zone.tab (timezone 2026e: 29 US rows, New York first; design "Context")."""
        rows = vf.read_zone_tab()
        self.assertEqual(vf.zones_for_country("DK", rows), [("Europe/Copenhagen", "")])
        us = vf.zones_for_country("US", rows)
        self.assertEqual(len(us), 29)
        self.assertEqual(us[0], ("America/New_York", "Eastern (most areas)"))
        self.assertEqual(vf.zones_for_country("XX", rows), [])
        self.assertEqual(vf.read_countries()["US"], "United States")

    def test_known_zones(self):
        (self.tmp / "tzdata.zi").write_text(
            "# version 2026e\nR E 1981 ma - Mar lastSu 1u 1 S\n"
            "Z Europe/Berlin 0:53:28 - LMT 1893 Ap\n1 c CE%sT 1945 May 24 2\n"
            "Z America/Chicago -5:50:36 - LMT 1883 N 18 18u\n"
            "L Europe/Berlin Europe/Copenhagen\nL Etc/UTC Etc/Universal\n")
        self.assertEqual(vf.known_zones(self.tmp), ["America/Chicago", "Etc/Universal",
                                                    "Europe/Berlin", "Europe/Copenhagen",
                                                    "UTC"])
        self.assertEqual(vf.known_zones(self.tmp / "missing"), [])

    @unittest.skipUnless(shutil.which("timedatectl") and SYSTEM_ZONE_TAB.exists(),
                         "no timedatectl or tzdata")
    def test_known_zones_as_timedatectl(self):
        p = subprocess.run(["timedatectl", "list-timezones"], capture_output=True, text=True,
                           check=False)
        if p.returncode != 0:
            self.skipTest("timedatectl can't list zones here (no timedated)")
        self.assertEqual(vf.known_zones(), sorted(p.stdout.split()))

    def test_parse_myip(self):
        self.assertEqual(vf.parse_myip(b'{"country":"US","ip":"192.0.2.1","region":"NA"}'), "US")
        for reply in (b'{"country":"Unknown"}', b'{"ip":"192.0.2.1"}', b'{"country":"us"}',
                      b'{"country":"USA"}', b'{"country":null}'):
            self.assertIsNone(vf.parse_myip(reply), reply)
        for reply in (b"<html>", b'["US"]', b"\xff"):
            with self.assertRaises(vf.LookupFailed):
                vf.parse_myip(reply)

    def test_lookup_unreachable(self):
        with self.assertRaises(vf.LookupFailed) as cm:
            vf.lookup_country("http://127.0.0.1:9/rest/myip", timeout=2)
        self.assertEqual(str(cm.exception), "Couldn't reach download.opensuse.org")


class Parsers(unittest.TestCase):
    def test_repos(self):
        r = vf.parse_repos(REPOS_XML)
        self.assertEqual([x["alias"] for x in r], ["packman", "repo-debug", "repo-oss"])
        self.assertEqual(r[0]["url"],
                         "https://ftp.fau.de/packman/suse/openSUSE_Tumbleweed/Essentials/")
        self.assertTrue(r[0]["enabled"])
        self.assertFalse(r[1]["enabled"])

    def test_search(self):
        self.assertEqual(vf.parse_search_names(SEARCH_XML),
                         {"libfdk-aac2", "libfdk-aac2-32bit", "libfdk-aac2-debuginfo"})

    def test_garbage(self):
        self.assertEqual(vf.parse_repos("Repository 'x' not found"), [])
        self.assertEqual(vf.parse_search_names(""), set())


class Keys(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        shutil.copytree(REPO / "firstboot/vendor-repos", self.tmp / "vendor-repos")

    def test_shipped_keys_match_pins(self):
        for vendor, fpr in (("packman", "F8875B880D518B6B8C530D1345A1D0671ABD1AFB"),
                            ("nvidia", "2FB03195DECD49492BD1C17AB1D0D788DB27FD5A")):
            keys = vf.pinned_keys(vendor, self.tmp)
            self.assertEqual([k[0] for k in keys], [fpr])
            self.assertEqual(vf.pins(vendor, self.tmp), [fpr])

    def test_wrong_key_under_pinned_name(self):
        pm = self.tmp / "vendor-repos/packman/keys/F8875B880D518B6B8C530D1345A1D0671ABD1AFB.asc"
        nv = self.tmp / "vendor-repos/nvidia/keys/2FB03195DECD49492BD1C17AB1D0D788DB27FD5A.asc"
        shutil.copy(nv, pm)
        with self.assertRaisesRegex(vf.PinError, "not the pinned key F887"):
            vf.pinned_keys("packman", self.tmp)

    def test_key_file_removed(self):
        for f in (self.tmp / "vendor-repos/nvidia/keys").glob("*.asc"):
            f.unlink()
        with self.assertRaisesRegex(vf.PinError, "has no key file"):
            vf.pinned_keys("nvidia", self.tmp)

    def test_unpinned_key_file(self):
        src = self.tmp / "vendor-repos/nvidia/keys/2FB03195DECD49492BD1C17AB1D0D788DB27FD5A.asc"
        shutil.copy(src, self.tmp / "vendor-repos/packman/keys/2FB03195DECD49492BD1C17AB1D0D788DB27FD5A.asc")
        with self.assertRaisesRegex(vf.PinError, "is not pinned"):
            vf.pinned_keys("packman", self.tmp)


SUSEDATA = """<?xml version="1.0" encoding="UTF-8"?>
<susedata xmlns="http://linux.duke.edu/metadata/susedata" packages="3">
  <package pkgid="a" name="nvidia-video-G06" arch="x86_64">
    <version epoch="0" ver="580.1" rel="1.1" />
    <eula>Old branch license</eula>
  </package>
  <package pkgid="b" name="nvidia-open-driver-G07-signed-kmp-meta" arch="x86_64">
    <version epoch="0" ver="595.1" rel="1.1" />
    <eula>           License For Customer Use of NVIDIA Software

IMPORTANT NOTICE &quot;LICENSE&quot;
</eula>
  </package>
  <package pkgid="c" name="nvidia-video-G07" arch="x86_64">
    <version epoch="0" ver="595.1" rel="1.1" />
    <eula>Second G07 license</eula>
  </package>
</susedata>
"""
REPOMD = """<?xml version="1.0" encoding="UTF-8"?>
<repomd xmlns="http://linux.duke.edu/metadata/repo" xmlns:rpm="http://linux.duke.edu/metadata/rpm">
  <data type="primary">
    <location href="repodata/primary.xml.gz" />
    <checksum type="sha256">0000</checksum>
  </data>
  <data type="susedata">
    <location href="repodata/susedata.xml.gz" />
    <checksum type="sha256">FF475DB5</checksum>
  </data>
</repomd>
"""


class License(unittest.TestCase):
    """NVIDIA's license text (decisions.md "NVIDIA's license"), from a sample susedata in
    NVIDIA's format (2026-12-22) and a throwaway signing key."""

    def test_first_g07_license(self):
        text = vf.parse_license(gzip.compress(SUSEDATA.encode()))
        self.assertTrue(text.startswith("           License For Customer Use of NVIDIA"))
        self.assertIn('"LICENSE"', text)
        self.assertFalse(text.endswith("\n"))

    def test_no_g07_license(self):
        gz = gzip.compress(SUSEDATA.replace("-G07", "-G08").encode())
        with self.assertRaises(vf.LicenseError):
            vf.parse_license(gz)

    def test_not_gzip(self):
        with self.assertRaises(vf.LicenseError):
            vf.parse_license(SUSEDATA.encode())

    def test_susedata_location(self):
        self.assertEqual(vf.susedata_location(REPOMD.encode()),
                         ("repodata/susedata.xml.gz", "ff475db5"))

    def test_no_susedata(self):
        with self.assertRaises(vf.LicenseError):
            vf.susedata_location(REPOMD.replace('"susedata"', '"other"').encode())

    def test_signed_by(self):
        tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, tmp)
        home = tmp / "gnupg"
        home.mkdir(mode=0o700)
        g = ["gpg", "--homedir", str(home), "--batch", "--no-tty", "-q"]
        subprocess.run(g + ["--passphrase", "", "--quick-gen-key", "test@example.invalid",
                            "ed25519", "sign", "never"], check=True, capture_output=True)
        out = subprocess.run(g + ["--with-colons", "--list-keys"], check=True,
                             capture_output=True, text=True).stdout
        fpr = next(ln.split(":")[9] for ln in out.splitlines() if ln.startswith("fpr:"))
        key = tmp / f"{fpr}.asc"
        key.write_bytes(subprocess.run(g + ["--armor", "--export", fpr], check=True,
                                       capture_output=True).stdout)
        doc = REPOMD.encode()
        sig = subprocess.run(g + ["--armor", "--detach-sign", "-u", fpr], input=doc,
                             check=True, capture_output=True).stdout
        self.assertEqual(vf.signed_by(doc, sig, [(fpr, key)]), fpr)
        self.assertIsNone(vf.signed_by(doc + b" ", sig, [(fpr, key)]), "changed document")
        nv = vf.pinned_keys("nvidia", REPO / "firstboot")
        self.assertIsNone(vf.signed_by(doc, sig, nv), "signed by a key that isn't pinned")


if __name__ == "__main__":
    unittest.main()
