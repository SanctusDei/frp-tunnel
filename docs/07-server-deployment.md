# ECS 手动部署与复用

先在获准的 Linux 主机运行 `docker info`、`docker compose version`、`docker compose ls`、`ss -lnt`。核对 7000、业务端口、既有容器和 systemd 服务。已有 frps 时优先向维护者确认版本、Token 来源、TLS 要求和可分配端口。按已有服务调整客户端 serverPort 和代理入口，仅连接获准实例。存在冲突时停止新建流程。

新建时在独立项目目录放置 server 子树。host 模式下 Linux 容器直接使用宿主监听，按来源限制控制端口，只给实际访问者放行业务端口。allowPorts 仅限制可注册范围。若当前来源不固定，先确定安全访问方案。管理接口默认关闭。

在仓库根目录首次创建凭据，使用受控渠道将相同值交给客户端。已有文件时命令拒绝覆盖。

```sh
(umask 077; set -C; openssl rand -hex 32 | sed 's/^/FRP_TOKEN=/' > server/.env)
scripts/validate.sh server
cd server
docker compose pull
docker compose up -d
docker compose ps
docker compose logs --tail 30 frps
ss -lnt
```

逐步确认校验成功、进程运行、7000 监听，客户端注册后再检查 18000。若登录失败先对照版本、凭据来源与 TLS。配置目录只读，日志文件每份 10m、最多三份。WSL 接入见[客户端](08-client-deployment.md)，升级前阅读[运维流程](10-operations.md)。
