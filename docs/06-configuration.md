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

## 项目增删

| 项目 | 本地 | 远端 | 初始状态 |
| --- | --- | --- | --- |
| Demo | 8000 | 18000 | 启用 |
| Tlias | 8080 | 18001 | examples/tlias.toml |
| Vue | 5173 | 18002 | 规划 |
| AI Agent | 9000 | 18003 | 规划 |

1. 取得授权并确认应用鉴权，先从目标网络请求后端，核实唯一业务标识。确认服务端允许该端口且未占用。
2. 以 examples/tlias.toml 为模板，在 client/config/proxies 下新建独立文件。name 和 remotePort 各自唯一，localIP 按实测填写，localPort 为应用监听点。开发调试接口、数据库和管理页面先从应用侧隔离。
3. 从根运行 `scripts/validate.sh client`。纯代理变化可用 `docker compose -f client/compose.yaml restart frpc`，会短暂中断同一客户端的连接。检查逐项注册结果并复测全部入口。环境变量变化需重建。
4. 撤销时将文件移出匹配目录，或改为 .toml.disabled 后缀。校验、重启、确认撤销项拒绝新连接且其余入口正常。最后按授权收回访问策略。若失败，恢复变更前文件并重复检查。

通配符会读取所有匹配的 TOML，即使文件被 Git 忽略。不要在该目录存放备份或私密配置。
