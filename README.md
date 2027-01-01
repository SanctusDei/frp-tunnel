# frp-tunnel

公网访问 `ECS:18000` → frps → frpc → 本机 HTTP 服务 `:8000`。两端使用 Docker Compose 和 frp v0.73.0。

## 1. 公网服务器（Linux）

两端都需要 Bash、Docker 和支持 `up --wait` 的 Compose 插件。在各自机器的仓库根目录执行命令。

```sh
./deploy.sh server
```

首次启动用 OpenSSL 生成随机 Token，保存到 `server/.env`。请在服务器上私下查看并安全传给客户端。

TCP 7000 供客户端连接，18000 供访问者使用。安全组和防火墙只允许所需来源。Token 用于 frpc 认证，访问者无需 Token 即可访问转发的 HTTP 服务。

## 2. 内网客户端（WSL + Docker Desktop）

启动本机 HTTP 服务后执行以下命令，按提示输入 ECS 地址和服务端 Token（输入时隐藏）。

```sh
curl -i http://127.0.0.1:8000/
./deploy.sh client
```

无人值守部署可在运行前通过环境变量注入下列配置。服务端只需 `FRP_TOKEN`。已有 `.env` 时部署命令保留非空值，只补齐缺失或留空的字段。

- `FRP_SERVER` 填 ECS 公网 IP 或域名，不带协议和端口。
- `FRP_TOKEN` 与服务端一致。
- `DEMO_HOST` 默认是 `host.docker.internal`。如果容器无法解析或连接它，改填容器能访问的后端地址。

从允许访问的外部网络运行 `curl -i http://<ECS公网IP>:18000/`，与本机响应的状态码和内容对比。

### 修改客户端地址或 Token

运行 `./deploy.sh client config`，依次输入 ECS 地址和 Token。按回车保留已有值，Token 输入时隐藏。两项都保留时跳过重启。

脚本先用临时配置校验，通过后保存到 `client/.env` 并重建客户端。校验无法确认服务端地址是否可达或 Token 是否匹配，请检查客户端登录日志和实际转发结果。

## 维护

脚本优先直接访问 Docker。若本机默认套接字拒绝访问，无论账号尚未入组还是组权限尚未生效，脚本都会尝试通过 `sudo` 以当前用户和 `docker` 组运行 Docker 命令。按提示输入系统密码即可，无需 `newgrp`。脚本不会修改组成员或套接字权限。非交互运行时需已有 Docker 权限或无需输入密码的 sudo 授权。

```sh
./deploy.sh client check    # 用临时容器校验配置，可能拉取镜像
./deploy.sh client status   # 查看容器状态
./deploy.sh client down     # 停止并移除该端容器
```

服务端将 `client` 换成 `server`。修改配置后重新运行部署命令，会重建该端容器并短暂中断连接。排错可进入对应目录执行 `docker compose logs --tail 50`。

在 `client/config/proxies/demo.toml` 中修改本地端口 `localPort` 和公网端口 `remotePort`。公网端口须在服务端允许的 18000–18099 范围内，并同步检查入站规则。

直接在 main 提交和推送。只提交模板，勿提交真实地址、凭据或日志。
