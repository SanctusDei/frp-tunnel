#!/usr/bin/env python3
"""用一次性 HTTP 响应验证 demo 代理，仅依赖 Python 3.11+ 标准库。"""

import argparse
import ipaddress
import re
import secrets
import socket
import subprocess
import sys
import threading
import tomllib
from http.client import HTTPConnection, HTTPException
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

CLIENT = Path(__file__).resolve().parent / "client"


def server_address():
    env = CLIENT / ".env"
    if env.is_file():
        for line in env.read_text().splitlines():
            match = re.fullmatch(r"""\s*(?:export\s+)?FRP_SERVER\s*=\s*['"]?([\w.-]+)['"]?\s*(?:#.*)?""", line)
            if match:
                return match[1]
    return None


def check(host, port, expected):
    conn = HTTPConnection(host, port, timeout=5)
    try:
        conn.request("GET", "/", headers={"Cache-Control": "no-cache"})
        response = conn.getresponse()
        if response.status != 200:
            raise ValueError(f"HTTP {response.status}，预期 200")
        if response.read(len(expected) + 1) != expected:
            raise ValueError("响应内容与本次测试标识不一致")
    finally:
        conn.close()


def route_hint(host):
    try:
        address = socket.gethostbyname(host)
        route = subprocess.check_output(
            ["ip", "-4", "route", "get", address], timeout=2, stderr=subprocess.DEVNULL
        ).decode()
    except (OSError, subprocess.SubprocessError):
        return
    match = re.search(r"\bdev ((?:tun|utun|tap|wg)\S*)", route)
    if match:
        print(f"提示：入口流量经过 {match[1]}，若测试失败请检查代理或 VPN 分流规则。")


def main():
    parser = argparse.ArgumentParser(prog="./deploy.sh client test", description=__doc__)
    parser.add_argument("--bind", default="127.0.0.1", help="本机回环或 Docker 网桥 IPv4")
    parser.add_argument("--server", help="ECS IP 或域名，默认读取 client/.env")
    parser.add_argument("--local", action="store_true", help="仅检查本地测试服务")
    parser.add_argument("--wait", action="store_true", help="保持运行，供其他设备访问")
    args = parser.parse_args()
    bind = ipaddress.IPv4Address(args.bind)
    if bind.is_unspecified or not bind.is_private or bind.is_multicast:
        parser.error("请指定回环或内网 IPv4，不能监听全部接口")
    host = None if args.local else args.server or server_address()
    if not args.local and (not host or not re.fullmatch(r"[\w.-]+", host)):
        parser.error("请配置 client/.env 的 FRP_SERVER 或传入 --server 地址")
    with (CLIENT / "config/proxies/demo.toml").open("rb") as f:
        proxy = tomllib.load(f)["proxies"][0]
    local, remote = proxy["localPort"], proxy["remotePort"]
    expected = f"FRP TEST OK {secrets.token_hex(16)}\n".encode()

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path != "/":
                self.send_error(404)
                return
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(expected)))
            self.end_headers()
            self.wfile.write(expected)

        def log_message(self, *args):
            pass

    print(f"本地测试地址 http://{bind}:{local}/")
    with ThreadingHTTPServer((str(bind), local), Handler) as httpd:
        threading.Thread(target=httpd.serve_forever, daemon=True).start()
        try:
            check(str(bind), local, expected)
            print("本地 HTTP 200，预期正文为", expected.decode().strip())
            result = 0
            if host:
                route_hint(host)
                print(f"正在检查 http://{host}:{remote}/", flush=True)
                try:
                    check(host, remote, expected)
                    print("PASS  指定入口返回 HTTP 200，正文与本地一致")
                except (OSError, HTTPException, ValueError) as exc:
                    if isinstance(exc, TimeoutError):
                        hint = "检查 ECS 入站规则和路由"
                    elif isinstance(exc, ConnectionRefusedError):
                        hint = "检查 frps 是否监听入口端口及 demo 注册状态"
                    elif isinstance(exc, (ConnectionResetError, HTTPException)):
                        hint = "检查 frpc 到测试地址的连通性及代理分流"
                    else:
                        hint = "检查入口地址、端口及 demo 代理配置"
                    print(f"FAIL  {exc}。{hint}。", file=sys.stderr)
                    result = 1
            if args.wait:
                print("测试服务运行中，按 Ctrl+C 停止。", flush=True)
                try:
                    threading.Event().wait()
                except KeyboardInterrupt:
                    pass
            return result
        finally:
            httpd.shutdown()


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, HTTPException, ValueError, KeyError, IndexError, OverflowError) as error:
        sys.exit(f"测试无法完成：{error}")
