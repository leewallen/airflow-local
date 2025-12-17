#!/usr/bin/env python3
"""
Simple HTTP proxy to forward requests to Philips Hue bridge
Listens on localhost:8889, forwards to 10.0.0.129:80
Uses only built-in libraries (no dependencies)
"""
from http.server import HTTPServer, BaseHTTPRequestHandler
import urllib.request
import urllib.error
import sys

HUE_BRIDGE = "http://10.0.0.129"

class ProxyHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        try:
            url = f"{HUE_BRIDGE}{self.path}"
            req = urllib.request.Request(url)
            with urllib.request.urlopen(req, timeout=5) as response:
                status = response.status
                headers = response.headers
                content = response.read()

            self.send_response(status)
            for key, value in headers.items():
                self.send_header(key, value)
            self.end_headers()
            self.wfile.write(content)
        except urllib.error.HTTPError as e:
            self.send_response(e.code)
            self.end_headers()
            self.wfile.write(str(e).encode())
        except Exception as e:
            self.send_response(500)
            self.end_headers()
            self.wfile.write(str(e).encode())

    def do_PUT(self):
        try:
            content_length = int(self.headers.get('Content-Length', 0))
            body = self.rfile.read(content_length)

            url = f"{HUE_BRIDGE}{self.path}"
            req = urllib.request.Request(
                url,
                data=body,
                headers={"Content-Type": "application/json"},
                method="PUT"
            )
            with urllib.request.urlopen(req, timeout=5) as response:
                status = response.status
                headers = response.headers
                content = response.read()

            self.send_response(status)
            for key, value in headers.items():
                self.send_header(key, value)
            self.end_headers()
            self.wfile.write(content)
        except urllib.error.HTTPError as e:
            self.send_response(e.code)
            self.end_headers()
            self.wfile.write(str(e).encode())
        except Exception as e:
            self.send_response(500)
            self.end_headers()
            self.wfile.write(str(e).encode())

    def log_message(self, format, *args):
        print(f"[HUE PROXY] {format % args}")

if __name__ == "__main__":
    server = HTTPServer(("127.0.0.1", 8889), ProxyHandler)
    print("=" * 60)
    print("Hue Proxy listening on http://127.0.0.1:8889")
    print("Forwarding to http://10.0.0.129:80")
    print("Press Ctrl+C to stop")
    print("=" * 60)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nProxy stopped")
        sys.exit(0)
