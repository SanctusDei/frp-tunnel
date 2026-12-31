# 贡献指南

先阅读 [协作规则](AGENTS.md) 和 [进度表](docs/progress.md)。一次审查对应一个阶段。若工作区有他人修改，先确认归属，保留原文件和暂存区。

## 提交一个可独立解释的变化

采用 `<type>(<scope>): <中文描述>`。scope 使用英文模块名。功能用 feat，修复用 fix，文档用 docs，维护用 chore，其余按目的使用 refactor、test、build、ci、perf、style、revert。

例如修改学习路线后，可在获准的功能分支执行以下步骤。

```sh
git status -sb
git diff -- docs/00-learning-roadmap.md
git add -- docs/00-learning-roadmap.md
git diff --cached --check
git diff --cached
git commit -m "docs(learning): 补充学习路线的验证步骤"
```

检查整个暂存区，确认仅包含目标变化和可公开的示例。检查失败先修复再暂存。审查时提供验证命令、结果和未覆盖范围，按 [分支工作流](docs/13-git-workflow.md) 等待批准。
