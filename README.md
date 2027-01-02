# frp-tunnel

公网访问 `ECS:18000` → frps → frpc → 本机 HTTP 服务 `:8000`。两端使用 Docker Compose 和 frp v0.73.0。

## 使用短命令

首次成功运行 `./deploy.sh client` 或 `./deploy.sh server` 后，脚本自动创建 `~/.local/bin/frp`，链接到当前仓库的 `deploy.sh`。重复部署会复用已有链接。若 PATH 中已有其他 `frp` 命令或目标文件已存在，自动安装会跳过，不影响部署。

需要提前安装时可运行 `./deploy.sh install`。如果 `~/.local/bin` 不在 PATH 中，按提示将 `export PATH="$HOME/.local/bin:$PATH"` 加入 Shell 配置并重新打开终端。

```sh
frp help
frp c list                      # client 简写为 c
frp c add web 3000
frp c test web --http /health
frp s list                      # server 简写为 s
frp env status
```

下文的 `./deploy.sh` 都可替换为 `frp`。单独运行 `frp c` 或 `frp s` 会重建对应容器。移动仓库前可用 `unlink ~/.local/bin/frp` 移除本项目的链接，再在新位置安装。

## 项目结构

```text
deploy.sh             统一命令入口
scripts/
  runtime.sh          uv 和 Python 环境
  help.sh             命令帮助
  docker.sh           Docker 权限、Compose 和网桥
  dotenv.sh           生成和更新部署用的 .env
frp_tunnel/
  config.py           共享路径和 TOML 读取
  proxy.py            客户端代理管理
  ports.py            服务端端口白名单
  tunnel.py           HTTP 穿透验证
client/               frpc 的 Compose、配置和代理文件
server/               frps 的 Compose 和配置
tests/                自动化测试
pyproject.toml        Python 项目配置
uv.lock               uv 依赖锁定文件
```

部署时保留完整仓库结构，使用 `./deploy.sh` 调用各模块。客户端和服务端原有的配置文件无需迁移。

## 查看使用说明

```sh
./deploy.sh help               # 全部命令
./deploy.sh client help        # 客户端命令和示例
./deploy.sh server help        # 服务端命令和示例
./deploy.sh client add --help  # 查看具体参数
```

前三种用法也支持 `-h` 和 `--help`。直接运行 `./deploy.sh` 显示总帮助，单独指定 `client` 或 `server` 则会执行部署。

## Python 环境管理

```sh
./deploy.sh env setup     # 初始化或同步项目环境
./deploy.sh env status    # 查看 uv 路径和 Python 版本
./deploy.sh env test      # 运行本地回归测试，使用临时目录和本机回环端口
```

已有 `uv` 时可直接运行 `./deploy.sh client list` 等命令。脚本优先使用项目内的 uv，其次使用 PATH 中的 uv。运行 Python 命令时，`uv run --locked` 按 `pyproject.toml` 和 `uv.lock` 自动准备项目的 `.venv`，无需手动激活。首次运行可能需要联网下载兼容的 Python。

没有 uv 时，`env setup` 会通过 `python3 -m pip` 将 uv 0.14.0 安装到项目的 `.tools/uv`。若机器没有 pip，可自行安装 uv 后再次运行。跳过初始化且没有 uv 时，脚本仍可直接使用现有 Python 3.11+。当前项目仅依赖标准库。

部署、查看容器状态和停止容器仍只走原来的 Bash 和 Docker 流程。环境管理不会修改 `client/.env`、`server/.env` 或重启容器。

## 1. 公网服务器（Linux）

两端都需要 Bash、Docker 和支持 `up --wait` 的 Compose 插件。在各自机器的仓库根目录执行命令。

```sh
./deploy.sh server
```

首次启动用 OpenSSL 生成随机 Token，保存到 `server/.env`。请在服务器上私下查看并安全传给客户端。

TCP 7000 供客户端连接，18000 供访问者使用。安全组和防火墙只允许所需来源。Token 用于 frpc 认证，访问者无需 Token 即可访问转发的 HTTP 服务。

## 2. 内网客户端（Linux 或 Docker Desktop）

在客户端仓库根目录执行以下命令，按提示输入 ECS 地址和服务端 Token（输入时隐藏）。

```sh
./deploy.sh client
```

无人值守部署可在运行前通过环境变量注入下列配置。服务端只需 `FRP_TOKEN`。已有 `.env` 时部署命令保留非空值，只补齐缺失或留空的字段。

- `FRP_SERVER` 填 ECS 公网 IP 或域名，不带协议和端口。
- `FRP_TOKEN` 与服务端一致。
- `DEMO_HOST` 默认是 `host.docker.internal`。保留默认值即可自动适配。Docker Desktop 使用此域名，原生 Linux 部署时动态采用项目网桥的 IPv4 网关，不改写 `.env`。自定义地址保持原样。

从允许访问的外部网络运行 `curl -i http://<ECS公网IP>:18000/`，与本机响应的状态码和内容对比。

### 验证内网穿透

使用 Python 3.11 或更高版本。先运行 `./deploy.sh client list` 查看代理名称。已有 HTTP 服务时选择内容稳定、无需认证的只读路径，例如

```sh
./deploy.sh client test web --http /health
./deploy.sh client test web --http /health --local
```

将 `web` 换成实际代理名。`--http` 不启动临时服务，会向本地和公网入口分别发送 GET 请求。两端均返回 HTTP 200 且非空正文完全一致（最多 1 MiB）才显示 PASS。动态内容或按 Host 区分的站点可能返回不同正文，两个站点返回相同内容也不能证明请求到达同一个进程。`--local` 只检查本地。两种模式均针对 TCP 映射上的明文 HTTP，不适用于 SSH 或 HTTPS 服务。

若本地端口空闲，可用 `./deploy.sh client test web` 临时启动 HTTP 服务，通过一次性随机标识验证穿透。省略名称时默认测试 `demo`。非 `DEMO_HOST` 的模板地址需显式指定 `--bind`。

先启动两端，确保 demo 的本地端口（默认 8000）空闲。在客户端仓库根目录执行以下命令。

```sh
./deploy.sh client test
```

脚本读取 `client/.env` 中的 `FRP_SERVER` 和所选代理配置中的端口，临时启动 HTTP 服务，再请求 ECS 入口。只有本地和入口都返回 HTTP 200 且正文与本次随机标识一致才显示 PASS。默认检查结束即关闭服务。可用 `./deploy.sh client test --server 域名或IP` 指定入口。

- `./deploy.sh client test --local` 只验证本地服务，不访问 ECS。
- `./deploy.sh client test --wait` 保持服务运行。手机切到移动网络，打开终端显示的 ECS 地址，比对完整标识，按 Ctrl+C 停止。手机来源也需要有访问权限。

### 网络适配

升级后先执行一次 `./deploy.sh client` 重建客户端，再运行 `./deploy.sh client test`。测试读取运行中 frpc 的后端地址，原生 Linux 自动监听项目网桥，Docker Desktop 使用回环地址。网桥上的其他容器也能访问临时测试服务。使用自定义后端时，可用 `./deploy.sh client test --bind 本机内网IPv4` 指定监听地址。

自动适配仅在通过部署脚本启动客户端时生效，直接运行 `docker compose up` 会使用文件中的原值。共用 `DEMO_HOST` 的代理都会受影响。实际业务服务需要监听容器能访问的地址，原生 Linux 上只监听 `127.0.0.1` 的应用无法从网桥访问。

如果入口路由经过 TUN 或 VPN，测试会在系统提供 `ip` 命令时提示接口名称。该提示不代表连接失败，脚本不会修改系统路由。

### 修改客户端地址或 Token

运行 `./deploy.sh client config`，依次输入 ECS 地址和 Token。按回车保留已有值，Token 输入时隐藏。两项都保留时跳过重启。

脚本先用临时配置校验，通过后保存到 `client/.env` 并重建客户端。校验无法确认服务端地址是否可达或 Token 是否匹配，请检查客户端登录日志和实际转发结果。

## 查询代理和管理服务端端口

以下命令需要 Python 3.11 或更高版本。查询读取本地 TOML，显示配置中的后端地址模板，不连接 Docker 或远端 ECS。

```sh
./deploy.sh client list                  # 代理名称、协议、公网端口和本地目标
./deploy.sh client info web              # 查看映射和配置文件路径，省略名称查看全部
./deploy.sh server list                  # 查看允许的代理端口
./deploy.sh server info 8080             # 查询端口是否允许，省略端口查看完整配置摘要
./deploy.sh server add port 8080         # 也可写 server add 8080
./deploy.sh server add 9000-9010 9200    # 批量添加，自动合并相邻范围
./deploy.sh server remove port 9005      # 从范围中移除单个端口
./deploy.sh server remove 9000-9010 --apply
```

增删只修改本地 `server/config/frps.toml` 的 `allowPorts`。默认运行 `./deploy.sh server` 后生效，加 `--apply` 会在有变更时立即校验并重建本机服务端，短暂中断隧道。部署失败时文件保留变更。脚本拒绝清空白名单，以免解除端口限制。

两端分开部署时，请同步更新两端仓库中的白名单，在 ECS 上部署服务端，并按需配置安全组和防火墙。允许端口后仍需通过 `client add` 创建映射。移除端口前请检查现有代理是否依赖它。

## 新增或修改 TCP 代理

需要 Python 3.11 或更高版本。同名时直接更新。参数依次是名称、本地端口、可选的公网端口。

```sh
./deploy.sh client add web 3000                 # 首次新增，自动选择公网端口
./deploy.sh client add web 3001                 # 修改本地端口，保留原公网端口
./deploy.sh client add web 3001 18005 --apply   # 修改公网端口并立即部署
```

新增时生成 `client/config/proxies/web.toml`，沿用 `DEMO_HOST`。修改时按 TOML 中的 `name` 查找原文件，只更新端口，保留后端地址、注释及其他设置。重名、非 TCP、符号链接或单文件多个代理时拒绝修改。默认只写文件，可批量添加后运行一次 `./deploy.sh client`。重建会短暂中断连接，部署失败时保留写入的配置。

自动选择时从 18000–18099 取本仓库服务端允许、客户端配置未使用的第一个 TCP 端口。脚本不会查询远端占用情况，也不会修改安全组或防火墙。请核对 ECS 上的实际配置和入站规则。

## 删除代理

按 TOML 中的 `name` 删除独立配置文件。例如 `ssh.toml` 的代理名是 `ubuntu-ssh`。以下命令任选一种。

```sh
./deploy.sh client remove web           # 仅删除文件，稍后运行 ./deploy.sh client 生效
./deploy.sh client remove web --apply   # 删除文件并立即校验、重建客户端
```

重名、符号链接或文件包含其他配置时会拒绝删除。部署失败不会自动恢复文件。删除 `demo` 会影响 `client test`，通过 SSH 隧道维护时请避免删除当前连接所依赖的代理。

## 维护

脚本优先直接访问 Docker。若本机默认套接字拒绝访问，无论账号尚未入组还是组权限尚未生效，脚本都会尝试通过 `sudo` 以当前用户和 `docker` 组运行 Docker 命令。按提示输入系统密码即可，无需 `newgrp`。脚本不会修改组成员或套接字权限。非交互运行时需已有 Docker 权限或无需输入密码的 sudo 授权。

```sh
./deploy.sh client check    # 用临时容器校验配置，可能拉取镜像
./deploy.sh client status   # 查看容器状态
./deploy.sh client down     # 停止并移除该端容器
```

服务端将 `client` 换成 `server`。修改配置后重新运行部署命令，会重建该端容器并短暂中断连接。排错可进入对应目录执行 `docker compose logs --tail 50`。

在 `client/config/proxies/demo.toml` 中修改本地端口 `localPort` 和公网端口 `remotePort`。HTTP 示例使用 18000–18099 范围内的公网端口，并同步检查入站规则。

直接在 main 提交和推送。只提交模板，勿提交真实地址、凭据或日志。

服务端另允许 6001–6010，其中 TCP 6001 供客户端 `ssh.toml` 转发到 `SSH_HOST:22`。请在 ECS 安全组和防火墙中仅对受信任来源开放该端口。从外网运行 `ssh -p 6001 用户名@ECS公网IP`，使用内网主机的账号登录。
