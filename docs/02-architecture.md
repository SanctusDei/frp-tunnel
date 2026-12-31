# 总体与部署架构

```mermaid
flowchart LR
    V[公网访问者] -->|18000| IP[阿里云公网 IPv4]
    IP --> SG[安全组入站策略]
    subgraph ECS[Ubuntu ECS]
      SG --> D[Docker host 网络]
      D --> S[frps]
    end
    subgraph W[Windows 与 WSL2]
      C[Docker Desktop 中的 frpc] -->|主动连接 7000| IP
      C -->|8000| A[WSL 应用]
    end
```

访问者和客户端发起两种独立连接。frps 根据已注册代理把业务数据送入客户端建立的通道，frpc 再访问应用。图中端口是首个演示的候选值。公网 IPv4 可以经云平台映射至实例，应用无需绑定那个公网地址。

```mermaid
flowchart TB
    subgraph PC[个人电脑]
      subgraph U[WSL Ubuntu]
        F[client/config 含 frpc.toml 与代理文件]
        A[本地进程]
      end
      subgraph VM[Desktop Linux 引擎]
        C[frpc 容器 bridge]
      end
      F -->|只读挂载 /etc/frp| C
      C -->|实测宿主入口| A
    end
    subgraph E[ECS 虚拟机与 Linux 引擎]
      G[server/config 含 frps.toml] -->|只读挂载 /etc/frp| S[frps 容器 host]
    end
    C -->|跨网络 TLS| S
```

镜像封装程序，容器是带运行参数的实例。绑定挂载把指定目录提供给容器，编辑宿主文件即可准备下一次启动。命名卷由引擎管理，适合需要持久化的运行数据。本项目配置由 Git 管理模板，两端都使用目录挂载，避免编辑器替换单文件后容器继续读取旧文件。
