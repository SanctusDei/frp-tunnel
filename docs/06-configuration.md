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

## 新增应用

在 WSL 仓库根目录操作。`client/config/frpc.toml` 已设置 `includes = ["/etc/frp/proxies/*.toml"]`。只有 `client/config/proxies/` 下匹配的文件会加载，修改 `examples/` 里的模板不会改变运行中的代理。每个应用单独维护一个文件。

| 应用 | 本地端口 | 远端端口 | 文件或状态 |
| --- | --- | --- | --- |
| HTTP Demo | 8000 | 18000 | 默认 demo.toml |
| Tlias 前端 | 8090 | 18001 | [单入口方案](../README.md#接入-tlias)，Nginx 代理 API |
| Tlias 后端 | 8080 | 18001 | examples/tlias.toml，和前端方案二选一 |
| AI Agent | 9000 | 18002 | 下方演示，按需启用 |
| 其他 Web 应用 | 5173 | 18003 | 端口规划示例 |

### 示例：添加 AI Agent

1. 先确认本地 9000 服务已启动，业务鉴权、限流和访问权限已配置。核实服务端允许目标端口且该端口空闲。默认范围是 18000–18099。安全组与防火墙按来源单独放行所需入口。
2. 在 WSL 执行 `vim client/config/proxies/agent.toml`，写入以下配置。每个代理的 `name` 和 `remotePort` 各自唯一。
3. 按下节校验并应用。确认新日志出现 `[agent] start proxy success`，再从授权设备访问 `http://云服务器公网IP:18002/实际接口路径`，核对状态、业务标识和应用日志。其他入口也应能正常访问。

```toml
[[proxies]]
name = "agent"
type = "tcp"
localIP = "host.docker.internal"
localPort = 9000
remotePort = 18002
```

`type = "tcp"` 会转发整个端口，路径和请求方法与应用一致。`localIP` 是 frpc 容器能访问的目标，`localPort` 是应用监听端口，`remotePort` 是云服务器上的入口。本机 Docker Desktop 已验证宿主入口。其他容器可采用[共享网络和服务名](08-client-deployment.md)。对于同一网络、同一允许范围内的新代理，通常只需更新客户端代理文件。

## 应用变更

所有命令均从 WSL 仓库根目录执行。先校验，失败时保留当前运行状态，修复文件再试。

```sh
scripts/validate.sh client
```

**校验成功后按情况选一条命令。** 重启和重建都会短暂中断同一客户端上的所有代理。

| 场景 | 命令 |
| --- | --- |
| 运行中，只改了 TOML 或增删代理文件 | `docker compose -f client/compose.yaml restart frpc` |
| 已暂停，只改了 TOML | 准备恢复时执行 `docker compose -f client/compose.yaml start frpc` |
| 初次部署或容器已移除 | `docker compose -f client/compose.yaml up -d` |
| 修改 client/.env 或 Compose | 准备恢复时执行 `docker compose -f client/compose.yaml up -d --force-recreate` |

```sh
docker compose -f client/compose.yaml ps -a
docker compose -f client/compose.yaml logs --since 2m --tail 40 frpc
```

校验检查配置格式，端口是否可注册需要查看最新启动日志。若失败，移出新增文件或恢复原文件，再校验、应用并复测之前可用的入口。

## 单独停用与恢复

例如只停用 Agent，将文件移出 `*.toml` 的匹配范围。下列命令会保护已有目标文件。执行后按上节校验并应用。

```sh
p=client/config/proxies/agent.toml
test ! -e "$p.disabled" && mv "$p" "$p.disabled"
```

确认新请求无法通过 18002，其他入口仍正常。长期停用时收回相应入站规则。需要恢复时执行下列命令，再校验、应用并核查入站规则。

```sh
p=client/config/proxies/agent.toml
test ! -e "$p" && mv "$p.disabled" "$p"
```

将上面文件名替换为 `demo.toml` 或 `tlias.toml` 即可管理相应应用。停用 Demo 后仍需在 client/.env 中保留 DEMO_HOST。若命令未执行，先核查原文件和目标文件是否同时存在。

```sh
ls -l client/config/proxies/
git status --short -- client/config/proxies/
```

Git 忽略规则与 FRP 加载规则彼此独立。停用已跟踪的 Demo 会产生 Git 差异。提交代码时排除本机配置、备份和停用文件。
