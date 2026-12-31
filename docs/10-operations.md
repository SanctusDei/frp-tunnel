# 日常运维与版本恢复

从根目录运行 `scripts/check-env.sh` 核对当前 Docker context、引擎、已有实例和 WSL 端口。生产新凭据使用 32 字节随机数编码为 64 位十六进制。校验脚本采用此格式并剔除明显重复值，复杂度检查无法证明随机性。已有实例使用不同策略时先与维护者核对，单独适配校验条件，禁止自行轮换在用凭据。

## 观察和暂停

在对应端目录执行。日志可能含地址和项目名，先在本机筛选再脱敏。Linux 的主进程退出时容器结束，重启策略由引擎执行。等待稳定运行后再观察故障，主动停止应保留停止状态。

```sh
docker compose ps -a
docker compose logs --since 10m --tail 100
docker compose logs -f --tail 20
docker compose stop
docker compose start
```

先用 Ctrl+C 结束跟随。最后两条仅在维护窗口使用。用 `docker inspect --format '{{.RestartCount}} {{.State.Status}}' 容器ID` 区分重启循环和登录重试。日志驱动 json-file 按大小轮转。停止客户端会影响所有关联项目，恢复后逐入口复验。

## 升级与回滚

1. 记录两端 `git rev-parse HEAD`、运行镜像 ID、镜像摘要、代理清单和响应基线。将环境文件和未跟踪代理另存至受限位置，禁止纳入 Git。保留旧镜像。
2. 在隔离实验确认新旧版本兼容性、配置迁移和回退顺序。两端准备同一候选提交，预拉镜像，分别运行根目录的 `scripts/validate.sh server` 和 `scripts/validate.sh client`。若校验失败立即停止。
3. 维护窗口内停止客户端，先更新服务端，再更新客户端。各端在对应目录用 `docker compose pull` 和 `docker compose up -d --force-recreate`。核对版本、监听、注册、基准响应与访问限制。
4. 失败时先停止新客户端。在两端使用 `git worktree add --detach ../frp-rollback 已记录的提交号` 取回完整旧配置，恢复受控环境文件与代理，核对原 Compose 项目名及镜像摘要。必要时在本地覆盖文件按旧摘要固定，避免拉取漂移标签。校验后先恢复服务端再恢复客户端，执行 `docker compose up -d --force-recreate --pull never`，复验原入口和日志。Git 工作树变化本身不会切换运行容器。
5. 记录故障时间、版本对、干预和恢复证据。旧配置也无法通过时保留现场，停止继续变更。
