# 由 deploy.sh 加载。
usage() {
  local side=${1:-}
  local command=./deploy.sh
  if [[ ${0##*/} == frp ]]; then command=frp; fi
  echo "用法：$command ${side:-<client|server>} [命令] [参数]"
  cat <<'HELP'

快捷命令
  ./deploy.sh install      手动安装 frp（首次部署成功后自动安装）
  frp c list               等同于 frp client list
  frp s list               等同于 frp server list

Python 环境
  ./deploy.sh env setup    安装或复用 uv，创建并同步 .venv
  ./deploy.sh env status   查看 uv 和 Python 环境
  ./deploy.sh env test     运行本地自动化测试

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
