# frp-tunnel 协作规则

## 会话恢复与阶段边界

1. 先执行 `git status -sb`、`git branch -avv` 和 `git log --graph --oneline --decorate --all -20`。阅读本文件、docs/progress.md、相关设计和最近的学习报告，保护已有修改。
2. 进度表记录当前阶段，Git 历史核实分支是否已合并。待审查时停留在原分支。记录冲突时先澄清，禁止推断用户已验收。收到明确合并指令才合并，收到下一阶段指令才按顺序开始。
3. 核实依赖，先给计划，再用 git switch 从 develop 创建当期分支。按需建文件，逐项验证，更新进度和已建立的需求追踪矩阵。
4. 阶段末在 docs/learning/ 写中文报告，包含目标、问题、文件表、配置、Mermaid、已有提交、Diff 教程、手动验证、至少三个常见错误、三至五道思考题及独立答案、面试问答。终端报告分支、范围、增改文件、提交、测试、遗留问题、知识点、阅读顺序、复查命令和下期计划。停留当前分支等待审查。

## 方案与布局

使用官方 fatedier/frp，部署前核对官方发布、镜像架构、入口与同版本源码。两端优先固定同一稳定版本，禁用 latest。采用 TOML、Token、Docker Compose V2 命令 docker compose、只读配置挂载、unless-stopped 和日志轮转。按实测选择网络，host 模式禁配 ports。首版仅做隧道运维，排除自研协议、后台、数据库、Redis、消息队列与 Kubernetes。

server/ 管理 ECS 服务端，client/ 管理 WSL 客户端，client/config/proxies/ 一项目一文件。examples/ 放示例，scripts/ 放有实际价值的运维脚本，tests/integration/ 放隔离实验，docs/ 放设计，docs/adr/ 放决策。

## Git 与审查

main 保存初始化基线及已验收发布，develop 集成。feature/* 和 fix/* 从 develop 创建，release/* 从 develop 准备发布，hotfix/* 从 main 紧急修复。批准后按 CONTRIBUTING.md 使用 --no-ff。禁止自动合并、推送、压缩提交或伪造历史。未经明确许可禁止强推、硬重置、清理未跟踪文件、变基、改写提交、删除分支或远程仓库、修改远程地址和全局配置。

遵循 Conventional Commits，英文 type(scope) 加中文描述。每次只做一个逻辑变化，git add 指名文件，提交前检查 git diff --cached 及 --check，不混入用户修改。

## 教学、验证与安全

技术文档用中文，从问题和原因讲到机制、项目配置、关键字段、验证、错误与修复。图用 Mermaid，图下解释路径和边界。协议细节引用对应版本官方资料。

以 FR/NFR 关联 TC，记录前置条件、步骤、命令、预期、实际和状态。仅实际验证成功可记 PASS，其他状态为 FAIL、BLOCKED、NOT RUN。故障注入仅限独立本地实验，入口绑定回环，验证无法直连后端并比对 HTTP 状态与唯一响应。分别报告本地和公网验收。

只提交无密钥的 .env.example 和模板。禁止提交 .env、真实配置、Token、私钥和日志，校验及日志须脱敏。默认只启用 HTTP Demo，限制代理端口，关闭管理入口，不暴露 SSH 和数据库。避免特权模式及挂载 Docker Socket。保护原容器、镜像、卷、网络和服务。未经授权禁止连接或部署云端、修改系统、SSH、防火墙或安全组。
