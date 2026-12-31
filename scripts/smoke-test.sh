#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
lab=tests/integration/lab.sh
"$lab" baseline
"$lab" isolate
for attempt in {1..15}; do
    if "$lab" probe 2>/dev/null; then
        curl --noproxy '*' --max-time 5 -fsS http://127.0.0.1:18000/ |
            python3 -c '
import json, sys
if json.load(sys.stdin) != {"service":"frp-demo", "message":"Hello FRP"}:
    raise SystemExit("宿主入口响应异常")
print("本机入口响应正确")'
        exit 0
    fi
    sleep 1
done
echo "未取得代理响应，检查实验日志" >&2
exit 1
