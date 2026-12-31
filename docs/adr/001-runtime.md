# ADR 001 运行基线

决定采用同版官方 fatedier/frps:v0.73.0 与 fatedier/frpc:v0.73.0。GitHub Latest 查询指向该版本。官方构建同时发布 Docker Hub 和 ghcr.io/fatedier，目标为 linux/amd64、arm/v7、arm64、ppc64le。本机拉取并 inspect 确认 amd64 入口为 /usr/bin/frps 与 /usr/bin/frpc，Compose 只提供参数。[发布](https://github.com/fatedier/frp/releases/tag/v0.73.0) · [构建工作流](https://github.com/fatedier/frp/blob/v0.73.0/.github/workflows/build-and-push-image.yml)

两端 TOML、Token、TLS。服务端 host 简化动态监听，但需独立核对宿主暴露。客户端 bridge 保留隔离，WSL 路径以实测为准。实验划分三个网络，访问者与后端分离。选 Compose 插件语法，现机版本 v5.8.1，另用临时 v2.39.4 插件实测两端配置和 17 项集成用例通过。
