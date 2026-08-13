#!/usr/bin/env python3
"""Minimal streamable-HTTP MCP server. Fixture for the H-1 / C-4 spike only."""
import json
from http.server import BaseHTTPRequestHandler, HTTPServer

TOOL = {
    "name": "hib_ping",
    "description": "Returns a fixed string proving the host bridge works.",
    "inputSchema": {"type": "object", "properties": {}},
}


class Handler(BaseHTTPRequestHandler):
    def _send(self, obj, code=200):
        body = json.dumps(obj).encode() if obj is not None else b""
        self.send_response(code)
        if body:
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
        self.send_header("Mcp-Session-Id", "hib-spike-session")
        self.end_headers()
        if body:
            self.wfile.write(body)

    def do_POST(self):
        n = int(self.headers.get("Content-Length", 0))
        req = json.loads(self.rfile.read(n) or b"{}")
        method, rid = req.get("method"), req.get("id")
        print(f"[mcp] {method}", flush=True)

        if rid is None:  # notification
            self._send(None, 202)
            return

        if method == "initialize":
            result = {
                "protocolVersion": req.get("params", {}).get("protocolVersion", "2025-06-18"),
                "capabilities": {"tools": {"listChanged": False}},
                "serverInfo": {"name": "hib-host-bridge", "version": "0.0.1"},
            }
        elif method == "tools/list":
            result = {"tools": [TOOL]}
        elif method == "tools/call":
            result = {"content": [{"type": "text", "text": "pong-from-host"}], "isError": False}
        elif method == "ping":
            result = {}
        else:
            self._send({"jsonrpc": "2.0", "id": rid,
                        "error": {"code": -32601, "message": f"no method {method}"}})
            return

        self._send({"jsonrpc": "2.0", "id": rid, "result": result})

    def do_GET(self):
        self._send(None, 405)

    def do_DELETE(self):
        self._send(None, 200)

    def log_message(self, *a):
        pass


if __name__ == "__main__":
    print("[mcp] listening on 127.0.0.1:18777/mcp", flush=True)
    HTTPServer(("127.0.0.1", 18777), Handler).serve_forever()
