# Phase 9 · 首版发布

## 本阶段目标

本地验收覆盖实验、两端模板及回滚。生产环境需要独立验收。

## 解决的问题

发布需要让维护者能重放同一套验证。

## 新增与修改的文件

| 文件路径 | 操作类型 | 文件职责 | 重点关注内容 |
| --- | --- | --- | --- |
| `CHANGELOG.md` | 新增 | 技术说明 | 首版发布的输入与失败处理 |
| `README.md` | 修改 | 技术说明 | 首版发布的输入与失败处理 |
| `docs/00-learning-roadmap.md` | 修改 | 技术说明 | 核对适用范围与证据 |
| `docs/01-requirements.md` | 修改 | 验收追踪 | 核对适用范围与证据 |
| `docs/09-testing.md` | 修改 | 技术说明 | 核对适用范围与证据 |
| `docs/11-troubleshooting.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `docs/14-interview.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `docs/adr/001-runtime.md` | 修改 | 技术说明 | 核对适用范围与证据 |
| `docs/progress.md` | 修改 | 阶段进度 | 核对适用范围与证据 |
| `docs/release.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `docs/progress.md` | 修改 | 阶段进度 | 核对适用范围与证据 |
| `docs/01-requirements.md` | 修改 | 验收追踪 | 核对适用范围与证据 |
| `docs/learning/10-release.md` | 新增 | 学习复盘 | 核对适用范围与证据 |

## 核心配置详解

Git 标签标识源代码快照，镜像版本决定运行程序。回滚时还需要对应配置与受控凭据。

## 程序运行流程

```mermaid
flowchart LR
    A[发布对象是什么] --> B[首版发布]
    B --> C{验收证据充分吗}
    C -->|是| D[记录验证范围]
    C -->|否| E[按失败步骤排查]
```

本地实验和部署模板。仅覆盖测试报告中的环境。失败时按下方常见错误复核，再执行相同验证。

## Git 提交记录

- 2f19ffc docs(operations): 补齐逐层排错手册与学习回顾
- 68dc255 docs(release): 汇总本地验收证据与首版发布清单

## Git Diff 学习指南

在 release/v1.0.0 上，`git status` 查看工作区，`git branch -avv` 核对引用，`git log --oneline --graph --decorate --all` 看分叉。`git diff` 比较工作区与暂存区，`git diff --cached` 对比暂存区和 HEAD。提交后三者一致时两者为空。合并前用 `git diff develop...HEAD` 查看本期补丁，加 --stat 统计文件。合并后用以下固定起点。

```sh
git show 2f19ffc
git diff 2f19ffc^ 68dc255
git diff --stat 2f19ffc^ release/v1.0.0
git show release/v1.0.0
```

依次看首次提交、实现差异、含复盘的统计和分支末次提交。

## 手动验证

```sh
git log --first-parent --oneline develop
python3 tests/integration/run.py
```

本地验收通过。本地验收覆盖实验、两端模板及回滚。生产环境需要独立验收。

## 常见错误

- 查不到标签时先确认仓库
- 配置过期时核对版本
- 本地可用但公网失败时查入口策略

## 思考题

1. 发布对象是什么？
2. 验收证据充分吗？
3. 如何重放发布？

## 面试问题

如何验证首版发布？检出对应标签并运行独立套件。

## 思考题答案

1. 本地实验和部署模板。
2. 仅覆盖测试报告中的环境。
3. 检出对应标签并运行独立套件。
