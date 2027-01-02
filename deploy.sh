#!/usr/bin/env bash
set -euo pipefail

fail() { echo "$*" >&2; exit 1; }
usage() {
  local side=${1:-}
  echo "用法：$0 ${side:-<client|server>} [命令] [参数]"
  cat <<'HELP'

部署与维护
  up                       校验并重建容器（省略命令时默认执行）
  check                    校验配置
  status                   查看容器状态
  down                     停止并移除容器
  help, -h, --help         查看使用说明
HELP
  if [[ $side != server ]]; then
    cat <<'HELP'

客户端 client
  config                   修改 ECS 地址和 Token
  list                     列出代理
  info [名称]              查看指定或全部代理详情
  add 名称 本地端口 [公网端口] [--apply]
                           新增或更新同名 TCP 代理，省略公网端口时新增自动选择、修改保留原值
  remove 名称 [--apply]    删除独立代理文件
  test [名称] [选项]       测试穿透，默认 demo，使用 test --help 查看选项

  示例：./deploy.sh client add web 3000 18005 --apply
        ./deploy.sh client info web
        ./deploy.sh client test web --http /health
HELP
  fi
  if [[ $side != client ]]; then
    cat <<'HELP'

服务端 server
  list                     列出允许的代理端口
  info [端口]              查看配置摘要或查询端口是否允许
  add [port] 端口... [--apply]
                           添加单个端口或端口范围
  remove [port] 端口... [--apply]
                           从白名单移除端口或范围

  示例：./deploy.sh server add port 8080
        ./deploy.sh server remove 8080 9000-9010
  白名单操作不会修改安全组或防火墙。
HELP
  fi
  cat <<'HELP'

list 和 info 读取本地配置。add 和 remove 默认只修改本地文件。
加 --apply 会在配置变更后立即校验并重建本机容器，短暂中断连接。
HELP
}

case ${1:-} in
  ''|help|-h|--help) usage; exit 0 ;;
  server) service=frps ;;
  client) service=frpc ;;
  *) fail "未知角色，请运行 $0 help 查看用法" ;;
esac
action=${2:-up}
if [[ $action =~ ^(help|--help|-h)$ ]]; then
  usage "$1"
  exit 0
elif [[ $action =~ ^(add|remove|list|info)$ ]]; then
  script=proxy.py
  if [[ $1 == server ]]; then script=ports.py; fi
  shift 2
  exec python3 "$(dirname -- "$0")/$script" "$action" "$@"
elif [[ $action == test ]]; then
  [[ $1 == client ]] || fail "请使用 ./deploy.sh client test 验证穿透"
  python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' 2>/dev/null ||
    fail "测试需要 Python 3.11 或更高版本"
  for arg in "${@:3}"; do
    case $arg in
      --local|--bind|--bind=*|-h|--help)
        shift 2
        exec python3 "$(dirname -- "$0")/test_tunnel.py" "$@" ;;
    esac
  done
else
  [[ $# -le 2 && $action =~ ^(up|config|check|status|down)$ ]] || fail "参数错误，请使用 up、config、check、status、down、add、remove、list、info 或 client test"
fi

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

# Compose run 创建项目网络后再查询网关，避免依赖固定网段。
client_gateway() {
  local platform gateway
  platform=$("${engine[@]}" info --format '{{.OSType}} {{.OperatingSystem}}') || return 1
  if [[ $platform == linux* && $platform != *"Docker Desktop"* ]]; then
    gateway=$("${engine[@]}" network inspect frp-tunnel-client_default \
      --format '{{(index .IPAM.Config 0).Gateway}}') || return 1
    [[ $gateway =~ ^[0-9]+(\.[0-9]+){3}$ ]] || return 1
    echo "$gateway"
  fi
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
  test)
    cid=$(compose ps -q frpc)
    [[ -n $cid ]] || fail "客户端未运行，请先执行 ./deploy.sh client"
    backend=$("${engine[@]}" inspect --format '{{range .Config.Env}}{{println .}}{{end}}' "$cid" |
      sed -n 's/^DEMO_HOST=//p')
    gateway=$(client_gateway) || fail "无法获取 Docker 网关，请用 --bind 指定监听地址"
    if [[ $backend == host.docker.internal && -n $gateway ]]; then
      fail "当前容器仍使用旧地址，请先执行 ./deploy.sh client 适配网桥，再重新测试"
    fi
    shift 2
    if [[ -n $gateway && $backend == "$gateway" ]]; then
      FRP_TEST_GATEWAY="$gateway" exec python3 ../test_tunnel.py "$@"
    fi
    [[ $backend == host.docker.internal ]] || fail "检测到自定义后端，请用 --bind 指定本机测试地址"
    exec python3 ../test_tunnel.py "$@"
    ;;
  status) compose ps -a ;;
  down) compose down ;;
  check|up|config)
    compose run --rm --no-deps -T "$service" verify -c "/etc/frp/$service.toml" >/dev/null 2>&1 ||
      fail "配置校验失败，请检查镜像是否可拉取、.env 和 TOML 配置"
    override=()
    if [[ $1 == client && $action != check ]] &&
       compose config --environment | grep -Fx 'DEMO_HOST=host.docker.internal' >/dev/null; then
      gateway=$(client_gateway) || fail "无法获取客户端网桥 IPv4，请检查 Docker 网络或手动设置 DEMO_HOST"
      if [[ -n $gateway ]]; then
        echo "Linux Docker 网桥后端：$gateway"
        # 用临时 Compose 文件覆盖默认值，兼容 sudo 清理环境变量的情况。
        printf 'services:\n  frpc:\n    environment:\n      DEMO_HOST: "%s"\n' "$gateway" > "$tmp.new"
        override=(-f "$tmp.new")
      fi
    fi
    echo "$service 配置校验通过"
    if [[ $action == up || $action == config ]]; then
      if [[ $action == config ]]; then
        mv "$tmp" .env
        env_file=.env
        echo "已保存 client/.env，正在重新部署。"
      fi
      compose "${override[@]}" up -d --force-recreate --wait --wait-timeout 30
      compose ps
      echo "容器已启动，请从外部验证隧道连通性。"
    fi
    ;;
esac
