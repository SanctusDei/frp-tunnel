# Phase 8 · 隔离集成测试

## 本阶段目标

TC-01 至 TC-17 两轮通过，断网后成功恢复。

## 解决的问题

正常路径可能掩盖错误认证和后端绕行。

## 新增与修改的文件

| 文件路径 | 操作类型 | 文件职责 | 重点关注内容 |
| --- | --- | --- | --- |
| `docs/01-requirements.md` | 修改 | 验收追踪 | 核对适用范围与证据 |
| `docs/09-testing.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `docs/12-security.md` | 新增 | 技术说明 | 核对适用范围与证据 |
| `scripts/smoke-test.sh` | 新增 | 自动检查 | 隔离集成测试的输入与失败处理 |
| `tests/integration/run.py` | 新增 | 实验逻辑 | 隔离集成测试的输入与失败处理 |
| `docs/progress.md` | 修改 | 阶段进度 | 核对适用范围与证据 |
| `docs/01-requirements.md` | 修改 | 验收追踪 | 核对适用范围与证据 |
| `docs/learning/09-integration-tests.md` | 新增 | 学习复盘 | 核对适用范围与证据 |

## 核心配置详解

每次生成独立 Compose 项目，复制两端配置，仅在实验实例注入故障。finally 负责回收测试项目。

## 程序运行流程

```mermaid
flowchart LR
    A[如何确认测试范围] --> B[隔离集成测试]
    B --> C{能绕过隧道吗}
    C -->|是| D[记录验证范围]
    C -->|否| E[按失败步骤排查]
```

项目名与临时配置独立。访问者直连后端 IP 失败。失败时按下方常见错误复核，再执行相同验证。

## Git 提交记录

- fe6fa09 test(integration): 自动验证隔离转发、故障恢复与双端版本回退
- 4e625d9 docs(testing): 记录十七项实测结果、断网恢复和安全边界
- f6f8ea0 docs(requirements): 回填实验验收范围与未测事项

## Git Diff 学习指南

在 feature/integration-tests 上，`git status` 查看工作区，`git branch -avv` 核对引用，`git log --oneline --graph --decorate --all` 看分叉。`git diff` 比较工作区与暂存区，`git diff --cached` 对比暂存区和 HEAD。提交后三者一致时两者为空。合并前用 `git diff develop...HEAD` 查看本期补丁，加 --stat 统计文件。合并后用以下固定起点。

```sh
git show fe6fa09
git diff fe6fa09^ f6f8ea0
git diff --stat fe6fa09^ feature/integration-tests
git show feature/integration-tests
```

依次看首次提交、实现差异、含复盘的统计和分支末次提交。

## 手动验证

```sh
python3 tests/integration/run.py
```

17 项本地通过。TC-01 至 TC-17 两轮通过，断网后成功恢复。

## 常见错误

- 镜像缺失时检查版本
- 超时先查连接日志
- 拒绝场景异常时复查独立端口

## 思考题

1. 如何确认测试范围？
2. 能绕过隧道吗？
3. 如何确认恢复？

## 面试问题

如何验证隔离集成测试？检查重启计数和唯一响应。

## 思考题答案

1. 项目名与临时配置独立。
2. 访问者直连后端 IP 失败。
3. 检查重启计数和唯一响应。
