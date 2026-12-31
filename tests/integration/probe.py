"""在访问者或后端网络内检查响应。"""
import http.client
import json
import sys

host, port, expected = sys.argv[1:]
conn = http.client.HTTPConnection(host, int(port), timeout=3)
conn.request("GET", "/")
response = conn.getresponse()
if response.status != 200 or json.load(response) != {"service": expected, "message": "Hello FRP"}:
    raise SystemExit("响应与基准不符")
print("HTTP 200", expected, "Hello FRP")
