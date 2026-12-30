#!/usr/bin/python3 -I
# SPDX-License-Identifier: MIT
"""Smoke test of varanus-firstboot's window (add-first-boot-helper task 3.3, design D1, D2)
with QT_QPA_PLATFORM=offscreen and a fake root helper: --autostart rules, the codecs offer,
failure texts, the NVIDIA license checkbox, the restart message, and the NVIDIA install
waiting for the signing certificate under Secure Boot (design D8), and the time zone offer
(add-timezone-offer task 3.3, design D5, D6). State, admin check, license download, zone
tables, the country lookup and the root command are replaced; nothing runs as root and
nothing goes to the network.
Needs PyQt6. In a throwaway Tumbleweed container, from the repo root:
  docker run --rm --security-opt label=disable -v "$PWD:/w:ro" opensuse/tumbleweed bash -c \
    'zypper -n -q in python313-PyQt6 gpg2 >/dev/null && \
     QT_QPA_PLATFORM=offscreen python3 -I /w/tests/varanus-firstboot/ui-test.py -v'
"""
import importlib.machinery
import importlib.util
import json
import os
import shutil
import sys
import tempfile
import time
import unittest
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "firstboot"))
import varanus_firstboot as vf  # noqa: E402

from PyQt6.QtWidgets import QApplication  # noqa: E402

_loader = importlib.machinery.SourceFileLoader("fb_window", str(REPO / "firstboot/varanus-firstboot"))
_spec = importlib.util.spec_from_loader("fb_window", _loader)
fb = importlib.util.module_from_spec(_spec)
_loader.exec_module(fb)

APP = QApplication.instance() or QApplication([sys.argv[0]])
LICENSE = "           License For Customer Use of NVIDIA Software\n\nIMPORTANT NOTICE"

# Fake root helper: records its arguments, prints what FAKE_PLAN says, exits with its code.
FAKE = r'''
import json, os, sys
with open(os.environ["FAKE_ARGS"], "a") as f:
    f.write(json.dumps(sys.argv[1:]) + "\n")
plan = json.loads(os.environ["FAKE_PLAN"])
for line in plan["lines"]:
    print(line, flush=True)
sys.exit(plan["code"])
'''


def state(codecs=False, nvidia="none", cert=None, timezone=None):
    return {"codecs": codecs, "nvidia": nvidia, "cert": cert, "timezone": timezone}


BERLIN = {"default": "Europe/Berlin", "current": "Europe/Berlin"}
ZONES = ["America/Chicago", "America/New_York", "Europe/Berlin", "Europe/Copenhagen",
         "Pacific/Honolulu", "UTC"]
ZONE_ROWS = [("DE", "Europe/Berlin", "most of Germany"), ("DK", "Europe/Copenhagen", ""),
             ("US", "America/New_York", "Eastern (most areas)"),
             ("US", "America/Chicago", "Central (most areas)"),
             ("US", "America/Denver", "Mountain (most areas)"),   # not in ZONES: dropped
             ("US", "Pacific/Honolulu", "Hawaii")]
COUNTRIES = {"DE": "Germany", "DK": "Denmark", "US": "United States"}


class Base(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.tmp)
        self.fake = self.tmp / "fake-root"
        self.fake.write_text(FAKE)
        self.args = self.tmp / "args"
        self.next_state = state()
        self.patch(os.environ, "XDG_CONFIG_HOME", str(self.tmp / "config"))
        self.patch(os.environ, "FAKE_ARGS", str(self.args))
        self.plan(0, [":: done"])
        self.patch(fb, "ROOT_CMD", [sys.executable, "-I", str(self.fake)])
        self.patch(fb, "is_admin", lambda: True)
        self.patch(fb, "read_state", lambda: self.next_state)
        self.patch(fb, "load_license", lambda: LICENSE)
        self.patch(fb, "load_zones", lambda: list(ZONES))
        self.patch(fb, "load_zone_tab", lambda: list(ZONE_ROWS))
        self.patch(fb, "load_countries", lambda: dict(COUNTRIES))
        self.lookups = []
        self.answer = lambda: "US"
        self.patch(fb, "lookup", lambda: self.lookups.append(1) or self.answer())

    def patch(self, obj, name, value):
        if obj is os.environ:
            old = os.environ.get(name)
            os.environ[name] = value
            self.addCleanup(lambda: os.environ.pop(name, None) if old is None
                            else os.environ.__setitem__(name, old))
            return
        old = getattr(obj, name)
        setattr(obj, name, value)
        self.addCleanup(setattr, obj, name, old)

    def plan(self, code, lines):
        os.environ["FAKE_PLAN"] = json.dumps({"code": code, "lines": lines})

    def window(self, st):
        w = fb.Window(st)
        self.addCleanup(w.deleteLater)
        w.show()
        return w

    def wait(self, cond, timeout=15):
        end = time.monotonic() + timeout
        while not cond():
            if time.monotonic() > end:
                self.fail("timed out")
            APP.processEvents()
            time.sleep(0.01)

    def run_helper(self, w, button):
        self.assertTrue(button.isEnabled())
        button.click()
        self.assertIsNotNone(w.running)
        self.assertFalse(w.close_button.isEnabled(), "Close is off while the helper runs")
        self.wait(lambda: w.running is None)

    def calls(self):
        if not self.args.exists():
            return []
        return [json.loads(ln) for ln in self.args.read_text().splitlines()]


class Autostart(Base):
    def test_not_admin_exits_before_reading_state(self):
        self.patch(fb, "is_admin", lambda: False)
        read = []
        ok, _ = fb.should_open(True, lambda: read.append(1) or state())
        self.assertFalse(ok)
        self.assertEqual(read, [])

    def test_not_admin_main_opens_no_window(self):
        self.patch(fb, "is_admin", lambda: False)
        before = len(APP.topLevelWidgets())
        self.assertEqual(fb.main(["--autostart"]), 0)
        self.assertEqual(len(APP.topLevelWidgets()), before)

    def test_nothing_left(self):
        for nv in ("none", "old", "set-up"):
            self.next_state = state(codecs=True, nvidia=nv)
            self.assertFalse(fb.should_open(True)[0], nv)

    def test_codecs_not_set_up_opens(self):
        self.next_state = state()
        self.assertTrue(fb.should_open(True)[0])

    def test_nvidia_left_opens(self):
        self.next_state = state(codecs=True, nvidia="offer")
        self.assertTrue(fb.should_open(True)[0])

    def test_app_menu_opens_anyway(self):
        self.patch(fb, "is_admin", lambda: False)
        self.next_state = state(codecs=True)
        self.assertTrue(fb.should_open(False)[0])

    def test_show_at_login_off(self):
        w = self.window(state())
        self.assertTrue(w.show_box.isChecked(), "on by default")
        w.show_box.setChecked(False)
        self.assertIn("autostart=false", fb.config_path().read_text())
        self.assertFalse(fb.should_open(True)[0])
        self.assertTrue(fb.should_open(False)[0], "the app menu still starts it")
        w.show_box.setChecked(True)
        self.assertTrue(fb.should_open(True)[0])
        self.assertEqual(fb.config_path().read_text().count("autostart="), 1)


class Codecs(Base):
    def test_offer_shown(self):
        w = self.window(state())
        self.assertFalse(w.codecs_button.isHidden())
        self.assertTrue(w.codecs_button.isEnabled())
        self.assertIn("Packman", w.codecs_text.text())
        self.assertTrue(w.nvidia_box.isHidden(), "no NVIDIA GPU: NVIDIA not mentioned")

    def test_set_up_has_no_button(self):
        w = self.window(state(codecs=True))
        self.assertTrue(w.codecs_button.isHidden())
        self.assertIn("set up", w.codecs_text.text())

    def test_success_with_mirror(self):
        w = self.window(state())
        w.mirror.setCurrentIndex(w.mirror.findData("aachen"))
        self.next_state = state(codecs=True)
        self.plan(0, [":: Adding Packman Essentials", ":: Codecs are set up"])
        self.run_helper(w, w.codecs_button)
        self.assertEqual(self.calls(), [["codecs", "--mirror", "aachen"]])
        self.assertEqual(w.codecs_status.text(), fb.CODECS_DONE)
        self.assertTrue(w.codecs_button.isHidden())
        self.assertIn(":: Codecs are set up", w.log.toPlainText())

    def test_no_network(self):
        w = self.window(state())
        self.plan(vf.EXIT_NETWORK, [":: Reading Packman Essentials",
                                    "!! couldn't reach ftp.fau.de"])
        self.run_helper(w, w.codecs_button)
        text = w.codecs_status.text()
        self.assertIn("Codecs weren't set up: couldn't reach ftp.fau.de.", text)
        self.assertIn("network", text)
        self.assertIn("next login", text)
        self.assertFalse(w.codecs_button.isHidden(), "the offer stays")
        self.assertTrue(w.codecs_button.isEnabled())
        self.assertIn("!! couldn't reach ftp.fau.de", w.log.toPlainText())
        self.assertTrue(fb.should_open(True)[0], "opens again at the next login")

    def test_auth_canceled(self):
        w = self.window(state())
        self.plan(126, ["Error executing command as another user: Request dismissed"])
        self.run_helper(w, w.codecs_button)
        self.assertIn("canceled", w.codecs_status.text())
        self.assertIn("Nothing was changed", w.codecs_status.text())
        self.assertTrue(w.codecs_button.isEnabled())

    def test_no_reason_line(self):
        w = self.window(state())
        self.plan(vf.EXIT_SOLVER, ["Problem: nothing provides libfoo"])
        self.run_helper(w, w.codecs_button)
        self.assertIn("dependency problem", w.codecs_status.text())
        self.assertIn("The log shows zypper's message.", w.codecs_status.text())

    # openspec change explain-codecs-solver-failure: Packman lags a Tumbleweed library.
    def test_packman_behind(self):
        w = self.window(state())
        self.plan(vf.EXIT_PACKMAN_BEHIND, [
            "Problem: 1: nothing provides 'libcodec2.so.1.2()(64bit)' needed by the to be "
            "installed libavcodec62-8.1.3-1699.12.pm.6.x86_64",
            "!! Packman's codecs need libcodec2.so.1.2, which no enabled repository provides"])
        self.run_helper(w, w.codecs_button)
        text = w.codecs_status.text()
        self.assertIn("Codecs weren't set up: Packman's codecs need libcodec2.so.1.2", text)
        self.assertIn("Nothing was installed.", text)
        self.assertIn("hasn't rebuilt its codecs for this Tumbleweed yet", text)
        self.assertIn("try again in a day or two", text)
        self.assertNotIn("The log shows zypper's message", text)
        self.assertIn("next login", text)
        self.assertTrue(w.codecs_button.isEnabled())
        self.assertTrue(fb.should_open(True)[0], "opens again at the next login")

    def test_packman_behind_no_reason_line(self):
        w = self.window(state())
        self.plan(vf.EXIT_PACKMAN_BEHIND, ["Problem: 1: nothing provides 'libfoo.so.1'"])
        self.run_helper(w, w.codecs_button)
        text = w.codecs_status.text()
        self.assertIn("a library no enabled repository provides", text)
        self.assertIn("try again in a day or two", text)

    def test_helper_missing(self):
        self.patch(fb, "ROOT_CMD", [str(self.tmp / "no-such-program")])
        w = self.window(state())
        self.run_helper(w, w.codecs_button)
        self.assertIn("couldn't start", w.codecs_status.text())
        self.assertTrue(w.close_button.isEnabled())


class Nvidia(Base):
    def ready(self, st=None):
        w = self.window(st or state(codecs=True, nvidia="offer"))
        self.wait(lambda: w.license_ok or w.license.toPlainText())
        return w

    def test_button_off_until_accepted(self):
        w = self.ready()
        self.assertEqual(w.license.toPlainText(), LICENSE)
        self.assertTrue(w.accept_box.isEnabled())
        self.assertFalse(w.accept_box.isChecked())
        self.assertFalse(w.nvidia_button.isEnabled())
        w.run_nvidia()  # not even a direct call starts it
        self.assertIsNone(w.running)
        self.assertEqual(self.calls(), [])
        w.accept_box.setChecked(True)
        self.assertTrue(w.nvidia_button.isEnabled())
        w.accept_box.setChecked(False)
        self.assertFalse(w.nvidia_button.isEnabled())

    def test_accepted_passes_flag_restart_only(self):
        w = self.ready()
        w.accept_box.setChecked(True)
        self.next_state = state(codecs=True, nvidia="set-up")
        self.run_helper(w, w.nvidia_button)
        self.assertEqual(self.calls(), [["nvidia", "--accept-license"]])
        text = w.nvidia_status.text()
        self.assertEqual(text, fb.NVIDIA_DONE)
        self.assertNotIn("varanus-secureboot", text)
        # The line under the box's own "is installed" text doesn't say it again (VM, 2026-12-23).
        self.assertNotIn("installed", text)
        self.assertIn("installed", w.nvidia_text.text())
        self.assertTrue(w.nvidia_button.isHidden())

    def waiting(self, cert):
        loads = []
        self.patch(fb, "load_license", lambda: loads.append(1) or LICENSE)
        w = self.window(state(codecs=True, nvidia="offer", cert=cert))
        APP.processEvents()
        time.sleep(0.2)
        APP.processEvents()
        self.assertFalse(w.nvidia_box.isHidden())
        for x in (w.license, w.accept_box, w.nvidia_button):
            self.assertTrue(x.isHidden())
        self.assertFalse(w.nvidia_button.isEnabled())
        w.run_nvidia()  # not even a direct call starts it
        self.assertIsNone(w.running)
        self.assertEqual(self.calls(), [])
        self.assertEqual(loads, [], "the license isn't downloaded while the install waits")
        return w.nvidia_text.text()

    def test_cert_flagged_waits(self):
        text = self.waiting("flagged")
        self.assertIn("sudo varanus-secureboot", text)
        self.assertIn("Varanus Setup offers NVIDIA's driver at the next login", text)

    def test_cert_queued_waits(self):
        text = self.waiting("queued")
        self.assertIn("Restart the computer and confirm the enrollment", text)
        self.assertNotIn("sudo varanus-secureboot", text)

    def test_cert_waits_still_opens_at_login(self):
        ok, _ = fb.should_open(True, lambda: state(codecs=True, nvidia="offer", cert="flagged"))
        self.assertTrue(ok)

    def test_helper_refuses_for_cert(self):
        w = self.ready()
        w.accept_box.setChecked(True)
        # flagged between the window's start and the click
        self.next_state = state(codecs=True, nvidia="offer", cert="flagged")
        self.plan(vf.EXIT_CERT, ["!! Secure Boot is on and the Varanus signing certificate "
                                 "isn't enrolled yet (run sudo varanus-secureboot); nothing "
                                 "was changed"])
        self.run_helper(w, w.nvidia_button)
        self.assertIn("NVIDIA's driver wasn't installed: Secure Boot is on",
                      w.nvidia_status.text())
        self.assertIn("sudo varanus-secureboot", w.nvidia_text.text())
        self.assertTrue(w.nvidia_button.isHidden())

    def test_license_not_loaded(self):
        def fail():
            raise vf.LicenseError("couldn't download https://download.nvidia.com/x: offline")
        self.patch(fb, "load_license", fail)
        w = self.ready()
        self.assertFalse(w.license_ok)
        self.assertIn("couldn't be loaded", w.license.toPlainText())
        self.assertFalse(w.accept_box.isEnabled())
        w.accept_box.setChecked(True)
        self.assertFalse(w.nvidia_button.isEnabled())

    def test_failure_keeps_offer(self):
        w = self.ready()
        w.accept_box.setChecked(True)
        self.next_state = state(codecs=True, nvidia="offer")  # nothing changed
        self.plan(vf.EXIT_KEY, ["!! a repository is signed by a key Varanus doesn't trust"])
        self.run_helper(w, w.nvidia_button)
        text = w.nvidia_status.text()
        self.assertIn("NVIDIA's driver wasn't installed: a repository is signed", text)
        self.assertFalse(w.nvidia_button.isHidden())

    def test_old_gpu_explained(self):
        w = self.window(state(nvidia="old"))
        self.assertFalse(w.nvidia_box.isHidden())
        self.assertIn("older than NVIDIA's open driver supports", w.nvidia_text.text())
        self.assertTrue(w.nvidia_button.isHidden())
        self.assertTrue(w.license.isHidden())

    def test_close_waits_for_helper(self):
        w = self.ready()
        w.accept_box.setChecked(True)
        self.plan(0, [])
        w.nvidia_button.click()
        self.assertFalse(w.close())
        self.wait(lambda: w.running is None)
        self.assertTrue(w.close())


class TimeZone(Base):
    def offer(self, st=None):
        w = self.window(st or state(codecs=True, timezone=dict(BERLIN)))
        self.next_state = state(codecs=True, timezone=dict(BERLIN))   # unchanged by default
        return w

    def detect(self, w):
        self.assertTrue(w.tz_detect.isEnabled())
        w.tz_detect.click()
        self.wait(lambda: not w.detecting)

    def test_hidden_without_offer(self):
        w = self.window(state())
        self.assertTrue(w.tz_box.isHidden())

    def test_offer_shown(self):
        w = self.offer()
        self.assertFalse(w.tz_box.isHidden())
        self.assertIn("Current time zone: Europe/Berlin (the installer's default)",
                      w.tz_text.text())
        self.assertEqual(w.selected_zone(), "Europe/Berlin")
        self.assertEqual(w.tz_combo.count(), len(ZONES))
        self.assertEqual(w.tz_server.text(), "Asks download.opensuse.org for your country")
        self.assertTrue(w.tz_set.isEnabled())
        self.assertTrue(w.tz_keep.isEnabled())
        self.assertLess(w.main.indexOf(w.tz_box), w.main.indexOf(w.codecs_box), "comes first")

    def test_no_lookup_before_click(self):
        self.offer()
        APP.processEvents()
        time.sleep(0.2)
        APP.processEvents()
        self.assertEqual(self.lookups, [])

    def test_detect_one_zone(self):
        w = self.offer()
        self.answer = lambda: "DK"
        self.detect(w)
        self.assertEqual(self.lookups, [1])
        self.assertEqual(w.selected_zone(), "Europe/Copenhagen")
        self.assertEqual(w.tz_combo.count(), len(ZONES), "one zone: the full list stays")
        self.assertIn("Detected: Denmark", w.tz_status.text())
        self.assertEqual(self.calls(), [], "Detect starts no root command")

    def test_detect_several_zones(self):
        w = self.offer()
        self.detect(w)
        items = [w.tz_combo.itemText(i) for i in range(w.tz_combo.count())]
        self.assertEqual(items, ["America/New_York: Eastern (most areas)",
                                 "America/Chicago: Central (most areas)",
                                 "Pacific/Honolulu: Hawaii", fb.TZ_ALL])
        self.assertEqual(w.selected_zone(), "America/New_York")
        self.assertIn("Detected: United States", w.tz_status.text())
        self.assertEqual(self.calls(), [])
        w.tz_combo.setCurrentIndex(1)
        self.assertEqual(w.selected_zone(), "America/Chicago")
        w.tz_combo.setCurrentIndex(3)
        w.tz_combo.activated.emit(3)
        self.assertEqual(w.tz_combo.count(), len(ZONES), "All zones goes back")
        self.assertEqual(w.selected_zone(), "Europe/Berlin")

    def test_detect_network_error(self):
        w = self.offer()

        def offline():
            raise vf.LookupFailed("Couldn't reach download.opensuse.org")
        self.answer = offline
        self.detect(w)
        self.assertIn("Couldn't reach download.opensuse.org", w.tz_status.text())
        self.assertEqual(w.selected_zone(), "Europe/Berlin", "selection kept")
        self.assertTrue(w.tz_set.isEnabled(), "the list still works")
        self.assertTrue(w.tz_detect.isEnabled(), "Detect can be tried again")

    def test_detect_unknown(self):
        w = self.offer()
        for answer in (lambda: None, lambda: "XX"):
            self.answer = answer
            self.detect(w)
            self.assertIn("The location is unknown", w.tz_status.text())
            self.assertEqual(w.selected_zone(), "Europe/Berlin", "selection kept")

    def test_log_has_no_address(self):
        w = self.offer()
        self.answer = lambda: vf.parse_myip(b'{"country":"US","ip":"192.0.2.7","region":"NA"}')
        self.detect(w)
        self.assertNotIn("192.0.2.7", w.log.toPlainText())
        self.assertNotIn("192.0.2.7", w.tz_status.text())
        self.assertIn("country US", w.log.toPlainText())

    def test_typed_zone(self):
        w = self.offer()
        w.tz_combo.setEditText("america/chicago")
        self.assertEqual(w.selected_zone(), "America/Chicago")
        w.tz_combo.setEditText("Nowhere/Zone")
        self.assertIsNone(w.selected_zone())
        self.assertFalse(w.tz_set.isEnabled())

    def test_set(self):
        w = self.offer()
        w.select_zone("America/Chicago")
        self.next_state = state(codecs=True)   # marker gone
        self.plan(0, [":: Setting the time zone to America/Chicago",
                      "$ timedatectl set-timezone America/Chicago"])
        self.run_helper(w, w.tz_set)
        self.assertEqual(self.calls(), [["timezone", "--set", "America/Chicago"]])
        self.assertEqual(w.tz_status.text(), "Done. The time zone is now America/Chicago.")
        self.assertEqual(w.tz_text.text(), "Time zone: America/Chicago")
        for x in (w.tz_combo, w.tz_set, w.tz_keep, w.tz_detect):
            self.assertTrue(x.isHidden())
        self.assertFalse(w.tz_box.isHidden())

    def test_set_after_detect(self):
        w = self.offer()
        self.detect(w)
        w.tz_combo.setCurrentIndex(1)
        self.run_helper(w, w.tz_set)
        self.assertEqual(self.calls(), [["timezone", "--set", "America/Chicago"]])

    def test_keep(self):
        w = self.offer()
        self.next_state = state(codecs=True)
        self.run_helper(w, w.tz_keep)
        self.assertEqual(self.calls(), [["timezone", "--keep"]])
        self.assertEqual(w.tz_status.text(), "Done. The time zone stays Europe/Berlin.")
        self.assertEqual(w.tz_text.text(), "Time zone: Europe/Berlin")

    def test_auth_canceled(self):
        w = self.offer()
        w.select_zone("America/Chicago")
        self.plan(126, ["Error executing command as another user: Request dismissed"])
        self.run_helper(w, w.tz_set)
        self.assertIn("Authentication was canceled", w.tz_status.text())
        self.assertIn("Nothing was changed", w.tz_status.text())
        self.assertTrue(w.tz_set.isEnabled(), "the offer stays")
        self.assertEqual(w.selected_zone(), "America/Chicago", "selection kept")

    def test_refused(self):
        w = self.offer()
        self.plan(vf.EXIT_ERROR, ["$ timedatectl set-timezone Europe/Berlin",
                                  "!! timedatectl set-timezone Europe/Berlin failed with exit code 1"])
        self.run_helper(w, w.tz_set)
        text = w.tz_status.text()
        self.assertIn("The time zone wasn't set: timedatectl set-timezone", text)
        self.assertIn("next login", text)

    def test_autostart_only_time_zone_left(self):
        self.next_state = state(codecs=True, timezone=dict(BERLIN))
        ok, st = fb.should_open(True)
        self.assertTrue(ok)
        self.assertEqual(vf.offers_left(st), ["timezone"])
        self.next_state = state(codecs=True, timezone={"default": "Europe/Berlin",
                                                       "current": "America/Chicago"})
        self.assertFalse(fb.should_open(True)[0], "changed elsewhere: no offer")

    def test_changed_elsewhere_shows_zone(self):
        w = self.window(state(codecs=True, timezone={"default": "Europe/Berlin",
                                                     "current": "America/Chicago"}))
        self.assertEqual(w.tz_text.text(), "Time zone: America/Chicago")
        self.assertTrue(w.tz_set.isHidden())


if __name__ == "__main__":
    unittest.main()
