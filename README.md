# frp-tunnel

通过官方 FRP v0.73.0 和 Docker Compose 转发授权的开发服务。仓库提供隔离实验、ECS 服务端模板、WSL 客户端模板和恢复演练。v1.0.0 的验收范围是本地实验与配置校验。真实 ECS、安全组、公网访问和第三方回调待验证。

## 快速上手：从公网访问 WSL 中的服务

**已有 frps 的用户从第 2 步开始。** 先确认服务端地址、控制端口、Token、TLS 和可用业务端口。下文假设控制端口为 TCP 7000。若已有服务端使用其他端口，修改 [client/config/frpc.toml](client/config/frpc.toml) 的 `serverPort`。本项目校验脚本要求 64 位随机十六进制 Token，旧服务的凭据格式不同请先看[复用说明](docs/10-operations.md)。

| 访问目标 | WSL 本地端口 | 外部访问地址 | 启用方式 |
| --- | --- | --- | --- |
| HTTP Demo | 8000 | `http://云服务器公网IP:18000/` | 默认启用 |
| Spring Boot | 8080 | `http://云服务器公网IP:18001/你的接口路径` | 第 3 步添加 |

在 ECS 安全组和主机防火墙中，控制端口仅允许客户端出口公网 IP，业务端口仅允许授权访问者来源。按需开放 18000 或 18001。FRP Token 用于客户端登录，访问者仍需业务鉴权。示例入口为明文 HTTP，只用非敏感数据测试。

### 1. 在 Ubuntu ECS 上启动 frps

两端需要 Docker、`docker compose` 和 Python 3。新服务器还需要 OpenSSL 和私有仓库读取权限。以下命令从服务器的登录目录开始。已有仓库时直接进入项目根目录。

```sh
git clone git@github.com:SanctusDei/frp-tunnel.git
cd frp-tunnel
(umask 077; set -C; printf 'FRP_TOKEN=%s\n' "$(openssl rand -hex 32)" > server/.env)
scripts/validate.sh server && docker compose -f server/compose.yaml up -d
docker compose -f server/compose.yaml ps
```

确认 frps 运行。首次生成命令会保护已有的 `server/.env`。用受控方式将文件中的 `FRP_TOKEN` 值交给客户端，保管好两端的 `.env`。

### 2. 在 WSL 启动 frpc，验证穿透

打开第一个 WSL 终端，启动测试服务并保持运行。

```sh
cd ~/projects/frp-tunnel
python3 examples/http-demo/demo.py
```

打开第二个 WSL 终端，后续客户端命令均在项目根目录执行。

```sh
cd ~/projects/frp-tunnel
curl -i http://127.0.0.1:8000/
(umask 077; set -C; cat client/.env.example > client/.env)
vim client/.env
```

填入 `FRP_TOKEN` 和 `FRP_SERVER`。后者只填 ECS 公网 IPv4 或主机名，省略协议和端口。本机 Docker Desktop 已实测可用 `DEMO_HOST=host.docker.internal`。其他环境见[网络说明](docs/03-network-design.md)。

```sh
scripts/validate.sh client && docker compose -f client/compose.yaml up -d
docker compose -f client/compose.yaml logs --tail 30 frpc
```

看到 `login to server success` 和 `[demo] start proxy success` 后，在**获准的外部设备**上打开 `http://云服务器公网IP:18000/`，把地址替换成实际公网 IP。预期得到 HTTP 200 和以下内容。

```json
{"service":"frp-demo","message":"Hello FRP"}
```

### 3. 将 Spring Boot 的 8080 映射到 18001

启动 Spring Boot，先在 WSL 确认自己的接口能访问。确认服务端允许 18001 且端口空闲，再在第二个终端执行。

```sh
cp -n examples/tlias.toml client/config/proxies/tlias.toml
scripts/validate.sh client && docker compose -f client/compose.yaml restart frpc
docker compose -f client/compose.yaml logs --tail 30 frpc
```

外部访问保留原接口路径。例如 `http://localhost:8080/hello` 对应 `http://云服务器公网IP:18001/hello`。其他项目可复制[代理示例](examples/tlias.toml)，分别修改 `name`、`localIP`、`localPort` 和 `remotePort`。同一客户端重启时所有代理会短暂中断。

### 4. 停止演示与日常维护

只撤销 Demo 时，在第一个终端按 Ctrl+C 停止 Python，再在第二个终端执行以下命令。确认 18000 无法再访问、18001 仍可用，并收回 18000 的入站规则。

```sh
mv -n client/config/proxies/demo.toml client/config/proxies/demo.toml.disabled
scripts/validate.sh client && docker compose -f client/compose.yaml restart frpc
```

恢复时把文件名改回 `demo.toml`，启动 Demo 并重新校验、重启。此操作会改变 Git 工作区，保留为本机配置即可。

| 目的 | 在 WSL 项目根目录执行 |
| --- | --- |
| 查看状态 | `docker compose -f client/compose.yaml ps -a` |
| 跟随日志 | `docker compose -f client/compose.yaml logs -f frpc` |
| 暂停全部代理 | `docker compose -f client/compose.yaml stop` |
| 恢复已停止的客户端 | `docker compose -f client/compose.yaml start` |
| 修改 .env 后重建 | `scripts/validate.sh client && docker compose -f client/compose.yaml up -d --force-recreate` |

电脑休眠或 WSL 关闭会影响穿透。登录失败、端口冲突或注册成功但访问失败时，按[故障排查手册](docs/11-troubleshooting.md)逐步定位。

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
