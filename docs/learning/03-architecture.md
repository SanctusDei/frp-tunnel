# Phase 2 · 架构与接口设计

## 本阶段目标

追踪 FR-01 至 FR-04，核实两端入口与连接方向。

## 解决的问题

回环地址随网络命名空间变化。

## 新增与修改的文件

| 文件路径 | 操作类型 | 文件职责 | 重点关注内容 |
| --- | --- | --- | --- |
| `docs/02-architecture.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `docs/03-network-design.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `docs/04-interface-design.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `docs/05-process-design.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `docs/06-configuration.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `docs/adr/001-runtime.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `docs/progress.md` | 修改 | 阶段进度 | 核对适用范围与证据 |
| `docs/01-requirements.md` | 修改 | 验收追踪 | 核对适用范围与证据 |
| `docs/learning/03-architecture.md` | 新增 | 学习复盘 | 核对适用范围与证据 |

## 核心配置详解

控制流传递注册和工作请求，工作流承载字节。容器侧访问 8000，外部入口使用 18000。

## 程序运行流程

```mermaid
flowchart LR
    A[谁发起连接] --> B[架构与接口设计]
    B --> C{入口已注册吗}
    C -->|是| D[记录验证范围]
    C -->|否| E[按失败步骤排查]
```

客户端主动出站。需逐项查注册结果。失败时按下方常见错误复核，再执行相同验证。

## Git 提交记录

- 69ccace docs(architecture): 确定运行基线并绘制部署与网络边界
- a19babf docs(design): 定义接口契约和控制流、工作流及配置加载过程

## Git Diff 学习指南

在 feature/architecture 上，`git status` 查看工作区，`git branch -avv` 核对引用，`git log --oneline --graph --decorate --all` 看分叉。`git diff` 比较工作区与暂存区，`git diff --cached` 对比暂存区和 HEAD。提交后三者一致时两者为空。合并前用 `git diff develop...HEAD` 查看本期补丁，加 --stat 统计文件。合并后用以下固定起点。

```sh
git show 69ccace
git diff 69ccace^ a19babf
git diff --stat 69ccace^ feature/architecture
git show feature/architecture
```

依次看首次提交、实现差异、含复盘的统计和分支末次提交。

## 手动验证

```sh
rg -n "7000|18000" docs/0[2-5]*.md
```

设计已核对。追踪 FR-01 至 FR-04，核实两端入口与连接方向。

## 常见错误

- 把控制端口当入口，改查代理
- 把一条请求当成一条 TCP，检查长连接
- 误用回环，先确认进程位置

## 思考题

1. 谁发起连接？
2. 入口已注册吗？
3. 如何确认路径？

## 面试问题

如何验证架构与接口设计？对照时序和两端日志。

## 思考题答案

1. 客户端主动出站。
2. 需逐项查注册结果。
3. 对照时序和两端日志。
