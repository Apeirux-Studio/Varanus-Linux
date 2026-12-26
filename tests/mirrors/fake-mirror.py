#!/usr/bin/python3
# SPDX-License-Identifier: MIT
# Fake MirrorCache for tests/mirrors/slow-mirror-test.sh (runs inside its container).
#   fake-mirror.py ROOT LOG MIRRORS
# ROOT holds repo/ (repodata and RPMs). Serves:
#   :80    the "authority" (download.opensuse.org mapped to 127.0.0.1): repodata itself,
#          every .rpm as a 302 to the slow mirror (as MirrorCache sending a host to a slow
#          mirror), and repo/?mirrorlist as MirrorCache's JSON list of MIRRORS
#          (comma-separated ports, e.g. 8001,8002).
#   :8001  slow mirror, about 16 KB/s per connection
#   :8002  fast mirror
#   :8003  a second slow mirror
# Every request is logged as "<port> <path>" to LOG.
import json
import os
import sys
import threading
import time
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit

ROOT, LOG, MIRRORS = sys.argv[1], sys.argv[2], sys.argv[3]
SLOW = {8001, 8003}
lock = threading.Lock()


def log(port, path):
    with lock, open(LOG, "a") as f:
        f.write(f"{port} {path}\n")


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *a, **kw):
        super().__init__(*a, directory=ROOT, **kw)

    def log_message(self, *a):
        pass

    def do_GET(self):
        port = self.server.server_address[1]
        u = urlsplit(self.path)
        log(port, self.path)
        if port == 80 and "mirrorlist" in u.query:
            body = json.dumps([{"prio": i, "url": f"http://127.0.0.1:{p}{u.path}"}
                               for i, p in enumerate(MIRRORS.split(","))]).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json;charset=UTF-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return
        if port == 80 and u.path.endswith(".rpm"):
            self.send_response(302)
            self.send_header("Location", f"http://127.0.0.1:8001{u.path}")
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        if port in SLOW and u.path.endswith(".rpm"):
            fpath = os.path.join(ROOT, u.path.lstrip("/"))
            if not os.path.isfile(fpath):
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", "application/x-rpm")
            self.send_header("Content-Length", str(os.path.getsize(fpath)))
            self.end_headers()
            try:
                with open(fpath, "rb") as f:
                    while chunk := f.read(4096):
                        self.wfile.write(chunk)
                        self.wfile.flush()
                        time.sleep(0.25)
            except (BrokenPipeError, ConnectionResetError):
                log(port, "aborted-by-client " + u.path)
            return
        super().do_GET()


for p in (80, 8001, 8002, 8003):
    srv = ThreadingHTTPServer(("127.0.0.1", p), Handler)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
while True:
    time.sleep(3600)
