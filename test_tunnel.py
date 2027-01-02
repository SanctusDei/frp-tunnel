#!/usr/bin/env python3
"""通过临时 HTTP 服务或已有 HTTP 服务验证指定 TCP 代理，仅依赖 Python 3.11+ 标准库。"""

import argparse
import ipaddress
import os
import re
import secrets
import socket
import subprocess
import sys
import threading
from proxy import proxies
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


def mapping(name):
    matches = [proxy for _, proxy in proxies() if proxy["name"] == name]
    if len(matches) != 1:
        raise ValueError(f"代理 {name} 不存在或重名，请运行 ./deploy.sh client list")
    proxy = matches[0]
    if proxy.get("type", "tcp") != "tcp":
        raise ValueError("仅支持 TCP 代理")
    for key in ("localPort", "remotePort"):
        if type(proxy.get(key)) is not int or not 1 <= proxy[key] <= 65535:
            raise ValueError(f"代理 {name} 的 {key} 无效")
    return proxy


def fetch(host, port, path, limit):
    conn = HTTPConnection(host, port, timeout=5)
    try:
        conn.request("GET", path, headers={"Cache-Control": "no-cache"})
        response = conn.getresponse()
        if response.status != 200:
            raise ValueError(f"HTTP {response.status}，预期 200")
        body = response.read(limit + 1)
        if len(body) > limit:
            raise ValueError("响应过大，请选择简短的健康检查路径")
        return body
    finally:
        conn.close()


def check(host, port, expected):
    if fetch(host, port, "/", len(expected)) != expected:
        raise ValueError("响应内容与本次测试标识不一致")


def check_existing(bind, local, host, remote, path):
    def probe(label, address, port):
        try:
            body = fetch(address, port, path, 1024 * 1024)
            if not body:
                raise ValueError("响应为空")
        except (OSError, HTTPException, ValueError) as exc:
            print(f"FAIL  {label} {address}:{port} {exc}", flush=True)
            return None
        print(f"{label} HTTP 200", flush=True)
        return body

    expected = probe("本地", bind, local)
    if host:
        route_hint(host)
        actual = probe("公网入口", host, remote)
        if actual is None:
            print("请检查 frpc 登录及代理注册日志、ECS 入站规则和代理分流。")
    if expected is None:
        print("请确认本地服务可访问，--http 指定的路径应返回 HTTP 200 和非空正文。")
        return 1
    if host:
        if actual is None:
            return 1
        if actual != expected:
            raise ValueError("入口与本地的响应正文不同，请检查映射或选择内容稳定的路径")
        print("PASS  入口和本地均返回 HTTP 200，正文一致")
    return 0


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
    parser.add_argument("name", nargs="?", default="demo", help="代理名称，默认 demo")
    parser.add_argument("--http", metavar="路径", help="对比已有 HTTP 服务的响应，例如 --http /health")
    parser.add_argument("--bind", help="本机回环或 Docker 网桥 IPv4")
    parser.add_argument("--server", help="ECS IP 或域名，默认读取 client/.env")
    parser.add_argument("--local", action="store_true", help="仅检查本地测试服务")
    parser.add_argument("--wait", action="store_true", help="保持运行，供其他设备访问")
    args = parser.parse_args()
    if args.http is not None:
        if args.wait or not args.http.startswith("/") or args.http.startswith("//"):
            parser.error("--http 需要以单个 / 开头的路径，不能与 --wait 同用")
    proxy = mapping(args.name)
    local, remote = proxy["localPort"], proxy["remotePort"]
    target = proxy.get("localIP", "127.0.0.1")
    if not args.bind and target != "{{ .Envs.DEMO_HOST }}":
        if "{{" in target or target == "host.docker.internal":
            parser.error("此代理使用其他后端，请用 --bind 指定本机测试地址")
        args.bind = target
    bind = ipaddress.IPv4Address(args.bind or os.getenv("FRP_TEST_GATEWAY", "127.0.0.1"))
    if bind.is_unspecified or not bind.is_private or bind.is_multicast:
        parser.error("请指定回环或内网 IPv4，不能监听全部接口")
    host = None if args.local else args.server or server_address()
    if not args.local and (not host or not re.fullmatch(r"[\w.-]+", host)):
        parser.error("请配置 client/.env 的 FRP_SERVER 或传入 --server 地址")
    print(f"代理 {args.name}，本地 {bind}:{local}，公网端口 {remote}", flush=True)
    if args.http:
        return check_existing(str(bind), local, host, remote, args.http)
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
                        hint = "检查 frps 是否监听入口端口及代理注册状态"
                    elif isinstance(exc, (ConnectionResetError, HTTPException)):
                        hint = "检查 frpc 到测试地址的连通性及代理分流"
                    else:
                        hint = "检查入口地址、端口及代理配置"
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
        sys.exit(f"FAIL  测试无法完成：{error}")
