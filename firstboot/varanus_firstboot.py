# SPDX-License-Identifier: MIT
"""Shared by the varanus-firstboot window and its root helper (openspec change
add-first-boot-helper): data paths, the fixed lists the root helper accepts, exit codes,
pinned keys, the codec list and GPU detection (design D5), and the time zone offer (openspec
change add-timezone-offer). Standard library only.
"""
import base64
import fnmatch
import gzip
import hashlib
import http.client
import io
import json
import os
import re
import subprocess
import tempfile
import urllib.request
import xml.etree.ElementTree as ET
from pathlib import Path

DATA = Path("/usr/share/varanus-firstboot")
ROOT_HELPER = "/usr/libexec/varanus-firstboot/root"

# Packman mirrors (opi's list, design D3), first is the default. Key: the --mirror name.
# Each serves suse/openSUSE_Tumbleweed/Essentials/ signed with the pinned key (2026-12-22).
MIRRORS = {
    "fau": ("ftp.fau.de (Erlangen, Germany)", "https://ftp.fau.de/packman"),
    "aachen": ("ftp.halifax.rwth-aachen.de (Aachen, Germany)",
               "https://ftp.halifax.rwth-aachen.de/packman"),
    "goettingen": ("ftp.gwdg.de (Göttingen, Germany)",
                   "https://ftp.gwdg.de/pub/linux/misc/packman"),
    "karneval": ("mirror.karneval.cz (Czech Republic)",
                 "https://mirror.karneval.cz/pub/linux/packman"),
    "aliyun": ("mirrors.aliyun.com (China)", "https://mirrors.aliyun.com/packman"),
}
PACKMAN_ALIAS = "packman"
PACKMAN_NAME = "Packman Essentials"
PACKMAN_PRIORITY = 90
# Added to the switch list on every codecs run (Packman only).
PACKMAN_EXTRA = ["gstreamer-plugins-bad-codecs", "gstreamer-plugins-ugly-codecs"]
# From Tumbleweed and repo-openh264 (as opi codecs): OpenH264 for Firefox and GStreamer, and
# GStreamer's FFmpeg plugin (avdec_h264, avdec_h265, avdec_aac on Packman's FFmpeg; Packman's
# GStreamer packages have no H.264 decoder).
TUMBLEWEED_EXTRA = ["mozilla-openh264", "libgstopenh264.so()(64bit)", "gstreamer-plugins-libav"]

NVIDIA_URL = "https://download.nvidia.com/opensuse/tumbleweed"
NVIDIA_SERVICE_PKG = "openSUSE-repos-Tumbleweed-NVIDIA"
NVIDIA_META = "varanus-nvidia"
NVIDIA_VENDOR_ID = 0x10DE
# The open G07 module supports device IDs from here on (Turing and newer; checked against
# supported-gpus.json, docs/research/packman.md "NVIDIA GPU detection").
NVIDIA_MIN_DEVICE = 0x1E00
# Written by varanus-secureboot when the signing certificate isn't enrolled yet; cleared
# when `sudo varanus-secureboot` queues it (openspec secureboot-enrollment).
ENROLL_FLAG = Path("/run/varanus-secureboot/enroll-needed")
# Written by varanus-secureboot (0.3.1 on) with the certificates it queued, readable by every
# user; shim's MokNew is root-only while it waits (docs/research/secureboot.md, task 3.7).
ENROLL_QUEUED = Path("/run/varanus-secureboot/enroll-queued")
# Kernel and module signing certificates (DER), as varanus-secureboot reads them.
CERT_DIR = Path("/etc/uefi/certs")
EFI_GLOBAL = "8be4df61-93ca-11d2-aa0d-00e098032b8c"
SHIM_GUID = "605dab50-e046-4300-abb6-3dd810dd8b23"

# Written by the installer's post script when no time zone was picked: the zone Agama set
# (add-timezone-offer design D1). The root helper's timezone verb removes it.
TIMEZONE_MARKER = Path("/var/lib/varanus-firstboot/timezone-default")
LOCALTIME = Path("/etc/localtime")
ZONEINFO = Path("/usr/share/zoneinfo")
# Detect asks MirrorCache for the country (design D5): the server every Varanus system
# already sends its address to on each refresh. Answers {"country": "US", "ip": ..., ...}.
LOOKUP_HOST = "download.opensuse.org"
LOOKUP_URL = f"https://{LOOKUP_HOST}/rest/myip"

# Root helper exit codes; the window turns them into the failure text.
EXIT_OK = 0
EXIT_ERROR = 1        # anything else (the log has zypper's message)
EXIT_USAGE = 2        # bad arguments or not root
EXIT_NETWORK = 3      # a server couldn't be reached
EXIT_KEY = 4          # a key doesn't match its pin, or a repo is signed by another key
EXIT_SOLVER = 5       # zypper reported a dependency problem
EXIT_NO_GPU = 6       # nvidia: no NVIDIA GPU the open G07 module supports
EXIT_LOCKED = 7       # another program holds the package manager lock
EXIT_LICENSE = 8      # nvidia: NVIDIA's license wasn't accepted (--accept-license)
EXIT_CERT = 9         # nvidia: Secure Boot on and the signing certificate not enrolled yet
EXIT_PACKMAN_BEHIND = 10  # codecs: a Packman build needs a library no enabled repo has
#                           (Tumbleweed moved it before Packman rebuilt; packman.md)


class PinError(Exception):
    """A shipped key doesn't match its pin."""


def vendor_dir(vendor, data=DATA):
    return Path(data) / "vendor-repos" / vendor


def pinned_keys(vendor, data=DATA):
    """[(fingerprint, key file)] for a vendor folder, after checking that every key file
    holds one key, is named by its fingerprint and is pinned, and that every pin has its
    file. Raises PinError otherwise."""
    folder = vendor_dir(vendor, data)
    try:
        pins = [ln.strip().upper() for ln in (folder / "fingerprints").read_text().splitlines()
                if ln.strip() and not ln.lstrip().startswith("#")]
    except OSError as e:
        raise PinError(f"{vendor}: can't read the pinned fingerprints: {e}") from e
    if not pins:
        raise PinError(f"{vendor}: no pinned fingerprint")
    files = {p.stem.upper(): p for p in sorted((folder / "keys").glob("*.asc"))}
    extra = sorted(files.keys() - set(pins))
    if extra:
        raise PinError(f"{vendor}: key file {files[extra[0]].name} is not pinned")
    out = []
    with tempfile.TemporaryDirectory(prefix="varanus-firstboot-") as home:
        for pin in pins:
            kf = files.get(pin)
            if kf is None:
                raise PinError(f"{vendor}: pinned key {pin} has no key file")
            fprs = key_fingerprints(kf, home)
            if fprs != [pin]:
                raise PinError(f"{vendor}: {kf.name} holds {', '.join(fprs) or 'no key'}, "
                                f"not the pinned key {pin}")
            out.append((pin, kf))
    return out


def key_fingerprints(path, home):
    """Primary key fingerprints in a key file, read with gpg in a throwaway home."""
    p = subprocess.run(["gpg", "--homedir", home, "--batch", "--no-tty", "--with-colons",
                        "--show-keys", str(path)], capture_output=True, text=True, check=False)
    fprs, want = [], False
    for line in p.stdout.splitlines():
        f = line.split(":")
        if f[0] == "pub":
            want = True
        elif f[0] == "sub":
            want = False
        elif f[0] == "fpr" and want:
            fprs.append(f[9].upper())
            want = False
    return fprs


def rpm_has_key(fingerprint):
    """Whether the rpm database has the key (rpm names it gpg-pubkey-<short key id>)."""
    name = f"gpg-pubkey-{fingerprint[-8:].lower()}"
    return subprocess.run(["rpm", "-q", name], capture_output=True, check=False).returncode == 0


def codec_globs(data=DATA):
    return [ln.strip() for ln in (Path(data) / "codecs").read_text().splitlines()
            if ln.strip() and not ln.lstrip().startswith("#")]


def is_codec(name, globs):
    return any(fnmatch.fnmatchcase(name, g) for g in globs)


def installed_packages():
    """{name: vendor} of installed packages."""
    p = subprocess.run(["rpm", "-qa", "--qf", "%{NAME}\t%{VENDOR}\n"],
                       capture_output=True, text=True, check=True)
    out = {}
    for line in p.stdout.splitlines():
        name, _, vendor = line.partition("\t")
        if name != "gpg-pubkey":
            out[name] = vendor
    return out


def is_packman_vendor(vendor):
    return "packman" in vendor.lower()


ZYPPER_ENV = {"LC_ALL": "C.UTF-8", "PATH": "/usr/bin:/bin:/usr/sbin:/sbin"}


def _zypper_xml(*args):
    p = subprocess.run(["zypper", "-n", "-q", "--no-refresh", "--xmlout", *args],
                       capture_output=True, text=True, check=False, env=ZYPPER_ENV)
    return p.stdout


def parse_search_names(xml_text):
    """Package names in `zypper --xmlout search` output."""
    try:
        root = ET.fromstring(xml_text)
    except ET.ParseError:
        return set()
    return {s.get("name") for s in root.iter("solvable")
            if s.get("kind", "package") == "package" and s.get("name")}


def parse_repos(xml_text):
    """[{alias, name, url, enabled}] from `zypper --xmlout repos` output."""
    try:
        root = ET.fromstring(xml_text)
    except ET.ParseError:
        return []
    return [{"alias": r.get("alias", ""), "name": r.get("name", ""),
             "url": (r.findtext("url") or "").strip(), "enabled": r.get("enabled") == "1"}
            for r in root.iter("repo")]


def repo_packages(alias):
    """Package names repo `alias` has, from zypper's cache (no refresh, no root needed)."""
    return parse_search_names(_zypper_xml("search", "-r", alias, "-t", "package"))


def repos():
    """zypper's repos, services' repos included (no root needed)."""
    return parse_repos(_zypper_xml("repos"))


def pins(vendor, data=DATA):
    """The pinned fingerprints of a vendor folder, unchecked (for state; the root helper
    uses pinned_keys)."""
    try:
        text = (vendor_dir(vendor, data) / "fingerprints").read_text()
    except OSError:
        return []
    return [ln.strip().upper() for ln in text.splitlines()
            if ln.strip() and not ln.lstrip().startswith("#")]


# State (design D5): read from the system each time, no marker file.

def codecs_left(installed, packman_names, globs):
    """Installed codec packages Packman has that don't come from Packman yet."""
    return sorted(n for n, vendor in installed.items()
                  if is_codec(n, globs) and n in packman_names
                  and not is_packman_vendor(vendor))


def codecs_set_up(repo_list, key_trusted, installed, packman_names, globs):
    """Set up: repo alias packman exists and zypper has read it, Packman's key is in the rpm
    database, and no installed codec package Packman has is still another vendor's."""
    if not any(r["alias"] == PACKMAN_ALIAS for r in repo_list):
        return False
    if not key_trusted or not packman_names:
        return False
    return not codecs_left(installed, packman_names, globs)


def nvidia_state(support, installed):
    """'none' or 'old' (from nvidia_support: nothing to offer), 'offer' or 'set-up'."""
    if support != "supported":
        return support
    return "set-up" if NVIDIA_META in installed else "offer"


def system_state(sysfs="/sys", data=DATA):
    """{'codecs': bool set up, 'nvidia': nvidia_state(...), 'cert': cert_waits(...),
    'timezone': timezone_state()} read from this system."""
    installed = installed_packages()
    repo_list = repos()
    has_pm = any(r["alias"] == PACKMAN_ALIAS for r in repo_list)
    packman_names = repo_packages(PACKMAN_ALIAS) if has_pm else set()
    key = all(rpm_has_key(f) for f in pins("packman", data)) and bool(pins("packman", data))
    return {
        "codecs": codecs_set_up(repo_list, key, installed, packman_names, codec_globs(data)),
        "nvidia": nvidia_state(nvidia_support(sysfs), installed),
        "cert": cert_waits(sysfs),
        "timezone": timezone_state(),
    }


def offers_left(state):
    """The offers still to set up: 'timezone', 'codecs' and 'nvidia', in the window's order.
    An NVIDIA GPU that is too old gets an explanation, not an offer, so it doesn't count."""
    left = ["timezone"] if timezone_offered(state.get("timezone")) else []
    if not state["codecs"]:
        left.append("codecs")
    if state["nvidia"] == "offer":
        left.append("nvidia")
    return left


# Time zone (add-timezone-offer design D2, D5): the offer applies while the installer's marker
# exists and the system's zone is still the one in it, so a zone changed any other way ends it.

def zone_from_link(target):
    """The zone name in an /etc/localtime link target (the part after zoneinfo/), or None."""
    _, sep, zone = str(target).partition("zoneinfo/")
    if not sep:
        return None
    return zone.strip("/") or None


def current_zone(localtime=LOCALTIME):
    """The zone /etc/localtime links to, or None (no link, or not into zoneinfo/)."""
    try:
        return zone_from_link(os.readlink(localtime))
    except OSError:
        return None


def timezone_state(marker=TIMEZONE_MARKER, localtime=LOCALTIME):
    """None without the installer's marker, else {'default': marker zone, 'current': the
    zone /etc/localtime links to, or None}."""
    try:
        lines = Path(marker).read_text().splitlines()
    except (OSError, UnicodeDecodeError):
        return None
    return {"default": lines[0].strip() if lines else "", "current": current_zone(localtime)}


def timezone_offered(tz):
    """Whether the time zone offer applies: the marker's zone is still the system's."""
    return bool(tz) and bool(tz["default"]) and tz["default"] == tz["current"]


def _tab_rows(path):
    """Fields of a tzdata .tab file's rows, comment lines left out."""
    rows = []
    for line in Path(path).read_text(encoding="utf-8").splitlines():
        if line.strip() and not line.startswith("#"):
            rows.append(line.split("\t"))
    return rows


def read_zone_tab(path=ZONEINFO / "zone.tab"):
    """[(country, zone, comment)] in zone.tab's order; comment is "" when it has none."""
    return [(f[0], f[2], f[3] if len(f) > 3 else "") for f in _tab_rows(path) if len(f) >= 3]


def read_countries(path=ZONEINFO / "iso3166.tab"):
    """{country code: name} from iso3166.tab."""
    return {f[0]: f[1] for f in _tab_rows(path) if len(f) >= 2}


def known_zones(zoneinfo=ZONEINFO):
    """The zones this system knows, sorted: the list `timedatectl list-timezones` gives,
    which systemd builds from tzdata.zi's zone (Z) and link (L) lines plus UTC (same 599
    zones on timezone 2026e, systemd 262, 2026-12-30). Read directly, so it needs neither
    root nor a running timedated. Empty if tzdata.zi can't be read."""
    zones = set()
    try:
        text = (Path(zoneinfo) / "tzdata.zi").read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError):
        return []
    for line in text.splitlines():
        f = line.split()
        if len(f) > 1 and f[0] == "Z":
            zones.add(f[1])
        elif len(f) > 2 and f[0] == "L":
            zones.add(f[2])
    zones.add("UTC")
    return sorted(zones)


def zones_for_country(country, rows, known=None):
    """[(zone, comment)] for a country, in zone.tab's order (its main zone first). With
    known (the system's zones), zones it doesn't list are left out."""
    keep = set(known) if known is not None else None
    return [(z, c) for cc, z, c in rows if cc == country and (keep is None or z in keep)]


class LookupFailed(Exception):
    """Detect's request failed or its answer didn't parse; the text says why."""


def parse_myip(data):
    """The country code in MirrorCache's /rest/myip answer, or None when it names none
    (missing, "Unknown", or not two capital letters). Raises LookupFailed on bad JSON."""
    try:
        reply = json.loads(data.decode("utf-8"))
    except (UnicodeDecodeError, ValueError) as e:
        raise LookupFailed(f"{LOOKUP_HOST} sent an answer that isn't JSON") from e
    if not isinstance(reply, dict):
        raise LookupFailed(f"{LOOKUP_HOST} sent an unexpected answer")
    country = reply.get("country")
    return country if isinstance(country, str) and re.fullmatch(r"[A-Z]{2}", country) else None


def lookup_country(url=LOOKUP_URL, timeout=10, limit=4096):
    """Ask MirrorCache for the country (design D5): one GET, no cookies or query, at most
    limit bytes read. The address in the answer is never returned. Raises LookupFailed."""
    try:
        with urllib.request.urlopen(url, timeout=timeout) as r:  # noqa: S310 (https only)
            data = r.read(limit + 1)
    except (OSError, http.client.HTTPException) as e:
        raise LookupFailed(f"Couldn't reach {LOOKUP_HOST}") from e
    if len(data) > limit:
        raise LookupFailed(f"{LOOKUP_HOST} sent an answer larger than {limit} bytes")
    return parse_myip(data)


def _read_hex(path):
    try:
        return int(Path(path).read_text().strip(), 16)
    except (OSError, ValueError):
        return None


def nvidia_gpus(sysfs="/sys"):
    """Device IDs of NVIDIA display controllers (PCI class 0x03xxxx, vendor 0x10de)."""
    out = []
    devices = Path(sysfs) / "bus/pci/devices"
    try:
        entries = sorted(devices.iterdir())
    except OSError:
        return out
    for dev in entries:
        cls, vendor, device = (_read_hex(dev / n) for n in ("class", "vendor", "device"))
        if cls is None or vendor != NVIDIA_VENDOR_ID or device is None:
            continue
        if cls >> 16 == 0x03:
            out.append(device)
    return out


def nvidia_support(sysfs="/sys"):
    """'none' (no NVIDIA display controller), 'old' (only GPUs the open G07 module doesn't
    support) or 'supported'."""
    ids = nvidia_gpus(sysfs)
    if not ids:
        return "none"
    return "supported" if any(i >= NVIDIA_MIN_DEVICE for i in ids) else "old"


# Secure Boot and the signing certificate (design D8): NVIDIA's packages blacklist nouveau
# for every kernel, and kernel-default, the default while the certificate isn't enrolled,
# has no NVIDIA module. So the NVIDIA install waits while the certificate is flagged, or
# queued (by `sudo varanus-secureboot`, which clears the flag) and not yet confirmed in
# MokManager. The window runs without root, and MokNew is mode 0600 while it waits, so it
# reads the queued list varanus-secureboot writes; root also reads MokNew itself (task 3.7).

def _efivar(sysfs, name, guid):
    """An EFI variable's data (without the 4 attribute bytes), or None."""
    try:
        return (Path(sysfs) / f"firmware/efi/efivars/{name}-{guid}").read_bytes()[4:]
    except OSError:
        return None


def secure_boot_on(sysfs="/sys"):
    data = _efivar(sysfs, "SecureBoot", EFI_GLOBAL)
    return bool(data) and data[-1] == 1


def _der(path):
    raw = Path(path).read_bytes()
    if raw.lstrip().startswith(b"-----BEGIN"):
        body = b"".join(line for line in raw.splitlines()
                        if line.strip() and not line.startswith(b"-----"))
        return base64.b64decode(body)
    return raw


def queued_certs(sysfs="/sys", certs=None):
    """Certificates in /etc/uefi/certs that wait in shim's MokNew list (queued by mokutil
    --import, enrolled on the next boot after the user confirms it in MokManager)."""
    new = _efivar(sysfs, "MokNew", SHIM_GUID)
    if not new:
        return []
    out = []
    for c in sorted(Path(certs or CERT_DIR).glob("*.crt")):
        try:
            der = _der(c)
        except (OSError, ValueError):
            continue
        if der and der in new:
            out.append(c)
    return out


def _listed(path):
    """Whether a varanus-secureboot list file names at least one path."""
    try:
        return any(line.strip() for line in Path(path).read_text().splitlines())
    except (OSError, UnicodeDecodeError):
        return False


def cert_waits(sysfs="/sys", flag=None, certs=None, queued=None):
    """'flagged', 'queued' or None: whether the NVIDIA install waits for the signing
    certificate (design D8)."""
    if Path(flag or ENROLL_FLAG).exists():
        return "flagged"
    if secure_boot_on(sysfs) and (_listed(queued or ENROLL_QUEUED)
                                  or queued_certs(sysfs, certs)):
        return "queued"
    return None


# NVIDIA's license (decisions.md "NVIDIA's license"): the window shows the EULA that NVIDIA's
# repo metadata gives its driver packages, read without root and before NVIDIA's repo is
# added. repomd.xml must carry a good signature by the pinned key, and susedata.xml.gz the
# checksum repomd.xml names. All of NVIDIA's packages carry the same text (2026-12-22).

class LicenseError(Exception):
    """NVIDIA's license text couldn't be read or checked."""


REPO_NS = "{http://linux.duke.edu/metadata/repo}"
SUSEDATA_NS = "{http://linux.duke.edu/metadata/susedata}"
LICENSE_PACKAGE_MARK = "-G07"


def _fetch(url, limit, timeout):
    try:
        with urllib.request.urlopen(url, timeout=timeout) as r:  # noqa: S310 (https only)
            data = r.read(limit + 1)
    except OSError as e:
        reason = getattr(e, "reason", e)
        raise LicenseError(f"couldn't download {url}: {reason}") from e
    if len(data) > limit:
        raise LicenseError(f"{url} is larger than {limit} bytes")
    return data


def signed_by(data, signature, keys):
    """The pinned fingerprint whose key made a good signature of data, or None.
    keys: [(fingerprint, key file)] as pinned_keys gives them."""
    with tempfile.TemporaryDirectory(prefix="varanus-firstboot-") as home:
        sig, doc = Path(home, "doc.asc"), Path(home, "doc")
        sig.write_bytes(signature)
        doc.write_bytes(data)
        for _, path in keys:
            subprocess.run(["gpg", "--homedir", home, "--batch", "--no-tty", "-q", "--import",
                            str(path)], capture_output=True, check=False)
        p = subprocess.run(["gpg", "--homedir", home, "--batch", "--no-tty", "--status-fd", "1",
                            "--verify", str(sig), str(doc)],
                           capture_output=True, text=True, check=False)
    pinned = {f for f, _ in keys}
    for line in p.stdout.splitlines():
        f = line.split()
        # [GNUPG:] VALIDSIG <signing key fpr> ... <primary key fpr>
        if len(f) > 2 and f[1] == "VALIDSIG" and f[-1].upper() in pinned:
            return f[-1].upper()
    return None


def susedata_location(repomd):
    """(href, sha256) of susedata in repomd.xml."""
    try:
        root = ET.fromstring(repomd)
    except ET.ParseError as e:
        raise LicenseError(f"repomd.xml doesn't parse: {e}") from e
    for d in root.iter(REPO_NS + "data"):
        if d.get("type") != "susedata":
            continue
        loc, ck = d.find(REPO_NS + "location"), d.find(REPO_NS + "checksum")
        if loc is not None and ck is not None and ck.get("type") == "sha256" and ck.text:
            return loc.get("href", ""), ck.text.strip().lower()
    raise LicenseError("repomd.xml names no susedata with a sha256 checksum")


def parse_license(susedata_gz):
    """The EULA of the first G07 package in susedata.xml.gz."""
    try:
        stream = gzip.GzipFile(fileobj=io.BytesIO(susedata_gz))
        for _, el in ET.iterparse(stream, events=("end",)):
            if el.tag != SUSEDATA_NS + "package":
                continue
            if LICENSE_PACKAGE_MARK in el.get("name", ""):
                text = (el.findtext(SUSEDATA_NS + "eula") or "").strip("\n").rstrip()
                if text.strip():
                    return text
            el.clear()
    except (OSError, EOFError, ET.ParseError) as e:
        raise LicenseError(f"susedata.xml.gz doesn't parse: {e}") from e
    raise LicenseError(f"susedata.xml.gz has no license for a *{LICENSE_PACKAGE_MARK}* package")


def nvidia_license(url=NVIDIA_URL, data=DATA, timeout=20):
    """NVIDIA's license text from its signed repo metadata. Raises LicenseError."""
    try:
        keys = pinned_keys("nvidia", data)
    except PinError as e:
        raise LicenseError(str(e)) from e
    base = url.rstrip("/") + "/"
    repomd = _fetch(base + "repodata/repomd.xml", 1 << 20, timeout)
    sig = _fetch(base + "repodata/repomd.xml.asc", 64 << 10, timeout)
    if not signed_by(repomd, sig, keys):
        raise LicenseError("NVIDIA's repomd.xml isn't signed by the pinned NVIDIA key")
    href, sha = susedata_location(repomd)
    if href.startswith("/") or ".." in href.split("/"):
        raise LicenseError(f"repomd.xml names an odd susedata path: {href}")
    gz = _fetch(base + href, 16 << 20, timeout)
    if hashlib.sha256(gz).hexdigest() != sha:
        raise LicenseError(f"{href} doesn't match the checksum in repomd.xml")
    return parse_license(gz)
