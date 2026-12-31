# Phase 5 · 客户端接入

## 本阶段目标

FR-02、NFR-03 完成 Desktop 到 WSL 回环后端的实测和客户端配置校验。

## 解决的问题

容器回环无法直接定位 WSL 进程。

## 新增与修改的文件

| 文件路径 | 操作类型 | 文件职责 | 重点关注内容 |
| --- | --- | --- | --- |
| `client/.env.example` | 新增 | 参数与配置 | 客户端接入的输入与失败处理 |
| `client/compose.yaml` | 新增 | 编排和网络 | 客户端接入的输入与失败处理 |
| `client/config/frpc.toml` | 新增 | 参数与配置 | 客户端接入的输入与失败处理 |
| `docs/08-client-deployment.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `docs/progress.md` | 修改 | 阶段进度 | 核对适用范围与证据 |
| `docs/01-requirements.md` | 修改 | 验收追踪 | 核对适用范围与证据 |
| `docs/learning/06-frpc.md` | 新增 | 学习复盘 | 核对适用范围与证据 |

## 核心配置详解

FRP_SERVER 定位服务端，DEMO_HOST 定位后端。loginFailExit 关闭后首次失败继续尝试。

## 程序运行流程

```mermaid
flowchart LR
    A[哪个地址能到 WSL] --> B[客户端接入]
    B --> C{注册即代表可用吗}
    C -->|是| D[记录验证范围]
    C -->|否| E[按失败步骤排查]
```

本机用 host.docker.internal。必须实际请求。失败时按下方常见错误复核，再执行相同验证。

## Git 提交记录

- e38afaf feat(client): 添加frpc配置、环境变量模板及容器运行策略
- eabee43 docs(client): 记录Desktop访问WSL的实测路径与接入步骤

## Git Diff 学习指南

在 feature/frpc-deployment 上，`git status` 查看工作区，`git branch -avv` 核对引用，`git log --oneline --graph --decorate --all` 看分叉。`git diff` 比较工作区与暂存区，`git diff --cached` 对比暂存区和 HEAD。提交后三者一致时两者为空。合并前用 `git diff develop...HEAD` 查看本期补丁，加 --stat 统计文件。合并后用以下固定起点。

```sh
git show e38afaf
git diff e38afaf^ eabee43
git diff --stat e38afaf^ feature/frpc-deployment
git show feature/frpc-deployment
```

依次看首次提交、实现差异、含复盘的统计和分支末次提交。

## 手动验证

```sh
scripts/validate.sh client
```

本机路径通过。FR-02、NFR-03 完成 Desktop 到 WSL 回环后端的实测和客户端配置校验。

## 常见错误

- 连接超时排查路由
- 认证失败核对凭据来源
- 响应不符检查端口归属

## 思考题

1. 哪个地址能到 WSL？
2. 注册即代表可用吗？
3. 如何定位失败？

## 面试问题

如何验证客户端接入？依次检查应用、登录、代理和访问结果。

## 思考题答案

1. 本机用 host.docker.internal。
2. 必须实际请求。
3. 依次检查应用、登录、代理和访问结果。
