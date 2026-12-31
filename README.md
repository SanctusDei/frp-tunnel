# frp-tunnel

用官方 FRP 和 Docker Compose 管理个人开发服务的临时外部访问。目标环境为 Windows 上的 WSL2 Ubuntu 与阿里云 Ubuntu ECS。先在隔离网络中验证 HTTP Demo，再按授权逐项接入开发服务。

初始化已验收，当前正在审查 [软件需求规格说明书](docs/01-requirements.md)。参阅 [需求分析学习报告](docs/learning/02-requirements.md)。可运行实验从 Phase 3 开始。查看 [开发进度](docs/progress.md) 了解各阶段验收范围。

## 从这里开始

1. 阅读 [环境记录](docs/environment.md)，确认 Docker 引擎位置与已有资源。
2. 按 [学习路线](docs/00-learning-roadmap.md) 选择练习，结合 [初始化报告](docs/learning/01-project-init.md) 逐次审查提交。
3. 修改前阅读 [贡献指南](CONTRIBUTING.md)、[Git 工作流](docs/13-git-workflow.md) 和 [协作规则](AGENTS.md)。

在 WSL 的仓库根目录执行以下只读命令即可查看进度。

```sh
git status -sb
git log --graph --decorate --oneline --all
git diff --stat develop...HEAD
```
