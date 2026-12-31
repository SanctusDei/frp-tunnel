# 从失败请求定位故障

先记录故障时间、入口、预期服务、最后成功版本与影响范围。先看只读证据，再决定维护动作。实验日志用 `tests/integration/lab.sh logs frpc`，部署日志在各端目录用 `docker compose logs --since 10m --tail 50`。

| 现象 | 先查什么 | 如何修复和复验 |
| --- | --- | --- |
| 进程退出或频繁重启 | docker compose ps -a、退出码和最近日志 | 校验必需变量、配置和只读挂载。用 ss -lnt 查端口，在维护窗口恢复原配置 |
| 登录超时 | serverAddr、serverPort、7000 监听与出站路径 | 对照授权来源、路由和防火墙记录。恢复网络后观察重连 |
| lookup frps 失败 | 是否同属 tunnel 网络，服务端是否已启动 | 启动先后导致的短暂失败可等重试，持续失败再查服务名和网络 |
| token in login | 两端凭据授权来源和 shell 覆盖 | 经安全渠道同步后重建，验证登录。避免打印变量 |
| port already used | 代理清单与既有监听 | 申请独立端口并撤回冲突项，保留原实例 |
| port not allowed | 比较 remotePort 和 allowPorts | 改用已授权入口，重新检查注册 |
| 能注册但请求失败 | 在客户端网络对后端直测，查本地进程及监听地址 | 恢复应用，修正 localIP 与 localPort，再比对响应 |
| 本地正常而公网超时 | 真实访问来源、ECS 公网映射、安全组与主机策略 | 由维护者按具体来源和端口审批访问，复测公网入口 |
| 配置未生效 | 子文件匹配、目录挂载和实际容器创建时间 | 纯 TOML 重启，Compose 或环境变化重建 |
| 休眠恢复后离线 | WSL、Desktop 引擎、本地进程、两端登录 | 逐层恢复后重新请求，记录耗时与干预 |

访问失败时可先运行 `scripts/check-env.sh`，然后按[测试手册](09-testing.md)在独立实验复现。涉及真实业务时不要做故障注入。回滚参考[运维手册](10-operations.md)。

## 快速定位 Tlias 访问故障

在 WSL 项目根目录执行。最后两条需要 frpc 容器正在运行。命令只显示状态信息，避免打印完整响应和凭据。

```sh
docker compose -f client/compose.yaml ps -a
docker compose -f client/compose.yaml logs --since 5m --tail 40 frpc
curl -sS -o /dev/null -w '页面 %{http_code}\n' http://127.0.0.1:8090/
curl -sS -o /dev/null -w '接口 %{http_code}\n' http://127.0.0.1:8090/api/depts
docker compose -f client/compose.yaml exec -T frpc wget -T 5 -S -O /dev/null http://host.docker.internal:8090/
docker compose -f client/compose.yaml exec -T frpc wget -T 5 -S -O /dev/null http://host.docker.internal:8090/api/depts
```

| 结果 | 下一步 |
| --- | --- |
| 本地首页连接被拒 | 确认 Nginx 正在监听 8090。检查前端静态文件和反向代理配置 |
| WSL 正常，容器访问失败 | 检查 Desktop 集成与 localIP。从容器访问 127.0.0.1 会指向容器自身 |
| 公网首页直接返回 401 | 核查实际加载的 tlias.toml 是否误配成后端 8080。前端入口应指向 8090 |
| 首页返回 200，未登录请求 /api/depts 返回 401 | 受保护接口拒绝匿名请求时 wget 会返回非零。使用授权测试账号验证登录后业务 |
| 首页正常，接口返回 502 | 检查 Spring Boot 是否监听 8080，以及 Nginx 的上游地址 |
| 页面加载后请求发往 localhost | 浏览器会访问使用者自己的设备。改用相对路径 /api，重新构建并部署前端 |
| 日志先出现 EOF 后又登录成功 | 按时间查看最近一次启动的注册结果。持续 EOF 时对照服务端同一时间段日志、端口和 TLS 设置 |

## 初次部署常见提示

- `destination path ... already exists` 表示目录已有内容。先用 `git status -sb` 确认所在仓库，复用正确的已有目录。
- `cannot overwrite existing file` 表示首次创建命令保护了已有文件。用 `ls -l server/.env` 或 `ls -l client/.env` 查看权限，保留双方已配对的凭据。
- 校验长时间无输出时，脚本可能正在等待镜像。分别在对应主机的仓库根目录运行 `docker compose -f server/compose.yaml pull` 或 `docker compose -f client/compose.yaml pull`，查看具体错误。
- 镜像报 `not found` 时先核对版本和当前引擎的镜像来源。可用 `docker pull ghcr.io/fatedier/frps:v0.73.0` 检查[官方另一发布地址](adr/001-runtime.md)。若决定使用该地址，需同步修改对应服务的 Compose 镜像引用，再校验并重建。客户端使用同版本 frpc。
