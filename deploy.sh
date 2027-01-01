#!/usr/bin/env bash
set -euo pipefail

fail() { echo "$*" >&2; exit 1; }
case ${1:-} in
  server) service=frps ;;
  client) service=frpc ;;
  *) fail "用法：$0 server|client [up|config|check|status|down] 或 $0 client test [选项]" ;;
esac
action=${2:-up}
if [[ $action == test ]]; then
  [[ $1 == client ]] || fail "请使用 ./deploy.sh client test 验证穿透"
  python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' 2>/dev/null ||
    fail "测试需要 Python 3.11 或更高版本"
  shift 2
  exec python3 "$(dirname -- "$0")/test_tunnel.py" "$@"
fi
[[ $# -le 2 && $action =~ ^(up|config|check|status|down)$ ]] || fail "参数错误，请使用 up、config、check、status、down 或 client test"

[[ $action != config || $1 == client ]] || fail "请使用 ./deploy.sh client config 修改客户端配置"

cd -- "$(dirname -- "$0")/$1"
docker compose version >/dev/null || fail "请安装 Docker 和 Compose 插件"
engine=(docker)
env_file=.env
compose() { "${engine[@]}" compose --env-file "$env_file" -f compose.yaml "$@"; }

check_engine() {
  local error endpoint user
  if error=$(docker info 2>&1 >/dev/null); then return 0; fi

  # 只对本机默认套接字的权限错误尝试切换组，避免误连其他引擎。
  endpoint=${DOCKER_HOST:-}
  if [[ -n ${DOCKER_CONTEXT:-} || -z $endpoint ]]; then
    endpoint=$(docker context inspect --format '{{.Endpoints.docker.Host}}' 2>/dev/null || true)
  fi
  if [[ $error != *"permission denied"* ||
        ( $endpoint != unix:///var/run/docker.sock && $endpoint != unix:///run/docker.sock ) ]]; then
    fail "无法连接 Docker，请检查引擎状态和当前 Docker context。"
  fi

  user=$(id -un)
  if [[ " $(id -Gn "$user") " == *" docker "* ]]; then
    echo "账号已加入 docker 组，但当前会话无法访问 Docker。可注销后重新登录。" >&2
  else
    echo "账号未加入 docker 组，本次操作需要 sudo 授权。" >&2
  fi
  command -v sudo >/dev/null || fail "未找到 sudo，请联系管理员配置 Docker 访问权限。"
  engine=(sudo)
  if [[ ! -t 0 ]]; then engine+=(-n); fi
  engine+=(-u "$user" -g docker -- docker --host "$endpoint")
  "${engine[@]}" info >/dev/null ||
    fail "临时使用 docker 组失败，请检查 sudo 授权及 Docker 套接字权限。"
}

# 普通部署只补齐空项，不执行 .env 中的内容。
[[ ! -L .env && ( ! -e .env || -f .env ) ]] || fail "请使用普通文件作为 .env"
if [[ $action == up || $action == config ]]; then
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
    populated=0
    if grep -Eq "$pattern" "$tmp" &&
       ! grep -Eq "${pattern}[[:space:]]*(\"\"|'')?[[:space:]]*(#.*)?$" "$tmp"; then
      populated=1
    fi
    value=${!key:-}
    if [[ $action == config && $key != DEMO_HOST ]]; then
      value=
      hint=必填
      if (( populated )); then hint=回车保留原值; fi
      if [[ $key == FRP_SERVER ]]; then
        read -rp "ECS 地址（IP 或域名，$hint）：" value || fail "已取消配置"
      else
        read -rsp "服务端 Token（$hint）：" value || fail "已取消配置"
        echo
      fi
      if [[ -z $value ]]; then
        (( populated )) && continue
        fail "$key 不能为空"
      fi
    elif (( populated )); then
      continue
    fi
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
  if [[ $action == config ]]; then
    if (( ! changed )); then
      echo "配置未变更，跳过重启。"
      exit 0
    fi
    env_file=$tmp
  elif (( changed )); then
    mv "$tmp" .env
    echo "已补齐 $1/.env，请妥善保管。"
  fi
elif [[ ! -f .env ]]; then
  fail "尚未配置，请先运行 ./deploy.sh $1"
fi

# 避免当前 shell 的同名变量覆盖已保存的配置。
unset FRP_TOKEN FRP_SERVER DEMO_HOST
compose config -q || fail "请检查 $1/.env 和 compose.yaml"
check_engine
case $action in
  status) compose ps -a ;;
  down) compose down ;;
  check|up|config)
    compose run --rm --no-deps -T "$service" verify -c "/etc/frp/$service.toml" >/dev/null 2>&1 ||
      fail "配置校验失败，请检查镜像是否可拉取、.env 和 TOML 配置"
    echo "$service 配置校验通过"
    if [[ $action == up || $action == config ]]; then
      if [[ $action == config ]]; then
        mv "$tmp" .env
        env_file=.env
        echo "已保存 client/.env，正在重新部署。"
      fi
      compose up -d --force-recreate --wait --wait-timeout 30
      compose ps
      echo "容器已启动，请从外部验证隧道连通性。"
    fi
    ;;
esac
