# Phase 6 · 多代理管理

## 本阶段目标

FR-05 已拆分 Demo，动态增删由 TC-08 和 TC-16 复测。

## 解决的问题

项目变化需要独立审查。

## 新增与修改的文件

| 文件路径 | 操作类型 | 文件职责 | 重点关注内容 |
| --- | --- | --- | --- |
| `client/config/frpc.toml` | 修改 | 参数与配置 | 多代理管理的输入与失败处理 |
| `client/config/proxies/demo.toml` | 新增 | 参数与配置 | 多代理管理的输入与失败处理 |
| `docs/06-configuration.md` | 修改 | 技术说明 | 核对适用范围与证据 |
| `examples/tlias.toml` | 新增 | 参数与配置 | 多代理管理的输入与失败处理 |
| `docs/progress.md` | 修改 | 阶段进度 | 核对适用范围与证据 |
| `docs/01-requirements.md` | 修改 | 验收追踪 | 核对适用范围与证据 |
| `docs/learning/07-proxies.md` | 新增 | 学习复盘 | 核对适用范围与证据 |

## 核心配置详解

includes 匹配容器目录，代理名标识项目，远端口决定监听，示例目录不会被加载。

## 程序运行流程

```mermaid
flowchart LR
    A[谁加载子文件] --> B[多代理管理]
    B --> C{移出目录就生效吗}
    C -->|是| D[记录验证范围]
    C -->|否| E[按失败步骤排查]
```

客户端读取主配置后加载匹配文件。校验并重启后确认撤销。失败时按下方常见错误复核，再执行相同验证。

## Git 提交记录

- 6d7efe7 feat(client): 通过includes拆分代理并隔离真实项目示例
- 7dd5710 docs(proxies): 说明授权、端口分配与代理增删复验

## Git Diff 学习指南

在 feature/proxy-management 上，`git status` 查看工作区，`git branch -avv` 核对引用，`git log --oneline --graph --decorate --all` 看分叉。`git diff` 比较工作区与暂存区，`git diff --cached` 对比暂存区和 HEAD。提交后三者一致时两者为空。合并前用 `git diff develop...HEAD` 查看本期补丁，加 --stat 统计文件。合并后用以下固定起点。

```sh
git show 6d7efe7
git diff 6d7efe7^ 7dd5710
git diff --stat 6d7efe7^ feature/proxy-management
git show feature/proxy-management
```

依次看首次提交、实现差异、含复盘的统计和分支末次提交。

## 手动验证

```sh
scripts/validate.sh client
rg "remotePort" client/config/proxies
```

拆分配置通过。FR-05 已拆分 Demo，动态增删由 TC-08 和 TC-16 复测。

## 常见错误

- 未加载时检查挂载路径
- 重名则分配新名
- 端口冲突应先撤回新增文件

## 思考题

1. 谁加载子文件？
2. 移出目录就生效吗？
3. 如何证明无串流？

## 面试问题

如何验证多代理管理？分别比对两个后端唯一标识。

## 思考题答案

1. 客户端读取主配置后加载匹配文件。
2. 校验并重启后确认撤销。
3. 分别比对两个后端唯一标识。
