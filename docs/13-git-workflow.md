# 如何审查与集成

分支记录提交位置。使用独立分支可以让审查者比较一组相关改动，同时让 develop 保持在已接受的版本。下图是未来流程示例，实际历史以 git log 为准。

```mermaid
gitGraph
    commit id: "初始化基线"
    branch develop
    branch feature/example
    commit id: "完成功能"
    checkout develop
    merge feature/example id: "功能审查通过"
    branch fix/example
    commit id: "修复缺陷"
    checkout develop
    merge fix/example id: "修复审查通过"
    branch release/example
    commit id: "发布验收"
    checkout main
    merge release/example id: "批准发布" tag: "示例版本"
    checkout develop
    merge release/example id: "同步发布准备"
    checkout main
    branch hotfix/example
    commit id: "线上修复"
    checkout main
    merge hotfix/example id: "紧急验收通过"
    checkout develop
    merge hotfix/example id: "同步修复"
```

从上到下，每个 merge 都以审查通过和明确授权为前提。普通功能和缺陷修复进入 develop。发布从集成分支切出，通过验收后进入 main，并将发布调整带回 develop。紧急修复从稳定版本出发，回到两条长期分支，避免下一次发布重新引入缺陷。

## 本次审查

在 feature/project-init 上执行 `git log --oneline develop..HEAD` 看新增提交，执行 `git diff develop...HEAD` 看共同祖先以来的净变化。初始化根提交另用 `git show main` 查看。审查意见通过新提交处理。

仅在收到本阶段合并指令并确认工作区干净后，维护者才执行以下命令。

```sh
git switch develop
git merge --no-ff feature/project-init -m "chore(repo): 合并项目初始化工作"
git log --graph --oneline --decorate --all
```

即使能直接移动分支指针，--no-ff 也会创建合并提交。沿第一父提交可回顾集成节点，沿第二父提交可阅读功能开发过程。若出现冲突，先用 git status 确认冲突文件，核对双方意图后再解决。保留功能分支供复查。
