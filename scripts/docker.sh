# 由 deploy.sh 加载。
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
