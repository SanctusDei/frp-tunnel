# 接口契约

## 网络接口

验证命令从仓库根执行，针对独立实验。变量 lab 指向 tests/integration/lab.sh。HTTP 探测由脚本在访问者容器执行。

| 编号与方向 | 协议与目标 | 输入 → 输出 | 认证与加密 | 异常与验证 |
| --- | --- | --- | --- | --- |
| IF-01 frpc → frps | TCP frps:7000 | 登录和注册 → 注册结果 | Token、TLS | 超时或认证失败，`$lab logs frpc` |
| IF-02 访问者 → frps | TCP frps:18000 | HTTP 字节 → 响应字节 | Demo 明文匿名，实际业务自行鉴权 | 冲突或入口拒绝，`$lab probe` |
| IF-03 frpc → 后端 | TCP demo:8000 | 转发字节 → 应用数据 | 实验内网明文无认证 | 监听错误，`$lab logs demo` 核对到达记录 |
| IF-04 测试客户端 → Demo | HTTP demo:8000 | GET / → 200 与 JSON | 内网明文匿名 | 路径错误返回 404，`$lab baseline` |

## 配置接口

必填列表示本项目约束。默认值取自 v0.73.0 的 Go 类型和 Complete 方法，零值不代表项目允许省略。[客户端](https://github.com/fatedier/frp/blob/v0.73.0/pkg/config/v1/client.go) · [服务端](https://github.com/fatedier/frp/blob/v0.73.0/pkg/config/v1/server.go) · [代理](https://github.com/fatedier/frp/blob/v0.73.0/pkg/config/v1/proxy.go)

| 字段 | 所属 | 类型 | 必填 | 上游默认 | 示例 | 作用与错误影响 |
| --- | --- | --- | --- | --- | --- | --- |
| serverAddr | frpc | 字符串 | 是 | 0.0.0.0 | frps | 服务端地址，错误导致无法登录 |
| serverPort | frpc | 整数 | 是 | 7000 | 7000 | 连接目标端口，须匹配监听 |
| bindPort | frps | 整数 | 是 | 7000 | 7000 | 控制监听，冲突会退出 |
| auth.method | 两端 | 字符串 | 是 | token | token | 认证方法不匹配会失败 |
| auth.token | 两端 | 字符串 | 是 | 空 | 环境引用 | 共享凭据，错值拒绝登录 |
| localIP | 代理 | 字符串 | 是 | 127.0.0.1 | demo | 后端地址，可能误连自身 |
| localPort | 代理 | 整数 | 是 | 零值 0 | 8000 | 后端监听，错误导致访问失败 |
| remotePort | 代理 | 整数 | 是 | 0 随机分配 | 18000 | 入口端口，冲突无法注册 |
| includes | frpc | 字符串数组 | 是 | 空 | /etc/frp/proxies/*.toml | 加载子文件，路径不匹配会漏代理 |
| allowPorts | frps | 范围数组 | 是 | 空时不限 | 18000–18099 | 限制注册，越界被拒 |

## 运维命令

分别在 server 或 client 目录执行 docker compose 加下表参数。服务名可选 frps 或 frpc。操作前确认项目身份。

| 参数 | 预期与成功条件 | 常见错误 |
| --- | --- | --- |
| config -q | 静默返回零，检查变量和模型 | 缺变量，避免直接输出渲染结果 |
| up -d | 创建或协调后后台运行，ps 检查状态 | 端口冲突 |
| start | 启动已建的停止实例 | down 后无实例 |
| stop | 停止并保留实例 | 项目名错误 |
| restart | 重启已有实例，重读挂载内容 | 环境变量仍用旧值 |
| down | 停止并移除项目容器和受管网络 | 误选项目，先查 ps -a |
| pull | 获取指定镜像，核实摘要 | 仓库不可达 |
| up -d --force-recreate | 用最新配置重建，核实新容器 ID | 无效挂载 |
| ps -a | 核对运行状态及退出码 | 错误目录 |
| logs -f --tail 50 | 跟随新事件，Ctrl+C 退出 | 历史已轮转 |

在根目录运行 `scripts/validate.sh client` 或 `scripts/validate.sh server` 检查 FRP。访问端用 `curl -fsS --max-time 5 http://127.0.0.1:18000/` 比对状态和正文，超时逐跳检查。环境或 Compose 修改后重建，纯目录内 TOML 修改后校验再 restart。[Compose up](https://docs.docker.com/reference/cli/docker/compose/up/)
