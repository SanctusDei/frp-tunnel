"""只返回固定内容，避免演示时暴露工作目录。"""
import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path != "/":
            self.send_error(404)
            return
        body = json.dumps({
            "service": os.getenv("DEMO_SERVICE", "frp-demo"),
            "message": "Hello FRP",
        }).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    address = os.getenv("DEMO_BIND", "127.0.0.1")
    ThreadingHTTPServer((address, 8000), Handler).serve_forever()
