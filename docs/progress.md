# 开发计划与验收记录

Phase 0–9 已完成本地验收，记录见[发布复盘](learning/10-release.md)。后续按新任务安排。公网环境未验证。

| 阶段 | 分支 | 交付与验收依据 | 状态 |
| --- | --- | --- | --- |
| 0 初始化 | feature/project-init | 环境、分支、忽略规则、文档与可重放的审查命令 | 已验收 |
| 1 需求 | feature/requirements | 角色、用例、FR-01 至 FR-12、NFR 和追踪矩阵 | 已集成 |
| 2 设计 | feature/architecture | 版本依据、拓扑、时序、接口、配置、异常与网络 ADR | 设计已核对 |
| 3 本地实验 | feature/local-lab | 四个角色隔离，直连失败，经过隧道返回预期状态和正文 | 本地通过 |
| 4 服务端 | feature/frps-deployment | 服务端配置校验、日志、部署与复用说明 | 本地配置通过 |
| 5 客户端 | feature/frpc-deployment | WSL 网络实测、客户端校验与连接记录 | 本机路径通过 |
| 6 多代理 | feature/proxy-management | 独立代理文件、增删与更新验证 | 拆分配置通过 |
| 7 运维 | feature/operations | 检查、日志、升级和回滚流程 | 本地通过 |
| 8 集成 | feature/integration-tests | TC-01 至 TC-17、安全检查及验收报告 | 17 项本地通过 |
| 9 发布 | release/v1.0.0 | 文档、变更记录、矩阵与发布清单，验收批准后方可合入 main 并打标签 | 本地验收通过 |

## 待核实

- 已验证 Compose v5.8.1 与 v2.39.4。下次实验前仍需复查项目名和宿主端口。
- 本机已通过 host.docker.internal 访问 WSL 回环服务。云端现状与公网访问尚未验证。
- NFR-02 的独立开发者复核与 NFR-03 的原生 ECS 移植性验证待补。
