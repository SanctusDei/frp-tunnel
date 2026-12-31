"""仅操作随机命名的隔离 Compose 项目，在退出时回收本轮资源。"""
import copy
import json
import os
from pathlib import Path
import secrets
import shutil
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
PROJECT = "frptest" + secrets.token_hex(6)
TOKEN = secrets.token_hex(32)
WRONG = secrets.token_hex(32)
ENV = dict(os.environ, LAB_TOKEN=TOKEN)
COMPOSE = ["docker", "compose", "-p", PROJECT]


def require(condition, message):
    if not condition:
        raise RuntimeError(message)


def run(args, check=True):
    result = subprocess.run(args, env=ENV, capture_output=True, text=True, timeout=120)
    output = result.stdout + result.stderr
    require(TOKEN not in output and WRONG not in output, "检测到凭据输出")
    if check and result.returncode:
        raise RuntimeError(f"{args[:2]} 失败: {result.stderr[-350:]}")
    return result


def dc(*args, check=True):
    return run([*COMPOSE, *args], check)


def passed(number, evidence):
    print(f"TC-{number:02} PASS {evidence}", flush=True)


def wait_for(test, description):
    deadline = time.monotonic() + 55
    while time.monotonic() < deadline:
        if test():
            return
        time.sleep(1)
    raise RuntimeError("超时: " + description)


def probe(port=18000, expected="frp-demo"):
    return dc("exec", "-T", "visitor", "python", "/probe.py", "frps",
              str(port), expected, check=False).returncode == 0


def ready():
    wait_for(probe, "入口未恢复")


def check_log(service, pattern):
    wait_for(lambda: pattern in dc("logs", "--no-color", service).stdout, pattern)


def inspect(service, field):
    cid = dc("ps", "-q", service).stdout.strip()
    require(bool(cid), service + " 未运行")
    return run(["docker", "inspect", "-f", "{{" + field + "}}", cid]).stdout.strip()


def configuration(folder):
    # 通过 Compose 解析相对挂载路径。磁盘上的模型只保留变量引用。
    base = ROOT / "tests/integration/compose.yaml"
    result = subprocess.run([*COMPOSE, "-f", base, "config", "--format", "json"],
                            capture_output=True, text=True, env=ENV, check=True)
    model = json.loads(result.stdout)
    services = model["services"]
    services["frps"].pop("ports")
    for side, name in (("server", "frps"), ("client", "frpc")):
        directory = folder / side
        shutil.copytree(ROOT / side / "config", directory)
        services[name]["volumes"] = [f"{directory}:/etc/frp:ro"]
        services[name]["environment"]["FRP_TOKEN"] = "${LAB_TOKEN}"
    services["other"] = copy.deepcopy(services["demo"])
    services["other"]["environment"]["DEMO_SERVICE"] = "second"
    return model


def test(folder, model):
    path = folder / "compose.json"
    services = model["services"]
    proxies = folder / "client/proxies"
    extra = proxies / "second.toml"
    original = (proxies / "demo.toml").read_text()

    def save():
        content = json.dumps(model)
        require(TOKEN not in content and WRONG not in content, "配置含明文")
        path.write_text(content)

    def update(port):
        extra.write_text(original.replace('"demo"', '"second"').replace(
            "{{ .Envs.DEMO_HOST }}", "other").replace("18000", str(port)))
        dc("restart", "frpc")

    def version(tag):
        for name in ("frpc", "frps"):
            services[name]["image"] = f"fatedier/{name}:{tag}"
        save()
        dc("up", "-d", "frps", "frpc")
        ready()
        for name in ("frpc", "frps"):
            require(inspect(name, ".Config.Image") == services[name]["image"], "版本不匹配")

    save()
    dc("config", "-q")
    passed(1, "Compose 静默校验")
    for name in ("frps", "frpc"):
        dc("run", "--rm", "--no-deps", name, "verify", "-c", f"/etc/frp/{name}.toml")
    passed(2, "两端 verify")
    dc("up", "-d", "frps", "visitor", "demo", "other")
    check_log("frps", "listen")
    passed(3, "服务端监听")
    ENV["BAD_LAB_TOKEN"] = WRONG
    services["frpc"]["environment"]["FRP_TOKEN"] = "${BAD_LAB_TOKEN}"
    save()
    dc("up", "-d", "frpc")
    check_log("frpc", "token in login")
    require(not probe(), "错误认证仍能访问")
    passed(6, "错误凭据拒绝")
    services["frpc"]["environment"]["FRP_TOKEN"] = "${LAB_TOKEN}"
    save()
    dc("up", "-d", "frpc")
    check_log("frpc", "login to server success")
    passed(4, "客户端登录")
    check_log("frpc", "start proxy success")
    passed(5, "认证并注册")
    dc("exec", "-T", "demo", "python", "/probe.py", "demo", "8000", "frp-demo")
    ready()
    client_ip = inspect("frpc", '(index .NetworkSettings.Networks "' + PROJECT + '_back").IPAddress')
    check_log("demo", client_ip + " - -")
    passed(7, "HTTP 200 与 JSON 匹配，源为 frpc")
    ip = inspect("demo", '(index .NetworkSettings.Networks "' + PROJECT + '_back").IPAddress')
    dc("exec", "-T", "visitor", "python", "-c",
       "import ipaddress,socket,sys; s=socket.socket(); s.settimeout(3); "
       "sys.exit(s.connect_ex((str(ipaddress.ip_address(sys.argv[1])),8000)) == 0)", ip)
    passed(15, "直连 IP 失败")
    update(18001)
    wait_for(lambda: probe(18001, "second") and probe(), "双代理")
    passed(8, "独立响应")
    extra.unlink()
    dc("restart", "frpc")
    ready()
    require(not probe(18001, "second"), "撤销后仍能访问")
    passed(16, "撤销后原代理工作")
    dc("stop", "demo")
    require(not probe(), "后端停止仍能访问")
    dc("start", "demo")
    ready()
    passed(9, "停后端失败并恢复")
    update(18000)
    check_log("frpc", "port already used")
    passed(10, "重复端口拒绝")
    update(18100)
    check_log("frpc", "port not allowed")
    require(not probe(18100, "second"), "越界端口可访问")
    passed(13, "越界拒绝")
    extra.write_text("[[proxies\n")
    invalid = dc("run", "--rm", "--no-deps", "frpc", "verify", "-c",
                 "/etc/frp/frpc.toml", check=False)
    require(invalid.returncode != 0 and "toml" in (invalid.stderr + invalid.stdout).lower(), "错误 TOML 通过")
    extra.unlink()
    ready()
    passed(14, "子配置错误被拒且旧入口可用")
    for number, name in ((11, "frpc"), (12, "frps")):
        dc("stop", name)
        require(not probe(), "主动停止无效")
        dc("start", name)
        ready()
        before = int(inspect(name, ".RestartCount"))
        cid = dc("ps", "-q", name).stdout.strip()
        run(["docker", "exec", cid, "sh", "-c", "kill -QUIT 1"], check=False)
        wait_for(lambda: int(inspect(name, ".RestartCount")) > before, name + " 自动重启")
        ready()
        passed(number, "主动启停与异常退出恢复")
    network = PROJECT + "_tunnel"
    cid = dc("ps", "-q", "frpc").stdout.strip()
    started = time.monotonic()
    run(["docker", "network", "disconnect", network, cid])
    try:
        require(not probe(), "断网后仍能转发")
    finally:
        run(["docker", "network", "connect", network, cid])
    ready()
    print(f"隧道网络恢复 PASS {time.monotonic() - started:.1f}s 含检测时间", flush=True)
    for tag in ("v0.72.0", "v0.73.0", "v0.72.0"):
        version(tag)
    passed(17, "两端 0.72 → 0.73 → 0.72")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory(prefix="frp-test-") as temp:
        directory = Path(temp)
        model = configuration(directory)
        COMPOSE.extend(["-f", directory / "compose.json"])
        try:
            test(directory, model)
        finally:
            dc("down", "--timeout", "3")
