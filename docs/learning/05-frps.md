# Phase 4 · 服务端部署

## 本阶段目标

FR-01、FR-03、FR-08 的服务端配置通过本地 verify。

## 解决的问题

已有实例可能占用控制端口。

## 新增与修改的文件

| 文件路径 | 操作类型 | 文件职责 | 重点关注内容 |
| --- | --- | --- | --- |
| `docs/07-server-deployment.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `server/.env.example` | 新增 | 参数与配置 | 服务端部署的输入与失败处理 |
| `server/compose.yaml` | 新增 | 编排和网络 | 服务端部署的输入与失败处理 |
| `server/config/frps.toml` | 新增 | 参数与配置 | 服务端部署的输入与失败处理 |
| `docs/progress.md` | 修改 | 阶段进度 | 核对适用范围与证据 |
| `docs/01-requirements.md` | 修改 | 验收追踪 | 核对适用范围与证据 |
| `docs/learning/05-frps.md` | 新增 | 学习复盘 | 核对适用范围与证据 |

## 核心配置详解

bindPort 对应控制监听，allowPorts 限制注册，force 要求 TLS。host 无端口转换。

## 程序运行流程

```mermaid
flowchart LR
    A[控制端口是什么] --> B[服务端部署]
    B --> C{注册受限吗}
    C -->|是| D[记录验证范围]
    C -->|否| E[按失败步骤排查]
```

默认规划 7000。仅允许 18000 至 18099。失败时按下方常见错误复核，再执行相同验证。

## Git 提交记录

- d3ba143 feat(server): 添加frps配置、环境变量模板及容器运行策略
- 31844fe docs(server): 说明独立部署、最小开放与已有实例复用

## Git Diff 学习指南

在 feature/frps-deployment 上，`git status` 查看工作区，`git branch -avv` 核对引用，`git log --oneline --graph --decorate --all` 看分叉。`git diff` 比较工作区与暂存区，`git diff --cached` 对比暂存区和 HEAD。提交后三者一致时两者为空。合并前用 `git diff develop...HEAD` 查看本期补丁，加 --stat 统计文件。合并后用以下固定起点。

```sh
git show d3ba143
git diff d3ba143^ 31844fe
git diff --stat d3ba143^ feature/frps-deployment
git show feature/frps-deployment
```

依次看首次提交、实现差异、含复盘的统计和分支末次提交。

## 手动验证

```sh
scripts/validate.sh server
```

本地配置通过。FR-01、FR-03、FR-08 的服务端配置通过本地 verify。

## 常见错误

- 缺凭据先检查 .env
- 冲突时优先复用
- 越界时重新申请入口

## 思考题

1. 控制端口是什么？
2. 注册受限吗？
3. 如何确认已生效？

## 面试问题

如何验证服务端部署？查监听和真实入口响应。

## 思考题答案

1. 默认规划 7000。
2. 仅允许 18000 至 18099。
3. 查监听和真实入口响应。
