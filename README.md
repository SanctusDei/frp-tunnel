# frp-tunnel

通过官方 FRP v0.73.0 和 Docker Compose 转发授权的开发服务。仓库提供隔离实验、ECS 服务端模板、WSL 客户端模板和恢复演练。v1.0.0 的验收范围是本地实验与配置校验。真实 ECS、安全组、公网访问和第三方回调待验证。

## 复现实验

需要 Linux 或 WSL、可用的本地 Docker 引擎、Compose 插件、Python 3、OpenSSL、curl。以仓库根目录为工作目录，先确认没有同名项目 frp-tunnel-lab 且 18000 空闲。首次运行会拉取镜像并创建仅用于实验的随机凭据。

```sh
scripts/check-env.sh
tests/integration/lab.sh up
scripts/smoke-test.sh
curl --noproxy '*' -i http://127.0.0.1:18000/
tests/integration/lab.sh down
```

预期直连后端被阻断，入口返回 HTTP 200 和 `{"service":"frp-demo","message":"Hello FRP"}`。最后一步清理本轮演示项目，保留实验目录下已忽略的 .env。完整故障演练用 `python3 tests/integration/run.py`，自动创建随机项目并清理。[测试与验收](docs/09-testing.md)

## 部署与运维

1. 阅读[安全边界](docs/12-security.md)和[网络条件](docs/03-network-design.md)，确认授权范围与后端地址。
2. 选择[复用或部署服务端](docs/07-server-deployment.md)，再按[客户端接入](docs/08-client-deployment.md)配置私有环境。默认只注册固定响应 Demo。
3. 参照[增删代理](docs/06-configuration.md)、[升级回滚](docs/10-operations.md)和[故障排查](docs/11-troubleshooting.md)维护服务。

## 学习与审查

- [环境快照](docs/environment.md) · [学习路线](docs/00-learning-roadmap.md) · [进度](docs/progress.md) · [需求矩阵](docs/01-requirements.md)
- [架构](docs/02-architecture.md) · [运行决策](docs/adr/001-runtime.md) · [接口](docs/04-interface-design.md) · [连接时序](docs/05-process-design.md)
- [Git 流程](docs/13-git-workflow.md) · [阶段报告](docs/learning/01-project-init.md) · [面试复习](docs/14-interview.md) · [贡献指南](CONTRIBUTING.md) · [协作规则](AGENTS.md)
- [版本记录](CHANGELOG.md) · [发布清单](docs/release.md)

执行 `git log --graph --oneline --decorate --all` 查看分支历史。执行 `git log --first-parent --oneline develop` 查看按阶段集成的节点。
