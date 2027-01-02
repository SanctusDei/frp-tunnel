"""项目路径和共享 TOML 读取逻辑。"""
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CLIENT = ROOT / "client"
CONFIG = CLIENT / "config"
PROXIES = CONFIG / "proxies"
SERVER = ROOT / "server/config/frps.toml"


def read_config(path):
    with path.open("rb") as f:
        return tomllib.load(f)


def proxies():
    for path in [CONFIG / "frpc.toml", *sorted(PROXIES.glob("*.toml"))]:
        for proxy in read_config(path).get("proxies", []):
            yield path, proxy
