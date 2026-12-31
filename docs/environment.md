# Phase 0 环境检查记录

2026-12-31，检查范围为当前 Ubuntu、其 Docker context 和本地常见配置路径。记录只保留必要的路径、版本和状态。

| 检查 | 观察 | 影响 |
| --- | --- | --- |
| 起始目录 | `~/projects/frp` 只有沙箱保留目录，Git 无法识别仓库，未见 AGENTS.md 或设计文件 | 原目录无可报告的分支、提交或暂存状态。建议路径原先不存在，在 `~/projects/frp-tunnel` 独立初始化 |
| Git | 2.43.0，user.name 和 user.email 均已配置 | 使用已有提交身份 |
| Linux | Ubuntu 24.04.5 LTS，发行版名 Ubuntu，内核 6.6.87.2-microsoft-standard-WSL2，x86_64 | WSL2，目标平台 linux/amd64 |
| Docker | CLI 和 Engine 均为 29.10.2，服务端报告 Docker Desktop，CLI 指向 /mnt/wsl/docker-desktop 下的工具 | WSL 集成。沙箱内 socket 访问被拒，授权只读复查能访问 daemon |
| Context | default 生效，端点 unix:///var/run/docker.sock，另有 desktop-linux | 本地 Unix 套接字也能指向 Desktop，单看名称无法判断引擎归属 |
| Compose | `docker compose version` 返回 v5.8.1 | 可调用插件命令，主版本与目标 V2 有差异。实验前复核目标版本兼容性 |
| TCP | WSL 的 `ss -lnt` 显示 53、3306、33060、18789、45005 | 未见 5173、7000、8000、8080、9000、18000–18099。Windows、Docker 转发及云端占用需分别确认 |
| FRP | WSL 进程名中未见 frpc 或 frps。当前引擎共两个容器，均匹配 frp 且为 exited | 保留原容器，实验前重新检查项目名和端口 |
| 配置 | 在 `~/projects/OpsProjects/frp/xfg-dev-tech-frp/docs/dev-ops/` 下发现 `frpc/config/frpc.toml` 和 `frps/config/frps.toml` | 只查文件名。未确认与旧容器的对应关系。搜索覆盖 projects、/etc、/opt、/usr/local 和 ~/.config 的可读路径，部分路径无法遍历 |

## 复查方法

在 WSL 中执行。只看操作系统、架构、版本和容器状态，避免输出环境变量或启动参数。

```sh
uname -mr
docker context show
docker compose version
docker info --format '{{.OperatingSystem}} {{.Architecture}} {{.ServerVersion}}'
docker ps -a --format '{{.Names}} {{.State}}'
ss -lnt
```

版本命令仅验证客户端工具。服务端信息可验证 API 连接。若权限受限，先核对当前执行环境与 context。端口快照只代表检查瞬间，后续需要从 frpc 所在网络实际请求 WSL 服务再决定访问地址。

## 上游资料快照

本次 GitHub Latest 指向 v0.73.0。Phase 2 设计前重新核对发布页和对应标签源码，逐项确认两端镜像来源、架构清单和入口、TOML 模板与 includes、Token、TLS、校验、重连及允许端口。当前未锁定部署版本或网络模式。

- [官方发布记录](https://github.com/fatedier/frp/releases/tag/v0.73.0)
- [官方文档](https://gofrp.org/zh-cn/docs/)
- [版本源码](https://github.com/fatedier/frp/tree/v0.73.0)
