#!/usr/bin/python3
# SPDX-License-Identifier: MIT
# Fake MirrorCache for tests/installer/vendor-fallback-exp.sh (runs inside its container).
#   vendor-fallback-mirror.py STATE LOG
# STATE is a directory of small files, read on every request, so a case can switch them
# without a restart:
#   snap      the snapshot the authority serves repomd.xml of (snap1, snap2): /srv/<snap>/repo/
#   redirect  the mirror port the authority sends every other file to (8001, 8002)
#   mirrors   the ports ?mirrorlist lists, comma-separated, in priority order
# Serves:
#   :80    the authority (download.opensuse.org mapped to 127.0.0.1): repo/repodata/repomd.xml
#          itself, repo/?mirrorlist as MirrorCache's JSON list, every other file as a 302 to
#          the redirect mirror (as MirrorCache does for repodata and RPMs alike)
#   :8001  a lagging mirror: /srv/pool-lag (both snapshots' files but snap2's appdata-icons)
#   :8002  a complete mirror: /srv/pool-good
# Every request is logged as "<port> <status> <path>" to LOG.
import json
import os
import sys
import threading
import time
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit

STATE, LOG = sys.argv[1], sys.argv[2]
ROOTS = {80: None, 8001: "/srv/pool-lag", 8002: "/srv/pool-good"}
lock = threading.Lock()


def state(name):
    with open(os.path.join(STATE, name)) as f:
        return f.read().strip()


def log(port, status, path):
    with lock, open(LOG, "a") as f:
        f.write(f"{port} {status} {path}\n")


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *a, **kw):
        port = a[2].server_address[1]
        root = ROOTS[port] or f"/srv/{state('snap')}"
        super().__init__(*a, directory=root, **kw)

    def log_message(self, *a):
        pass

    def send(self, code, ctype=None, body=b"", headers=()):
        self.send_response(code)
        for k, v in headers:
            self.send_header(k, v)
        if ctype:
            self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def handle_one(self):
        port = self.server.server_address[1]
        u = urlsplit(self.path)
        if port == 80 and "mirrorlist" in u.query:
            body = json.dumps([{"prio": i, "url": f"http://127.0.0.1:{p}{u.path}"}
                               for i, p in enumerate(state("mirrors").split(","))]).encode()
            log(port, 200, self.path)
            self.send(200, "application/json;charset=UTF-8", body)
            return
        if port == 80 and not u.path.endswith("/repomd.xml"):
            log(port, 302, self.path)
            self.send(302, headers=[("Location", f"http://127.0.0.1:{state('redirect')}{u.path}")])
            return
        fpath = os.path.join(self.directory, u.path.lstrip("/"))
        log(port, 200 if os.path.isfile(fpath) else 404, self.path)
        if self.command == "HEAD":
            super().do_HEAD()
        else:
            super().do_GET()

    def do_GET(self):
        self.handle_one()

    def do_HEAD(self):
        self.handle_one()


for p in ROOTS:
    srv = ThreadingHTTPServer(("127.0.0.1", p), Handler)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
while True:
    time.sleep(3600)
