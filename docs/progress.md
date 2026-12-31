# 开发计划与验收记录

Phase 0 已验收并合入 develop（a5deaf1）。当前为 Phase 1，[需求文档](01-requirements.md) 已完成，等待审查。运行验收尚未开始。下一项为 Phase 2，需取得合并和继续开发的明确指令。后续分支为计划名称。

| 阶段 | 分支 | 交付与验收依据 | 状态 |
| --- | --- | --- | --- |
| 0 初始化 | feature/project-init | 环境、分支、忽略规则、文档与可重放的审查命令 | 已验收 |
| 1 需求 | feature/requirements | 角色、用例、FR-01 至 FR-12、NFR 和追踪矩阵 | 待审查 |
| 2 设计 | feature/architecture | 版本依据、拓扑、时序、接口、配置、异常与网络 ADR | 待开始 |
| 3 本地实验 | feature/local-lab | 四个角色隔离，直连失败，经过隧道返回预期状态和正文 | 待开始 |
| 4 服务端 | feature/frps-deployment | 服务端配置校验、日志、部署与复用说明 | 待开始 |
| 5 客户端 | feature/frpc-deployment | WSL 网络实测、客户端校验与连接记录 | 待开始 |
| 6 多代理 | feature/proxy-management | 独立代理文件、增删与更新验证 | 待开始 |
| 7 运维 | feature/operations | 检查、日志、升级和回滚流程 | 待开始 |
| 8 集成 | feature/integration-tests | TC-01 至 TC-17、安全检查及验收报告 | 待开始 |
| 9 发布 | release/v1.0.0 | 文档、变更记录、矩阵与发布清单，验收批准后方可合入 main 并打标签 | 待开始 |

## 待核实

- 实验前核对 Compose v5.8.1 与目标 V2 的兼容性，复查旧容器、项目名和宿主端口。
- 网络选型前验证 Desktop 容器到 WSL 应用的访问路径。云端现状与公网访问尚未验证。
- 每阶段结束更新本表，区分实现完成、待审查和已验收。自 Phase 1 起同步维护需求追踪矩阵。
