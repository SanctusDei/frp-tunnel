"""管理本地 frps.toml 的 allowPorts 白名单。"""

import argparse
import os
import re
import tempfile
from pathlib import Path
from itertools import groupby

from proxy import ROOT, tomllib

SERVER = ROOT / "server/config/frps.toml"


def interval(start, end):
    if not 1 <= start <= end <= 65535:
        raise ValueError("端口须在 1–65535 之间，起始值不能大于结束值")
    return range(start, end + 1)


def parse_ports(values):
    ports = set()
    for value in values:
        start, _, end = value.partition("-")
        ports.update(interval(int(start), int(end) if "-" in value else int(start)))
    return ports


def configured_ports(config):
    ports = set()
    for rule in config.get("allowPorts", []):
        if set(rule) == {"single"}:
            ports.update(interval(rule["single"], rule["single"]))
        elif set(rule) == {"start", "end"}:
            ports.update(interval(rule["start"], rule["end"]))
        else:
            raise ValueError("无法识别 allowPorts 条目")
    return ports


def ranges(ports):
    for _, group in groupby(enumerate(sorted(ports)), lambda item: item[1] - item[0]):
        values = [value for _, value in group]
        yield values[0], values[-1]


def save(source, config, ports):
    if SERVER.is_symlink():
        raise ValueError("请使用普通文件作为 frps.toml")
    rules = [
        {"single": a} if a == b else {"start": a, "end": b} for a, b in ranges(ports)
    ]
    lines = [
        "    { " + ", ".join(f"{k} = {v}" for k, v in rule.items()) + " },"
        for rule in rules
    ]
    updated, count = re.subn(
        r"(?m)^([ \t]*allowPorts[ \t]*=[ \t]*)\[[^\]#]*\]",
        lambda m: m[1] + "[\n" + "\n".join(lines) + "\n]",
        source,
    )
    if count != 1 or tomllib.loads(updated) != {**config, "allowPorts": rules}:
        raise ValueError("仅支持无内部注释的 allowPorts 内联表数组，请手动编辑")
    with tempfile.TemporaryDirectory(dir=SERVER.parent) as directory:
        temp = Path(directory) / SERVER.name
        temp.write_text(updated, encoding="utf-8")
        temp.chmod(SERVER.stat().st_mode & 0o777)
        temp.replace(SERVER)


def main():
    parser = argparse.ArgumentParser(prog="./deploy.sh server", description=__doc__)
    commands = parser.add_subparsers(dest="action", required=True)
    commands.add_parser("list", help="查看允许的端口")
    info = commands.add_parser("info", help="查看监听端口及白名单，或查询端口")
    info.add_argument("port", nargs="?", type=int)
    for action in ("add", "remove"):
        command = commands.add_parser(
            action, help="添加端口" if action == "add" else "移除端口"
        )
        command.add_argument("ports", nargs="+", help="例如 8080 9000-9010")
        command.add_argument("--apply", action="store_true", help="校验并重建服务端")
    args = parser.parse_args()
    try:
        source = SERVER.read_text(encoding="utf-8")
        config = tomllib.loads(source)
        ports = configured_ports(config)
        if args.action in ("list", "info"):
            if args.action == "info":
                print("服务端监听端口", config.get("bindPort", 7000))
                if args.port is not None:
                    interval(args.port, args.port)
                    print(
                        args.port,
                        "允许" if not ports or args.port in ports else "不允许",
                    )
                    return
            print(
                "允许的代理端口",
                ", ".join(str(a) if a == b else f"{a}-{b}" for a, b in ranges(ports))
                or "未限制",
            )
            return

        values = args.ports[1:] if args.ports[0] == "port" else args.ports
        if not values or not ports:
            raise ValueError("请提供端口，并确保 frps.toml 已配置非空 allowPorts")
        requested = parse_ports(values)
        new = ports | requested if args.action == "add" else ports - requested
        if not new:
            raise ValueError("清空白名单会解除端口限制，已拒绝操作")
        if new == ports:
            print("白名单无变化，跳过部署。")
            return
        save(source, config, new)
    except (ValueError, TypeError, OSError) as error:
        parser.error(str(error))
    print("已更新 server/config/frps.toml", flush=True)
    if args.apply:
        os.execl(ROOT / "deploy.sh", "./deploy.sh", "server")
    print("运行 ./deploy.sh server 使配置生效。")


if __name__ == "__main__":
    main()
