#!/usr/bin/env bash
set -euo pipefail

fail() { echo "$*" >&2; exit 1; }
case ${1:-} in
  server) service=frps ;;
  client) service=frpc ;;
  *) fail "用法：$0 server|client [up|check|status|down]" ;;
esac
action=${2:-up}
[[ $# -le 2 && $action =~ ^(up|check|status|down)$ ]] || fail "参数错误，请使用 up、check、status 或 down"

cd -- "$(dirname -- "$0")/$1"
docker compose version >/dev/null || fail "请安装 Docker 和 Compose 插件"
compose() { docker compose --env-file .env -f compose.yaml "$@"; }

# 仅在首次部署时写入凭据，禁止覆盖已有文件。
[[ ! -L .env ]] || fail "请使用普通文件作为 .env"
if [[ ! -e .env ]]; then
  [[ $action == up ]] || fail "尚未配置，请先运行 ./deploy.sh $1"
  umask 077
  token=${FRP_TOKEN:-}
  if [[ $1 == server ]]; then
    if [[ -z $token ]]; then
      token=$(openssl rand -hex 32) || fail "请安装 OpenSSL 或提供 FRP_TOKEN"
    fi
  else
    host=${FRP_SERVER:-}
    backend=${DEMO_HOST:-host.docker.internal}
    if [[ -z $host ]]; then
      read -rp 'ECS 地址（IP 或域名）：' host || fail "请提供 FRP_SERVER"
    fi
    for addr in "$host" "$backend"; do
      [[ $addr =~ ^[a-zA-Z0-9._-]+$ ]] || fail "地址请填写 IPv4 或主机名，不含协议和端口"
    done
    if [[ -z $token ]]; then
      read -rsp '服务端 Token：' token || fail "请提供 FRP_TOKEN"
      echo
    fi
  fi
  [[ $token =~ ^[a-zA-Z0-9_+=./-]+$ ]] || fail "Token 为空或含特殊字符，请手动配置 .env"
  (
    set -C
    {
      printf 'FRP_TOKEN=%s\n' "$token"
      if [[ $1 == client ]]; then
        printf 'FRP_SERVER=%s\nDEMO_HOST=%s\n' "$host" "$backend"
      fi
    } > .env
  )
  echo "已创建 $1/.env，请妥善保管。"
fi

# 避免当前 shell 的同名变量覆盖已保存的配置。
unset FRP_TOKEN FRP_SERVER DEMO_HOST
compose config -q || fail "请检查 $1/.env 和 compose.yaml"
case $action in
  status) compose ps -a ;;
  down) compose down ;;
  check|up)
    docker info >/dev/null 2>&1 || fail "无法访问 Docker 引擎，请检查启动状态和权限"
    compose run --rm --no-deps -T "$service" verify -c "/etc/frp/$service.toml" >/dev/null 2>&1 ||
      fail "配置校验失败，请检查镜像是否可拉取、.env 和 TOML 配置"
    echo "$service 配置校验通过"
    if [[ $action == up ]]; then
      compose up -d --force-recreate --wait --wait-timeout 30
      compose ps
      echo "容器已启动，请从外部验证隧道连通性。"
    fi
    ;;
esac
