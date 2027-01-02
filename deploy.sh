#!/usr/bin/env bash
set -euo pipefail

fail() { echo "$*" >&2; exit 1; }
entry=$0
if [[ -L $entry ]]; then entry=$(readlink -f -- "$entry"); fi
root=$(cd -- "$(dirname -- "$entry")" && pwd)
source "$root/scripts/runtime.sh"
source "$root/scripts/help.sh"

install_shortcut() {
  local mode=$1 bin existing
  [[ -n ${HOME:-} ]] || { echo "未设置 HOME，无法安装 frp" >&2; return 1; }
  bin="$HOME/.local/bin"
  if [[ -L $bin/frp && $bin/frp -ef $root/deploy.sh ]]; then
    if [[ $mode == auto ]]; then return 0; fi
  elif [[ -e $bin/frp || -L $bin/frp ]]; then
    echo "$bin/frp 已存在，未覆盖" >&2
    return 1
  else
    if [[ $mode == auto ]] && existing=$(type -P frp); then
      echo "已有 frp 命令 $existing，跳过自动安装" >&2
      return 0
    fi
    mkdir -p -- "$bin" || return 1
    ln -sT -- "$root/deploy.sh" "$bin/frp" || return 1
  fi
  echo "已安装 $bin/frp，可使用 frp c list 或 frp s list"
  if [[ :$PATH: != *":$bin:"* ]]; then
    echo '请将 export PATH="$HOME/.local/bin:$PATH" 加入 Shell 配置'
  fi
}

case ${1:-} in
  ''|help|-h|--help) usage; exit 0 ;;
  install)
    [[ $# == 1 ]] || fail "用法：./deploy.sh install"
    install_shortcut manual
    exit 0 ;;
  c) shift; set -- client "$@"; service=frpc ;;
  s) shift; set -- server "$@"; service=frps ;;
  env) shift; manage_env "$@"; exit 0 ;;
  server) service=frps ;;
  client) service=frpc ;;
  *) fail "未知角色，请运行 $0 help 查看用法" ;;
esac
action=${2:-up}
if [[ $action =~ ^(help|--help|-h)$ ]]; then
  usage "$1"
  exit 0
elif [[ $action =~ ^(add|remove|list|info)$ ]]; then
  module=proxy
  if [[ $1 == server ]]; then module=ports; fi
  shift 2
  run_python -m "frp_tunnel.$module" "$action" "$@"
elif [[ $action == test ]]; then
  [[ $1 == client ]] || fail "请使用 ./deploy.sh client test 验证穿透"
  for arg in "${@:3}"; do
    case $arg in
      --local|--bind|--bind=*|-h|--help)
        shift 2
        run_python -m frp_tunnel.tunnel "$@" ;;
    esac
  done
else
  [[ $# -le 2 && $action =~ ^(up|config|check|status|down)$ ]] || fail "参数错误，请使用 up、config、check、status、down、add、remove、list、info 或 client test"
fi

[[ $action != config || $1 == client ]] || fail "请使用 ./deploy.sh client config 修改客户端配置"

cd -- "$root/$1"
source "$root/scripts/docker.sh"
source "$root/scripts/dotenv.sh"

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
      FRP_TEST_GATEWAY="$gateway" run_python -m frp_tunnel.tunnel "$@"
    fi
    [[ $backend == host.docker.internal ]] || fail "检测到自定义后端，请用 --bind 指定本机测试地址"
    run_python -m frp_tunnel.tunnel "$@"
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
      install_shortcut auto || echo "快捷命令安装失败，仍可使用 ./deploy.sh" >&2
      compose ps
      echo "容器已启动，请从外部验证隧道连通性。"
    fi
    ;;
esac
