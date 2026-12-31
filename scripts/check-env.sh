#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
for tool in git docker ss python3 openssl curl; do
    command -v "$tool" >/dev/null || { echo "缺少 $tool" >&2; exit 1; }
done
uname -smr
git status -sb
docker context show
docker compose version
docker info --format '{{.OperatingSystem}} {{.Architecture}} {{.ServerVersion}}'
docker ps -a --filter name=frp --format '{{.Names}} {{.State}}'
ss -lnt | awk 'NR==1 || $4 ~ /:(7000|8000|8080|5173|9000|180[0-9][0-9])$/'
