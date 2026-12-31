#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
umask 077
if [[ ! -f .env ]]; then
    (set -C; printf 'LAB_TOKEN=%s\n' "$(openssl rand -hex 32)" > .env)
fi
unset LAB_TOKEN
dc=(docker compose -p frp-tunnel-lab --env-file .env -f compose.yaml)
case "${1:-}" in
    up) "${dc[@]}" up -d ;;
    down|ps) "${dc[@]}" "$1" ;;
    logs) "${dc[@]}" logs --tail 40 "${2:?指定服务}" ;;
    probe) "${dc[@]}" exec -T visitor python /probe.py frps 18000 frp-demo ;;
    baseline) "${dc[@]}" exec -T demo python /probe.py demo 8000 frp-demo ;;
    isolate)
        ip=$(docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$("${dc[@]}" ps -q demo)")
        "${dc[@]}" exec -T visitor python -c '
import ipaddress, socket, sys
ip = str(ipaddress.ip_address(sys.argv[1]))
with socket.socket() as s:
    s.settimeout(3)
    if s.connect_ex((ip, 8000)) == 0:
        raise SystemExit("后端可直连")
print("后端直连已阻断")' "$ip" ;;
    *) echo "用法: $0 up|down|ps|logs|probe|baseline|isolate" >&2; exit 2 ;;
esac
