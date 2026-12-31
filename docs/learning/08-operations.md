# Phase 7 · 运维校验

## 本阶段目标

FR-07、FR-08 已用临时随机凭据验证两端配置，空值被拦截。

## 解决的问题

直接打印 Compose 渲染结果会暴露配置。

## 新增与修改的文件

| 文件路径 | 操作类型 | 文件职责 | 重点关注内容 |
| --- | --- | --- | --- |
| `docs/10-operations.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `scripts/check-env.sh` | 新增 | 自动检查 | 运维校验的输入与失败处理 |
| `scripts/validate.sh` | 新增 | 自动检查 | 运维校验的输入与失败处理 |
| `docs/progress.md` | 修改 | 阶段进度 | 核对适用范围与证据 |
| `docs/01-requirements.md` | 修改 | 验收追踪 | 核对适用范围与证据 |
| `docs/learning/08-operations.md` | 新增 | 学习复盘 | 核对适用范围与证据 |

## 核心配置详解

pipefail 让管道前段失败传递给调用者，校验仅在内存中检查参数。verify 在一次性容器内运行。

## 程序运行流程

```mermaid
flowchart LR
    A[哪些信息敏感] --> B[运维校验]
    B --> C{语法通过就能访问吗}
    C -->|是| D[记录验证范围]
    C -->|否| E[按失败步骤排查]
```

凭据和完整渲染结果应保密。还需登录、注册和响应测试。失败时按下方常见错误复核，再执行相同验证。

## Git 提交记录

- 2a176f7 feat(operations): 增加只读环境诊断与隐藏凭据的双层配置校验
- 33f2750 docs(operations): 定义巡检、维护窗口与双端回退步骤

## Git Diff 学习指南

在 feature/operations 上，`git status` 查看工作区，`git branch -avv` 核对引用，`git log --oneline --graph --decorate --all` 看分叉。`git diff` 比较工作区与暂存区，`git diff --cached` 对比暂存区和 HEAD。提交后三者一致时两者为空。合并前用 `git diff develop...HEAD` 查看本期补丁，加 --stat 统计文件。合并后用以下固定起点。

```sh
git show 2a176f7
git diff 2a176f7^ 33f2750
git diff --stat 2a176f7^ feature/operations
git show feature/operations
```

依次看首次提交、实现差异、含复盘的统计和分支末次提交。

## 手动验证

```sh
scripts/check-env.sh
```

本地通过。FR-07、FR-08 已用临时随机凭据验证两端配置，空值被拦截。

## 常见错误

- 无 daemon 时核对 context
- 格式不符先查环境来源
- 校验失败时区分引擎和 TOML

## 思考题

1. 哪些信息敏感？
2. 语法通过就能访问吗？
3. 如何确认回退？

## 面试问题

如何验证运维校验？对照旧镜像 ID、代理和响应。

## 思考题答案

1. 凭据和完整渲染结果应保密。
2. 还需登录、注册和响应测试。
3. 对照旧镜像 ID、代理和响应。
