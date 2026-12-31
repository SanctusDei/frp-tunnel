# Phase 3 · 本地隔离实验

## 本阶段目标

FR-04、FR-09 在本地返回 HTTP 200，直连被阻断。

## 解决的问题

直接发布后端会使测试绕过隧道。

## 新增与修改的文件

| 文件路径 | 操作类型 | 文件职责 | 重点关注内容 |
| --- | --- | --- | --- |
| `examples/http-demo/demo.py` | 新增 | 实验逻辑 | 本地隔离实验的输入与失败处理 |
| `tests/integration/compose.yaml` | 新增 | 编排和网络 | 本地隔离实验的输入与失败处理 |
| `tests/integration/frpc.toml` | 新增 | 参数与配置 | 本地隔离实验的输入与失败处理 |
| `tests/integration/frps.toml` | 新增 | 参数与配置 | 本地隔离实验的输入与失败处理 |
| `tests/integration/lab.sh` | 新增 | 自动检查 | 本地隔离实验的输入与失败处理 |
| `tests/integration/probe.py` | 新增 | 实验逻辑 | 本地隔离实验的输入与失败处理 |
| `docs/progress.md` | 修改 | 阶段进度 | 核对适用范围与证据 |
| `docs/01-requirements.md` | 修改 | 验收追踪 | 核对适用范围与证据 |
| `docs/learning/04-local-lab.md` | 新增 | 学习复盘 | 核对适用范围与证据 |

## 核心配置详解

front 只连访问者与服务端，back 只连客户端与应用，tunnel 只连两端。首次执行生成私有 .env。成功后用 lab.sh down 清理本实验。

## 程序运行流程

```mermaid
flowchart LR
    A[谁能访问后端] --> B[本地隔离实验]
    B --> C{入口可用吗}
    C -->|是| D[记录验证范围]
    C -->|否| E[按失败步骤排查]
```

只有 back 网络内的角色能直接连接后端。转发应取得 frp-demo 和 Hello FRP。失败时按下方常见错误复核，再执行相同验证。

## Git 提交记录

- c173c07 feat(lab): 添加固定响应服务和独立访问探针
- 064eeab feat(lab): 隔离访问者、隧道和后端并限制本机入口

## Git Diff 学习指南

在 feature/local-lab 上，`git status` 查看工作区，`git branch -avv` 核对引用，`git log --oneline --graph --decorate --all` 看分叉。`git diff` 比较工作区与暂存区，`git diff --cached` 对比暂存区和 HEAD。提交后三者一致时两者为空。合并前用 `git diff develop...HEAD` 查看本期补丁，加 --stat 统计文件。合并后用以下固定起点。

```sh
git show c173c07
git diff c173c07^ 064eeab
git diff --stat c173c07^ feature/local-lab
git show feature/local-lab
```

依次看首次提交、实现差异、含复盘的统计和分支末次提交。

## 手动验证

```sh
lab=tests/integration/lab.sh
$lab up
$lab baseline
$lab isolate
$lab probe
$lab logs demo
curl -fsS http://127.0.0.1:18000/
```

本地通过。FR-04、FR-09 在本地返回 HTTP 200，直连被阻断。

## 常见错误

- 拒绝连接时等待注册
- 直连成功时检查共享网络
- 响应错配时查代理目标

## 思考题

1. 谁能访问后端？
2. 入口可用吗？
3. 怎样排除绕行？

## 面试问题

如何验证本地隔离实验？对比真实后端 IP 直连和代理请求，再核对后端日志。

## 思考题答案

1. 只有 back 网络内的角色能直接连接后端。
2. 转发应取得 frp-demo 和 Hello FRP。
3. 对比真实后端 IP 直连和代理请求，再核对后端日志。
