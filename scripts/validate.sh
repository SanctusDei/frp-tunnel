#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
case "${1:-}" in
    server) service=frps ;;
    client) service=frpc ;;
    *) echo "用法: $0 server|client" >&2; exit 2 ;;
esac
cd "$1"
dc=(docker compose -f compose.yaml)
if ! "${dc[@]}" config --format json 2>/dev/null | python3 -c '
import json, re, sys
env = json.load(sys.stdin)["services"][sys.argv[1]]["environment"]
token = env["FRP_TOKEN"]
if not re.fullmatch("[a-fA-F0-9]{64}", token) or len(set(token)) < 8:
    sys.exit(1)
for name in ("FRP_SERVER", "DEMO_HOST"):
    if name in env and not re.fullmatch("[a-zA-Z0-9_.-]+", env[name]):
        sys.exit(1)
' "$service" 2>/dev/null; then
    echo "检查 $1/compose.yaml、.env、64 位十六进制 FRP_TOKEN 及主机名" >&2
    exit 1
fi
if ! "${dc[@]}" run --rm --no-deps "$service" verify -c "/etc/frp/$service.toml" >/dev/null 2>&1; then
    echo "检查 Docker、镜像和 $1/config 下的主配置或代理文件" >&2
    exit 1
fi
echo "$service Compose 与 FRP 配置校验通过"
