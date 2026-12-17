"""A stand-in for the bug report relay, for testing the game without
Cloudflare, GitHub or Discord: it answers as worker.js does and writes each
report (and its screenshot) into a folder.

    python tools/bug_relay/test_relay.py <folder> [port]

then start the game with `-- --bug-relay=http://127.0.0.1:<port>/`
(default port 8787). `--fail` answers every report with 502, to test the
game keeping reports to send later.
"""
import base64
import json
import os
import sys
from http.server import BaseHTTPRequestHandler, HTTPServer

CATEGORIES = ["Gameplay", "Quests", "Classes and Spells", "Graphics",
              "Performance", "Interface", "Crash or Freeze", "Other"]

args = [a for a in sys.argv[1:] if not a.startswith("--")]
FOLDER = args[0] if args else "bug_reports"
PORT = int(args[1]) if len(args) > 1 else 8787
FAIL = "--fail" in sys.argv
os.makedirs(FOLDER, exist_ok=True)
count = [len([f for f in os.listdir(FOLDER) if f.endswith(".json")])]


class Relay(BaseHTTPRequestHandler):
    def answer(self, status, body):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        if self.headers.get("X-Game") != "ai-rpg":
            return self.answer(403, {"error": "not from the game"})
        report = json.loads(self.rfile.read(int(self.headers.get("Content-Length", 0))))
        if FAIL:
            return self.answer(502, {"error": "failing on purpose"})
        if report.get("game") != "ai-rpg" or report.get("category") not in CATEGORIES or not report.get("title"):
            return self.answer(400, {"error": "bad report"})
        count[0] += 1
        number = count[0]
        shot = report.get("screenshot", "")
        if shot:
            with open(os.path.join(FOLDER, "%d.png" % number), "wb") as f:
                f.write(base64.b64decode(shot))
            report["screenshot"] = "(%d bytes, saved as %d.png)" % (len(shot), number)
        with open(os.path.join(FOLDER, "%d.json" % number), "w", encoding="utf8", newline="\n") as f:
            json.dump(report, f, indent=1)
        print("report %d: [%s] %s" % (number, report["category"], report["title"]), flush=True)
        self.answer(200, {"number": number, "url": "http://example.invalid/issues/%d" % number})

    def log_message(self, *_):
        pass


HTTPServer(("127.0.0.1", PORT), Relay).serve_forever()
