"""Serve a synthetic GitHub release for the supplied local APK to isolated Godot tests."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import subprocess
import sys
import threading
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("apk", type=Path)
    apk = parser.parse_args().apk.resolve()
    digest = hashlib.sha256(apk.read_bytes()).hexdigest()
    version = max(2, int(subprocess.check_output(["apkanalyzer", "manifest", "version-code", apk], text=True)))
    tag = "v1.0.1"
    release = {"draft": False, "prerelease": False, "tag_name": tag, "assets": [{
        "name": "EDILAS.apk", "label": f"android-v{version}", "size": apk.stat().st_size, "digest": "sha256:" + digest,
        "browser_download_url": f"https://github.com/fixture/game/releases/download/{tag}/EDILAS.apk"}]}

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path in ("/paced", "/stall"):
                self.send_response(200)
                self.send_header("Content-Length", str(126 * 4096))
                self.end_headers()
                for chunk in range(126):
                    if chunk:
                        time.sleep(1)
                    try:
                        self.wfile.write(b"x" * 4096)
                        self.wfile.flush()
                    except (BrokenPipeError, ConnectionResetError):
                        return
                    if self.path == "/stall":
                        time.sleep(36)
                        return
                return
            if self.path == "/redirect":
                self.send_response(302)
                self.send_header("Location", "https://release-assets.githubusercontent.com/fixture")
                self.end_headers()
                return
            if self.path == "/apk":
                self.send_response(200)
                self.send_header("Content-Length", str(apk.stat().st_size))
                self.end_headers()
                with apk.open("rb") as source:
                    shutil.copyfileobj(source, self.wfile)
                return
            responses = {"/release": json.dumps(release).encode(), "/ok": b"hello",
                         "/bad": b"wrong", "/large": b"oversize"}
            if self.path not in responses:
                self.send_error(404)
                return
            body = responses[self.path]
            self.send_response(200)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    with ThreadingHTTPServer(("127.0.0.1", 0), Handler) as server:
        threading.Thread(target=server.serve_forever, daemon=True).start()
        port = str(server.server_port)
        env = dict(os.environ, EDILAS_TEST_HTTP_PORT=port, EDILAS_FIXTURE_URL="http://127.0.0.1:" + port,
                   EDILAS_FIXTURE_VERSION=str(version))
        try:
            return subprocess.call([sys.executable, str(Path(__file__).with_name("verify.py")),
                                    "--jobs", "1", "--only", "updater/test_release_http",
                                    "updater/test_download_http", "updater/test_download_timing"], env=env)
        finally:
            server.shutdown()


if __name__ == "__main__":
    sys.exit(main())
