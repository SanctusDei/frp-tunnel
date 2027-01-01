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

# 只补齐空项，不执行 .env 中的内容。
[[ ! -L .env && ( ! -e .env || -f .env ) ]] || fail "请使用普通文件作为 .env"
if [[ $action == up ]]; then
  umask 077
  fields=(FRP_TOKEN)
  if [[ $1 == client ]]; then fields=(FRP_SERVER FRP_TOKEN DEMO_HOST); fi
  source_file=.env
  [[ -f .env ]] || source_file=/dev/null
  tmp=$(mktemp .env.XXXXXX)
  trap 'rm -f -- "$tmp" "$tmp.new"' EXIT
  cat "$source_file" > "$tmp"
  changed=0
  for key in "${fields[@]}"; do
    pattern="^[[:space:]]*(export[[:space:]]+)?${key}[[:space:]]*="
    if grep -Eq "$pattern" "$tmp" &&
       ! grep -Eq "${pattern}[[:space:]]*(\"\"|'')?[[:space:]]*(#.*)?$" "$tmp"; then
      continue
    fi
    value=${!key:-}
    case $key in
      FRP_SERVER)
        if [[ -z $value ]]; then
          read -rp 'ECS 地址（IP 或域名）：' value || fail "请提供 FRP_SERVER"
        fi ;;
      DEMO_HOST) value=${value:-host.docker.internal} ;;
      FRP_TOKEN)
        if [[ -z $value && $1 == server ]]; then
          value=$(openssl rand -hex 32) || fail "请安装 OpenSSL 或提供 FRP_TOKEN"
        elif [[ -z $value ]]; then
          read -rsp '服务端 Token：' value || fail "请提供 FRP_TOKEN"
          echo
        fi ;;
    esac
    if [[ $key == FRP_TOKEN ]]; then
      [[ $value =~ ^[a-zA-Z0-9_+=./-]+$ ]] || fail "Token 为空或含特殊字符，请手动配置 .env"
    else
      [[ $value =~ ^[a-zA-Z0-9._-]+$ ]] || fail "地址请填写 IPv4 或主机名，不含协议和端口"
    fi
    if grep -Eq "$pattern" "$tmp"; then
      [[ $(grep -Ec "$pattern" "$tmp") == 1 ]] || fail "请检查 .env 中重复的 $key"
      VALUE="$value" awk -v re="$pattern" -v key="$key" '
        $0 ~ re { print key "=" ENVIRON["VALUE"]; next }
        { print }
      ' "$tmp" > "$tmp.new"
      mv "$tmp.new" "$tmp"
    else
      printf '\n%s=%s\n' "$key" "$value" >> "$tmp"
    fi
    changed=1
  done
  if (( changed )); then
    mv "$tmp" .env
    echo "已补齐 $1/.env，请妥善保管。"
  fi
elif [[ ! -f .env ]]; then
  fail "尚未配置，请先运行 ./deploy.sh $1"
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
