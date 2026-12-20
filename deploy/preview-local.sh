#!/usr/bin/env bash
# Build the web export and serve it locally on :8099.
# The export is patched so it also runs over plain http (LAN / phone):
# Godot asks for a Secure Context and AudioWorklet, which plain http lacks.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-/Users/cc/Downloads/Godot.app/Contents/MacOS/Godot}"
PORT="${PORT:-8099}"
PY="${PY:-/Users/cc/.dsh/dsh-runtimes/dsh-primary-runtime/dependencies/python/bin/python3}"

echo "== build"
"$GODOT" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1
rm -rf "$PROJECT_DIR/build/web"
mkdir -p "$PROJECT_DIR/build/web"
"$GODOT" --headless --path "$PROJECT_DIR" --export-release "Web" "$PROJECT_DIR/build/web/index.html"

echo "== patch for plain-http preview"
"$PY" "$PROJECT_DIR/deploy/patch-preview.py" "$PROJECT_DIR/build/web/index.js"

echo "== serve on :$PORT"
pkill -f "serve_web.py $PROJECT_DIR/build/web" 2>/dev/null || true
if lsof -ti tcp:"$PORT" >/dev/null 2>&1; then lsof -ti tcp:"$PORT" | xargs kill -9 2>/dev/null || true; fi

"$PY" - "$PROJECT_DIR/build/web" "$PORT" > /tmp/sitawhile-preview.log 2>&1 <<'PY' &
import http.server, socketserver, sys
ROOT, PORT = sys.argv[1], int(sys.argv[2])
class Handler(http.server.SimpleHTTPRequestHandler):
    def __init__(self, *a, **kw):
        super().__init__(*a, directory=ROOT, **kw)
    def end_headers(self):
        self.send_header("Cache-Control", "no-store")
        super().end_headers()
    def guess_type(self, path):
        if path.endswith(".wasm"):
            return "application/wasm"
        return super().guess_type(path)
socketserver.TCPServer.allow_reuse_address = True
with socketserver.TCPServer(("0.0.0.0", PORT), Handler) as httpd:
    print("serving", ROOT, "on", PORT, flush=True)
    httpd.serve_forever()
PY
sleep 1
curl -s -o /dev/null -w "local:  %{http_code}\n" "http://127.0.0.1:$PORT/"
IP="$(ipconfig getifaddr en0 2>/dev/null || true)"
if [ -n "$IP" ]; then echo "LAN:    http://$IP:$PORT/"; fi
