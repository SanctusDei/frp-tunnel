# 配置分层

```mermaid
flowchart TD
    E[.env 与 shell] -->|变量插值| Y[compose.yaml]
    Y --> V[显式 environment]
    Y --> M[只读绑定目录]
    M --> C[frpc.toml]
    M --> S[frps.toml]
    V --> R[FRP 模板渲染]
    C --> R
    S --> R
    R --> T[TOML 解析]
    T -->|客户端 includes| P[proxies/*.toml 同样渲染加载]
```

Compose 读取 .env，shell 中同名值可能优先。通过 environment 注入必要变量，挂载只提供文件。FRP 在进程启动时自行处理 `{{ .Envs.FRP_TOKEN }}`。字符串模板放在 TOML 引号内，整数使用数字。直接把 Compose 占位符写进挂载文件会留下原文。主配置顶层 includes 使用容器绝对路径，子文件只放代理。配置变动按[命令表](04-interface-design.md)生效。用 `verify -c` 验证语法，再查注册与请求。[官方配置说明](https://gofrp.org/zh-cn/docs/features/common/configure/) · [加载源码](https://github.com/fatedier/frp/blob/v0.73.0/pkg/config/load.go)
