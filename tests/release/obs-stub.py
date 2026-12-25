#!/usr/bin/python3 -I
# SPDX-License-Identifier: MIT
# A stand-in OBS API for tests/release/obs-release-test.sh. It answers the calls
# tools/obs-release makes, in the XML shapes OBS gave on 2026-12-25 (curl of
# https://api.opensuse.org/public/build/<prj>/_result, .../<repo>/<arch>/<pkg>, /public/source/<prj>,
# and the probe's /trigger/release answers, build-out/obs-probe-release/trigger.xml).
# The state is a JSON file, read on every request so a test can rewrite it between cases:
#   {"build": {"<full project>": {"state": "published", "dirty": false,
#                                 "pkgs": {"<pkg>": {"code": "succeeded", "rpms": ["a.rpm"]}}}},
#    "token": "<the token /trigger/release accepts>"}
# Projects with build disabled (:Testing, :Release) have "pkgs" with no code: they answer in
# /public/source and the binary list, not in _result's status list. POSTs are appended to
# <state>.calls as "<project> <package> <Authorization header seen: ok|bad|none>".
# Usage: tests/release/obs-stub.py <state.json> <port>
import json
import sys
import urllib.parse
from http.server import BaseHTTPRequestHandler, HTTPServer
from xml.sax.saxutils import quoteattr

STATE, PORT = sys.argv[1], int(sys.argv[2])
REPO, ARCH = "x86_64_v3", "x86_64"


def state():
    with open(STATE) as f:
        return json.load(f)


class Stub(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def answer(self, code, body):
        data = body.encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/xml")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def missing(self):
        self.answer(404, '<status code="unknown_project">\n  <summary>not found</summary>\n</status>\n')

    def do_GET(self):
        s = state()["build"]
        parts = [urllib.parse.unquote(p) for p in urllib.parse.urlparse(self.path).path.split("/")[1:]]
        if parts[:2] == ["public", "source"] and len(parts) == 3 and parts[2] in s:
            entries = "".join(f"  <entry name={quoteattr(p)}/>\n" for p in sorted(s[parts[2]]["pkgs"]))
            return self.answer(200, f"<directory>\n{entries}</directory>\n")
        if parts[:2] != ["public", "build"] or len(parts) < 4 or parts[2] not in s:
            return self.missing()
        prj = s[parts[2]]
        if parts[3:] == ["_result"]:
            st = "".join(f"    <status package={quoteattr(p)} code={quoteattr(v['code'])}/>\n"
                         for p, v in sorted(prj["pkgs"].items()) if v.get("code"))
            dirty = ' dirty="true"' if prj.get("dirty") else ""
            head = (f'  <result project={quoteattr(parts[2])} repository="{REPO}" arch="{ARCH}" '
                    f'code={quoteattr(prj["state"])} state={quoteattr(prj["state"])}{dirty}')
            body = f"{head}>\n{st}  </result>\n" if st else f"{head}/>\n"
            return self.answer(200, f'<resultlist state="0">\n{body}</resultlist>\n')
        if parts[3:5] == [REPO, ARCH] and len(parts) == 6 and parts[5] in prj["pkgs"]:
            files = ["_buildenv", "_statistics", "rpmlint.log"] + prj["pkgs"][parts[5]]["rpms"]
            files.append(f"{parts[5]}-0-0.src.rpm")
            b = "".join(f'  <binary filename={quoteattr(f)} size="1" mtime="1"/>\n' for f in files)
            return self.answer(200, f"<binarylist>\n{b}</binarylist>\n")
        return self.missing()

    def do_POST(self):
        u = urllib.parse.urlparse(self.path)
        qs = urllib.parse.parse_qs(u.query)
        auth = self.headers.get("Authorization")
        seen = "none" if auth is None else ("ok" if auth == f"Token {state()['token']}" else "bad")
        with open(STATE + ".calls", "a") as f:
            f.write(f"{qs.get('project', ['-'])[0]} {qs.get('package', ['-'])[0]} {seen}\n")
        if u.path != "/trigger/release":
            return self.missing()
        if seen != "ok":
            return self.answer(403, '<status code="permission_denied">\n  <summary>No valid token found</summary>\n</status>\n')
        self.answer(200, '<status code="ok">\n  <summary>Ok</summary>\n</status>\n')


HTTPServer(("127.0.0.1", PORT), Stub).serve_forever()
