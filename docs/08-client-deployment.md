# WSL 手动接入

本机 Docker Desktop 29.10.2 实测，WSL 的 Demo 仅监听 127.0.0.1:8000 时，bridge 容器通过 host.docker.internal 得到 HTTP 200 与正确 JSON。该结论依赖本机的 Desktop 与 WSL 转发。移植到另一台电脑需重测。

先从仓库根目录执行 `python3 examples/http-demo/demo.py`。另开终端检查后端，首次创建环境文件。

```sh
docker run --rm -v "$PWD/tests/integration/probe.py:/probe.py:ro" python:3.13-alpine@sha256:2dafa4c95926379dcc636436837cce19e084c7c42cf65f141e011529febca06e python /probe.py host.docker.internal 8000 frp-demo
(umask 077; set -C; cat client/.env.example > client/.env)
```

确认响应标识，若不可达先查 WSL 监听及 Desktop 集成。用本地编辑器填写 FRP_SERVER（获准服务端 IPv4 或 DNS 名，不带协议及端口）、FRP_TOKEN（与服务端一致的随机十六进制值）及 DEMO_HOST。已有服务端端口不同则调整 serverPort。确认没有同名 shell 变量覆盖。仅在入口和服务均获授权后执行。

```sh
scripts/validate.sh client
cd client
docker compose up -d
docker compose ps
docker compose logs --tail 30 frpc
```

分别确认登录与代理启动，再从批准的访问端对入口执行 curl 比对响应。失败时检查 [网络设计](03-network-design.md)。停止演示用 `docker compose stop`，并核查新连接失败。WSL 关闭或休眠会影响可用性。

其他容器作为后端时在本地 Compose 覆盖文件中将 frpc 加入已有应用网络，并设置对应服务名。以下例子要求网络已由应用创建，后端在该网内监听 8000。用相同的 -f 参数组合执行校验和重建。

```yaml
services:
  frpc:
    networks: [default, app]
networks:
  app:
    external: true
    name: authorized-app
```
