# frp-tunnel

公网访问 `ECS:18000` → frps → frpc → 本机 HTTP 服务 `:8000`。两端使用 Docker Compose 和 frp v0.73.0。

## 1. 公网服务器（Linux）

从仓库根目录进入服务端目录。首次使用时复制模板，用 `openssl rand -hex 32` 生成随机值，填入 `.env` 的 `FRP_TOKEN`。已有配置请保留。

```sh
cd server
cp -n .env.example .env
chmod 600 .env
# 编辑 .env 后启动
docker compose up -d
```

TCP 7000 供客户端连接，18000 供访问者使用。安全组和防火墙只允许所需来源。Token 用于 frpc 认证，访问者无需 Token 即可访问转发的 HTTP 服务。

## 2. 内网客户端（WSL + Docker Desktop）

先确认本机服务可用，再从仓库根目录执行以下命令。

```sh
curl -i http://127.0.0.1:8000/
cd client
cp -n .env.example .env
chmod 600 .env
# 编辑 .env 后启动
docker compose up -d
```

- `FRP_SERVER` 填 ECS 公网 IP 或域名，不带协议和端口。
- `FRP_TOKEN` 与服务端一致。
- `DEMO_HOST` 默认是 `host.docker.internal`。如果容器无法解析或连接它，改填容器能访问的后端地址。

从允许访问的外部网络运行 `curl -i http://<ECS公网IP>:18000/`，与本机响应的状态码和内容对比。

## 维护

在对应目录运行 `docker compose logs --tail 50` 排错，`docker compose down` 停止。修改 `.env` 或 TOML 后运行 `docker compose up -d --force-recreate`。

在 `client/config/proxies/demo.toml` 中修改本地端口 `localPort` 和公网端口 `remotePort`。公网端口须在服务端允许的 18000–18099 范围内，并同步检查入站规则。

直接在 main 提交和推送。只提交模板，勿提交真实地址、凭据或日志。
