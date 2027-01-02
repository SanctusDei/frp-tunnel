"""管理 frpc 代理。"""
import argparse
import os
import re
from pathlib import Path

try:
    import tomllib
except ImportError:
    raise SystemExit("管理配置需要 Python 3.11 或更高版本")

ROOT = Path(__file__).resolve().parent
CONFIG = ROOT / "client/config"
PROXIES = CONFIG / "proxies"


def port(value):
    number = int(value)
    if not 1 <= number <= 65535:
        raise argparse.ArgumentTypeError("端口范围为 1–65535")
    return number


def read_config(path):
    with path.open("rb") as f:
        return tomllib.load(f)


def proxies():
    for path in [CONFIG / "frpc.toml", *sorted(PROXIES.glob("*.toml"))]:
        for proxy in read_config(path).get("proxies", []):
            yield path, proxy


def show_proxies(args):
    found = False
    for path, proxy in proxies():
        if args.name is not None and proxy["name"] != args.name:
            continue
        name = proxy["name"]
        kind = proxy.get("type", "tcp")
        remote = proxy.get("remotePort", "-")
        local = f"{proxy.get('localIP', '127.0.0.1')}:{proxy.get('localPort', '-')}"
        if args.detail:
            print(f"代理 {name} ({kind})\n  公网端口 {remote} → {local}\n  文件 {path.relative_to(ROOT)}")
        else:
            if not found:
                print(f"{'NAME':20} {'TYPE':8} {'REMOTE':8} LOCAL")
            print(f"{name:20} {kind:8} {remote!s:8} {local}")
        found = True
    if not found:
        if args.name is not None:
            raise ValueError(f"未找到代理 {args.name}")
        print("暂无代理")


def add_proxy(args):
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9_-]*", args.name):
        raise ValueError("名称请用字母或数字开头，只允许字母、数字、下划线和短横线")
    target = PROXIES / f"{args.name}.toml"
    if target.exists():
        raise ValueError(f"{target.name} 已存在")

    used = set()
    for path, proxy in proxies():
        if proxy["name"] == args.name:
            raise ValueError(f"代理名称已在 {path.name} 中使用")
        if proxy.get("type", "tcp") == "tcp" and "remotePort" in proxy:
            used.add(proxy["remotePort"])

    rules = read_config(ROOT / "server/config/frps.toml").get("allowPorts", [])

    def allowed(number):
        return not rules or any(
            rule["single"] == number if "single" in rule
            else rule["start"] <= number <= rule["end"]
            for rule in rules
        )

    remote = args.remote
    if remote is None:
        remote = next((n for n in range(18000, 18100) if n not in used and allowed(n)), None)
        if remote is None:
            raise ValueError("18000–18099 无可用端口，请手动指定公网端口")
    if remote in used:
        raise ValueError(f"公网 TCP 端口 {remote} 已在本地配置中使用")
    if not allowed(remote):
        raise ValueError(f"公网端口 {remote} 不在 server/config/frps.toml 的 allowPorts 中")

    with target.open("x", encoding="utf-8") as f:
        f.write(f'''[[proxies]]
name = "{args.name}"
type = "tcp"
localIP = "{{{{ .Envs.DEMO_HOST }}}}"
localPort = {args.local}
remotePort = {remote}
''')
    print(f"已创建 {target.relative_to(ROOT)}，公网 TCP {remote} → DEMO_HOST:{args.local}", flush=True)


def remove_proxy(args):
    matches = []
    for path in PROXIES.glob("*.toml"):
        config = read_config(path)
        if any(proxy["name"] == args.name for proxy in config.get("proxies", [])):
            matches.append((path, config))

    if not matches:
        raise ValueError(f"未找到代理 {args.name}，请使用 TOML 中的 name")
    if len(matches) > 1:
        raise ValueError(f"多个文件包含代理 {args.name}，请手动检查")
    path, config = matches[0]
    if path.is_symlink() or set(config) != {"proxies"} or len(config["proxies"]) != 1:
        raise ValueError(f"{path.name} 是符号链接或包含其他配置，请手动处理")
    path.unlink()
    print(f"已删除代理 {args.name}（{path.relative_to(ROOT)}）", flush=True)


def main():
    parser = argparse.ArgumentParser(prog="./deploy.sh client", description=__doc__)
    commands = parser.add_subparsers(required=True)
    listing = commands.add_parser("list", help="列出本地代理配置")
    listing.set_defaults(run=show_proxies, detail=False, name=None)
    info = commands.add_parser("info", help="查看指定或全部代理详情")
    info.set_defaults(run=show_proxies, detail=True)
    info.add_argument("name", nargs="?", help="代理名称")
    add = commands.add_parser("add", help="新增 TCP 代理")
    add.set_defaults(run=add_proxy)
    remove = commands.add_parser("remove", help="按代理名称删除独立配置文件")
    remove.set_defaults(run=remove_proxy)
    for command in (add, remove):
        command.add_argument("name", help="代理名称（TOML 中的 name）")
        command.add_argument("--apply", action="store_true", help="操作后校验并重建客户端")
    add.add_argument("local", type=port, help="本地端口")
    add.add_argument("remote", type=port, nargs="?", help="公网端口，默认自动选择")
    args = parser.parse_args()
    try:
        args.run(args)
    except (ValueError, OSError, KeyError) as error:
        parser.error(str(error))
    if args.run is show_proxies:
        return
    if args.apply:
        os.execl(ROOT / "deploy.sh", "./deploy.sh", "client")
    print("运行 ./deploy.sh client 使配置生效。")


if __name__ == "__main__":
    main()
