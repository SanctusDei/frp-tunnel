# Phase 0 学习与审查

## 本阶段目标

建立独立仓库，验证环境并留下可以逐次检查的提交。当前验收对象为工程基础，FRP 运行测试尚未开始。

## 解决的问题

开发机已有其他 FRP 资源。若直接沿用旧目录，可能把真实配置带入新项目。先查路径和状态，再分开建仓。另一个问题是一次提交混合多种修改会增加审查难度。把基础规则、环境事实、协作约定和计划分开，便于按问题定位历史。

## 新增与修改的文件

| 路径 | 操作 | 职责 | 审查重点 |
| --- | --- | --- | --- |
| .gitignore | 新增 | 过滤本地文件 | 示例例外 |
| .gitattributes | 新增 | Git 文本转换 | LF |
| .editorconfig | 新增 | 编辑器约定 | 编码和缩进 |
| docs/environment.md | 新增 | 环境证据 | Desktop 与端口范围 |
| AGENTS.md | 新增 | 跨会话约束 | 授权边界 |
| CONTRIBUTING.md | 新增 | 提交流程 | 暂存审查 |
| docs/13-git-workflow.md | 新增 | 分支策略 | 合并时机 |
| README.md | 新增 | 导航 | 当前可用范围 |
| docs/progress.md | 新增 | 进度 | 实现与验收状态 |
| docs/00-learning-roadmap.md | 新增 | 学习计划 | 分阶段练习 |
| docs/learning/01-project-init.md | 新增 | 本次复盘 | 比较基准 |

## 核心配置详解

Windows 和 Linux 编辑器可能写出不同换行。脚本首行多出的回车可能导致解释器路径解析失败，整文件换行变化也会掩盖真实改动。

- .editorconfig 中 root = true 让支持该标准的编辑器在此停止向上查找。charset 指定 UTF-8，end_of_line 指定 LF，insert_final_newline 补末尾换行，trim_trailing_whitespace 清理行尾空白。默认两空格，Shell 和 Python 四空格。
- .gitattributes 用 text=auto 识别文本，指定 text eol=lf 的文件以 LF 检出。可用 git check-attr 查生效规则，编辑器仍写出 CRLF 时检查插件和文件状态栏。
- .gitignore 中 .env 匹配各级目录同名文件，.env.* 覆盖环境变体，后面的 !.env.example 允许跟踪示例。*.local.toml 用于本地覆盖，secrets/ 匹配目录。普通 TOML 仍需逐行检查。忽略规则仅影响未跟踪文件的常规添加行为。

## 程序运行流程

```mermaid
flowchart TD
    A[检查目录和已有资源] --> B[建立 main 根提交]
    B --> C[从共同基线创建 develop]
    C --> D[切出 feature/project-init]
    D --> E[编辑并按路径暂存]
    E --> F{暂存差异符合预期吗}
    F -->|需要调整| E
    F -->|通过| G[本地提交]
    G -->|还有独立改动| E
    G -->|本阶段完成| H[比较分支并等待审查]
```

本阶段运行的是 Git 工作流。工作区保存编辑内容，暂存区保存下一次提交要采用的快照，HEAD 指向当前分支的最新提交。git add 后继续编辑会产生两份差异，必须重新暂存想纳入的部分。提交只推进当前分支，所以两条基础分支仍可作为审查起点。

## Git 提交记录

本报告写入前已有以下提交。本报告自身的提交可通过下节的 git show HEAD 查看。

- d4b29ad chore(repo): 初始化敏感文件忽略规则与跨平台文本规范
- 8bca87e docs(environment): 记录WSL与Docker环境和已有FRP资源
- 20a4e5c docs(workflow): 建立分支审查流程与跨会话协作规则
- 47e2ce7 docs(plan): 编写项目入口、阶段验收计划与学习路线

## Git Diff 学习指南

在初始化分支根目录依次执行。

| 命令 | 观察对象 |
| --- | --- |
| `git status` | 分支、已暂存、未暂存和未跟踪文件 |
| `git branch -avv` | 星号标识当前分支，比较各分支尖端 |
| `git log --oneline --graph --decorate --all` | 全部分支的提交关系，合并前可能呈直线 |
| `git diff` | 已跟踪文件的工作区与暂存区 |
| `git diff --cached` | 暂存区与 HEAD |
| `git diff --stat develop...HEAD` | 共同祖先以来的文件与行数 |
| `git diff develop...HEAD` | 上述范围的完整补丁 |
| `git show HEAD` | 最近提交及其补丁 |
| `git show d4b29ad` | 根提交中的三个工程文件 |
| `git show 8bca87e` | 环境报告单次变化 |
| `git diff 8bca87e 47e2ce7` | 两个快照的净差异，起点已有的环境报告不会作为新增出现 |

提交后如果没有继续编辑，工作区、暂存区和 HEAD 一致，两条无提交号的 diff 都为空。未跟踪文件也不会自动显示在普通 diff 中，配合 status 判断。

## 手动验证

```sh
git status -sb
git rev-parse main develop
git check-ignore -v client/.env server/.env.production server/.env.example a.key test.log
git check-attr eol -- scripts/test.sh
git diff --check develop...HEAD
git ls-files
```

本阶段审查时应只有分支行，两个基础引用哈希相同。示例匹配带感叹号的例外，密钥和日志命中忽略规则。脚本属性为 lf，差异检查无输出。清单共 11 项。路径匹配练习无需创建真实凭据文件。

## 常见错误

1. Git 提示找不到仓库。用 pwd 检查是否仍在旧目录，切到 ~/projects/frp-tunnel 后重试。
2. 分支差异里找不到 .gitignore。它已存在于共同基线，用 git show d4b29ad 查看。
3. 忽略规则添加后文件依然显示修改。用 git ls-files 核对是否已跟踪，若涉及凭据先停止提交并处理泄露风险。
4. Docker CLI 可用但 socket 报权限错误。对照执行环境、context 和 docker info，确认权限与 Desktop 集成状态。

## 思考题

1. 为什么需要单独检查暂存区？
2. 为什么刚建立的 main 和 develop 可以有相同哈希？
3. develop 后续有新提交时，如何只看功能分支从分叉点开始的变化？

## 面试问题

**为什么保留合并提交？** 合并提交记录两条历史的交汇点。维护者可以沿第一父提交查看每次集成，也可以进入功能分支查看原子提交。

**如何判断 WSL 使用哪个 Docker Engine？** 先看 context 的端点，再用 docker info 读取服务端标识。本次 default 指向 Unix 套接字，服务端报告 Docker Desktop。

## 思考题答案

1. 提交采用暂存快照。普通 diff 可能只显示暂存之后的编辑。
2. 分支名是指向提交的引用，创建分支无需复制提交。
3. 在功能分支执行 `git diff develop...HEAD`，Git 会选择共同祖先作为左侧快照。
