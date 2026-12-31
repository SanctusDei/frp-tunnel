# 可重复实验与验收报告

## 演示与冒烟

从仓库根执行，先确认 18000 和 frp-tunnel-lab 项目名可用。要求 Python 3、Docker Compose 插件、OpenSSL、curl 和本地 Docker context。首次调用在实验目录创建私有 .env。停止后保留该文件供下次使用。

```sh
lab=tests/integration/lab.sh
$lab up
$lab ps
scripts/smoke-test.sh
$lab logs demo
$lab down
```

冒烟依次验证后端内网基准、访问者直连受阻、经 frps 转发、宿主回环入口。2026-12-31 实测四项成功。首次启动观察到服务名短暂解析失败，客户端自动重试并完成注册。若前一步失败，查日志后再清理本实验。down 只用于本项目创建的实验资源。

## 集成测试

下表每个用例的共同前置条件为上述工具、可拉取官方 0.72.0 和 0.73.0 镜像、可创建独立网络，并可由 Docker 读取临时目录。每项的执行命令均为以下完整套件命令，按编号查看输出。用例依赖前序状态，脚本先测拒绝路径再恢复正常凭据。

```sh
python3 tests/integration/run.py
```

套件生成随机项目名、随机凭据和临时配置副本，复用实验网络拓扑，取消宿主端口，使用生产 TOML。测试会注入故障，结束时通过 finally 回收当前项目。两次运行均在 Desktop 29.10.2、Compose v5.8.1、WSL2 amd64 完成。首次执行通过 17 项，第二次加入断网验证后再次全部通过。

| 编号 | 对应需求 | 名称 | 执行步骤 | 预期 | 实际 | 状态 |
| --- | --- | --- | --- | --- | --- | --- |
| TC-01 | FR-08 | Compose 配置校验 | 生成独立模型，config -q | 返回零 | 静默成功 | PASS |
| TC-02 | FR-08 | FRP 配置校验 | 对复制的两端配置分别 run --rm 执行 verify | 均返回零 | 两端通过 | PASS |
| TC-03 | FR-01 | 服务端正常启动 | 启动 frps 和应用，检查监听日志 | 出现监听事件 | 检测到 listen | PASS |
| TC-04 | FR-02 | 客户端正常连接 | 恢复正确凭据并重建客户端 | 成功登录 | login to server success | PASS |
| TC-05 | FR-03 | 正确 Token 认证 | 登录后等候 Demo 注册 | 允许代理 | start proxy success | PASS |
| TC-06 | FR-03 | 错误 Token 认证 | 先注入随机错误值，观察登录和入口 | 拒绝且请求失败 | token in login 错误且无响应 | PASS |
| TC-07 | FR-04、FR-09 | HTTP 正常转发 | 取基准，经 visitor 访问并追查来源 | 200 与基准一致 | frp-demo 和 Hello FRP，来源为 frpc IP | PASS |
| TC-08 | FR-05 | 多代理同时工作 | 添加第二后端和 18001，重启并交替请求 | 两个响应不同 | second 和 frp-demo 均匹配 | PASS |
| TC-09 | FR-12 | 后端停止 | 停止 Demo 探测，再启动 | 先失败后恢复 | 失败后重新通过 | PASS |
| TC-10 | FR-04、FR-05 | 代理端口冲突 | 第二项重复申请 18000 | 拒绝重复端口 | port already used | PASS |
| TC-11 | FR-06、FR-10 | 客户端重启恢复 | 主动停启后向实验客户端 PID 1 发送 QUIT | 入口恢复，异常后计数增加 | 两种恢复成功 | PASS |
| TC-12 | FR-06、FR-10 | 服务端重启恢复 | 对实验服务端执行相同步骤 | 客户端重连，计数增加 | 恢复后响应一致 | PASS |
| TC-13 | FR-01、FR-04 | 越界注册 | 申请 18100，检查日志与入口 | 拒绝 | port not allowed 且探测失败 | PASS |
| TC-14 | FR-08 | 配置错误 | 临时写入损坏的代理表，再执行 verify | 非零且原入口工作 | 错误被拦截，原响应正常 | PASS |
| TC-15 | FR-09 | 网络隔离 | visitor 直接连接后端真实 IP 的 8000 | 连接失败 | TCP 直连受阻 | PASS |
| TC-16 | FR-05 | 配置更新 | 撤销第二文件并重启 | 仅第一项可用 | 18001 失败，18000 正常 | PASS |
| TC-17 | FR-11 | 版本回滚 | 两端依次使用 0.72、0.73、0.72，检查每次版本和响应 | 可回退 | 镜像标签和请求均符合预期 | PASS |

第二轮额外测试从客户端断开 tunnel 网络，确认请求失败后重接。自断开至首次复验成功用时 3.6 秒，包含探测时间。该样本仅描述本次实验。TC-17 使用两版兼容的相同配置快照。真实云端升级、跨网延迟、安全组、Windows 其他主机、第三方平台回调均为 NOT RUN。

用例在失败处停止，后续编号应记 NOT RUN。保存输出时记录提交、平台与失败步骤，日志先脱敏。检查版本与挂载后在新项目中复测。

## 发布复核

在独立临时 Docker CLI 配置目录加载官方 Compose v2.39.4，按发布方 SHA-256 清单核对插件后，通过 docker compose 命令执行同一套件。17 项再次通过，断网到首次请求恢复为 4.0 秒。两端部署模板分别使用临时随机值通过 scripts/validate.sh。宿主默认插件仍为 v5.8.1。[Compose V2 发布页](https://github.com/docker/compose/releases/tag/v2.39.4)

另用实验项目执行 `docker compose logs --tail 0 -f demo` 捕获新 GET 请求，inspect 两端日志驱动为 json-file、max-size 5m、max-file 2。生产模板的上限为 10m 和 3 份。未做磁盘满载测试。
