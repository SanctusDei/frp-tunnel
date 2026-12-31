# frp-tunnel

用官方 FRP v0.73.0 将获准的本地服务转发到云服务器。以 Tlias 为例，打开 `http://云服务器公网IP:18001/` 即可访问 WSL 中的前端，页面通过同一入口调用后端。

| 你想做什么 | 从哪里开始 |
| --- | --- |
| 上次已经部署，今天继续用 | [恢复与暂停](#恢复与暂停) |
| 第一次搭建，或已有可用的 frps | [首次部署](#首次部署) |
| 给前端和后端共用一个公网端口 | [接入 Tlias](#接入-tlias) |
| 新增、停用或恢复单个应用 | [代理操作手册](docs/06-configuration.md) |
| 页面打不开、接口报错、容器启动失败 | [故障排查](docs/11-troubleshooting.md) |

## 恢复与暂停

**已部署的 WSL 客户端**只需启动 Docker Desktop 和本地应用，再恢复 frpc。Tlias 需要 Nginx 监听 8090、Spring Boot 监听 8080，并启动应用依赖。以下命令在 WSL 执行。

```sh
cd ~/projects/frp-tunnel
docker compose -f client/compose.yaml ps -a
ls client/config/proxies/*.toml
```

若 frpc 状态是 `Exited`，先确认上面列出的应用都可以对外提供服务，再执行下面的命令。若已是 `running`，直接查看日志即可。若没有容器，按[首次部署](#首次部署)创建。

```sh
docker compose -f client/compose.yaml start frpc
docker compose -f client/compose.yaml logs --since 2m --tail 40 frpc
```

看最近一次启动后的 `login to server success` 和对应项目的 `start proxy success`。刚启动时可能还在连接，可用 `docker compose -f client/compose.yaml logs -f frpc` 跟随日志，Ctrl+C 退出查看。最后从获准的外部设备打开业务入口，确认页面和接口响应。

**结束本次演示**时停止本机所有代理。容器和配置保留，下次继续用 `start`。

```sh
docker compose -f client/compose.yaml stop frpc
docker compose -f client/compose.yaml ps -a
```

预期 frpc 显示 `Exited`，外部新连接无法经此客户端进入。云端 frps 和本地应用各自独立运行。只想关闭一个项目时，按[单独停用与恢复](docs/06-configuration.md#单独停用与恢复)操作。

## 首次部署

两端需要 Docker、`docker compose` 和 Python 3。进入各自的仓库根目录执行命令。已有项目目录直接 `cd` 进入，已有 `.env` 直接复用。两端项目的配置文件分别是 `server/.env` 和 `client/.env`。

| 端口 | 谁连接谁 | 入站范围 |
| --- | --- | --- |
| TCP 7000 | frpc → 云端 frps，控制与隧道连接 | 客户端出口公网 IP |
| TCP 18000 | 访问者 → HTTP Demo | 仅测试期间的授权来源 |
| TCP 18001 | 访问者 → Tlias 前端 | 授权访问者来源 |

ECS 安全组和主机防火墙只放行实际使用的端口和来源。`allowPorts` 指定可注册范围，表里的业务入口需在对应代理成功注册后才会监听。Token 用于 frpc 登录，业务访问仍需要应用鉴权。这里的 HTTP 示例适合非敏感测试，传输真实凭据前请配置 HTTPS。[安全边界](docs/12-security.md)

### 1. 准备云端 frps

**已有 frps** 可跳到第 2 步。先核实 Token、TLS、服务端地址和允许端口。控制端口不同就修改 [serverPort](client/config/frpc.toml)。本项目校验脚本要求 64 位随机十六进制 Token，旧凭据格式不同请先看[复用说明](docs/10-operations.md)。

**新建 frps** 时，在有私有仓库读取权限的 Ubuntu ECS 上执行。已有仓库跳过第一行。

```sh
git clone git@github.com:SanctusDei/frp-tunnel.git
cd frp-tunnel
```

先检查 7000 是否被其他实例占用。若空闲，首次部署用 OpenSSL 生成凭据，校验通过后启动。

```sh
if [ ! -e server/.env ]; then
    (umask 077; set -C; printf 'FRP_TOKEN=%s\n' "$(openssl rand -hex 32)" > server/.env)
fi
docker compose -f server/compose.yaml pull
scripts/validate.sh server && docker compose -f server/compose.yaml up -d
docker compose -f server/compose.yaml ps
ss -lnt | grep ':7000 '
```

确认 frps 运行并监听 7000。通过受控渠道将 `server/.env` 中的 Token 交给客户端，避免将其贴进聊天、日志或 Git。

### 2. 在 WSL 配置客户端

在 WSL 的仓库根目录执行。首次创建环境文件后，用编辑器填写下面三个字段。

```sh
cd ~/projects/frp-tunnel
if [ ! -e client/.env ]; then
    (umask 077; set -C; cat client/.env.example > client/.env)
fi
vim client/.env
```

| 字段 | 填写内容 |
| --- | --- |
| `FRP_SERVER` | 云端公网 IPv4 或主机名，省略协议和端口 |
| `FRP_TOKEN` | 与 frps 一致的凭据 |
| `DEMO_HOST` | 本机 Docker Desktop 使用 `host.docker.internal`。即使停用 Demo，当前 Compose 也要求该字段非空 |

默认只加载 Demo。可在另一个 WSL 终端从仓库根目录运行 `python3 examples/http-demo/demo.py`，保持进程运行。若只需要 Tlias，先按[代理手册](docs/06-configuration.md#单独停用与恢复)停用 Demo 文件，再按[下一节](#接入-tlias)配置前端，最后回到这里启动。

```sh
scripts/validate.sh client && docker compose -f client/compose.yaml up -d
docker compose -f client/compose.yaml logs --since 2m --tail 40 frpc
```

使用 Demo 时，先在 WSL 执行 `curl -i http://127.0.0.1:8000/`，再从获准的外部设备访问 `http://云服务器公网IP:18000/`。两次都应返回 HTTP 200 和 `{"service":"frp-demo","message":"Hello FRP"}`。

## 接入 Tlias

本机使用 Nginx 提供前端，浏览器向当前站点的 `/api/` 发请求。只需映射前端 **8090 → 18001**。仓库的 [examples/tlias.toml](examples/tlias.toml) 演示直接转发后端 8080，适用于单独调试接口。两种配置共用 18001，选择其一。

```mermaid
flowchart LR
    B[浏览器] -->|18001| S[云端 frps]
    S -->|经已有隧道转发| C[本地 frpc]
    C -->|8090| N[Nginx]
    N -->|页面与静态文件| V[Vue 构建产物]
    N -->|/api/| A[Spring Boot 8080]
```

本机 Nginx 将 `/api/depts` 转发到 `http://127.0.0.1:8080/depts`。若浏览器请求写死为 `localhost:8080`，外部用户会访问自己的设备。将前端请求基地址改为相对路径 `/api` 并确认反向代理生效。其他项目是否保留 `/api` 前缀取决于后端路由。

**先在 WSL 验证本地应用。** 首页应返回 HTML。未登录时这个项目的受保护接口应返回 401。登录后再验证真实业务操作。

```sh
curl -sS -o /dev/null -w '页面 %{http_code}\n' http://127.0.0.1:8090/
curl -sS -o /dev/null -w '接口 %{http_code}\n' http://127.0.0.1:8090/api/depts
```

在 WSL 仓库根目录运行 `vim client/config/proxies/tlias.toml`。已有文件请核对端口，首次添加则写入以下内容。

```toml
[[proxies]]
name = "tlias"
type = "tcp"
localIP = "host.docker.internal"
localPort = 8090
remotePort = 18001
```

首次创建容器按上节 `up -d` 启动。已运行的客户端需要[校验并重启](docs/06-configuration.md#应用变更)。已暂停的客户端可保持暂停，下次校验后启动即可。外部访问 `http://云服务器公网IP:18001/`，再检查浏览器网络面板中的 `/api/` 请求是否也走 18001。

## 可选：仅在本机复现实验

需要 Linux 或 WSL、可用的本地 Docker 引擎、Compose 插件、Python 3、OpenSSL、curl。以仓库根目录为工作目录，先确认没有同名项目 frp-tunnel-lab 且 18000 空闲。首次运行会拉取镜像并创建仅用于实验的随机凭据。

```sh
scripts/check-env.sh
tests/integration/lab.sh up
scripts/smoke-test.sh
curl --noproxy '*' -i http://127.0.0.1:18000/
tests/integration/lab.sh down
```

预期直连后端被阻断，入口返回 HTTP 200 和 `{"service":"frp-demo","message":"Hello FRP"}`。最后一步清理本轮演示项目，保留实验目录下已忽略的 .env。完整故障演练用 `python3 tests/integration/run.py`，自动创建随机项目并清理。[测试与验收](docs/09-testing.md)

## 部署与运维

1. 阅读[安全边界](docs/12-security.md)和[网络条件](docs/03-network-design.md)，确认授权范围与后端地址。
2. 选择[复用或部署服务端](docs/07-server-deployment.md)，再按[客户端接入](docs/08-client-deployment.md)配置私有环境。默认只注册固定响应 Demo。
3. 参照[增删代理](docs/06-configuration.md)、[升级回滚](docs/10-operations.md)和[故障排查](docs/11-troubleshooting.md)维护服务。

## 学习与审查

- [环境快照](docs/environment.md) · [学习路线](docs/00-learning-roadmap.md) · [进度](docs/progress.md) · [需求矩阵](docs/01-requirements.md)
- [架构](docs/02-architecture.md) · [运行决策](docs/adr/001-runtime.md) · [接口](docs/04-interface-design.md) · [连接时序](docs/05-process-design.md)
- [Git 流程](docs/13-git-workflow.md) · [阶段报告](docs/learning/01-project-init.md) · [面试复习](docs/14-interview.md) · [贡献指南](CONTRIBUTING.md) · [协作规则](AGENTS.md)
- [版本记录](CHANGELOG.md) · [发布清单](docs/release.md)

执行 `git log --graph --oneline --decorate --all` 查看分支历史。执行 `git log --first-parent --oneline develop` 查看按阶段集成的节点。
