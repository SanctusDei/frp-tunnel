# 启动、请求与恢复

```mermaid
sequenceDiagram
    participant S as frps
    participant C as frpc
    S->>S: 读取配置并监听 7000
    C->>C: 读取配置和代理
    C->>S: 主动连接并建立 TLS
    C->>S: 登录认证
    S-->>C: 登录结果
    C->>S: 注册 TCP 代理
    S->>S: 校验允许范围并监听 18000
    S-->>C: 注册结果
    S->>S: 等待外部连接
```

控制端口早于业务入口出现。登录成功仍需检查每个代理的注册结果，后端可能直到访问时才被拨号。loginFailExit 设为 false 时首次失败继续尝试，已建立的控制会话断开后客户端也会重连。[客户端生命周期](https://github.com/fatedier/frp/blob/v0.73.0/client/service.go)

```mermaid
sequenceDiagram
    participant B as 浏览器
    participant S as frps
    participant C as frpc
    participant A as 本地 HTTP 服务
    B->>S: 建立 TCP 到 18000 并发送 GET
    opt 无可用工作连接
        S->>C: 控制流 ReqWorkConn
        C->>S: 打开工作流并发送 NewWorkConn
    end
    S->>C: StartWorkConn 指定代理
    C->>A: TCP 连接 8000
    S->>C: 工作流转发请求字节
    C->>A: HTTP 请求
    A-->>C: HTTP 响应
    C-->>S: 工作流返回字节
    S-->>B: 原访问连接返回响应
```

外部连接和后端连接是各自独立的 TCP 连接。默认 TCP 多路复用下，控制和工作连接是 yamux 会话中的逻辑流，可共享客户端到服务端的一条底层 TCP 连接。工作连接池可以预先准备流。若禁用复用，TCP 模式会为新工作连接另行拨号。一次长连接可承载多次 HTTP 请求，分配工作流以访问连接为单位。[服务端控制](https://github.com/fatedier/frp/blob/v0.73.0/server/control.go) · [客户端控制](https://github.com/fatedier/frp/blob/v0.73.0/client/control.go) · [复用](https://github.com/fatedier/frp/blob/v0.73.0/client/connector.go) · [转发](https://github.com/fatedier/frp/blob/v0.73.0/server/proxy/proxy.go)

```mermaid
flowchart TD
    A[访问失败] --> B{容器运行吗}
    B -->|否| C[查退出码和配置 冲突端口]
    B -->|是| D{登录成功吗}
    D -->|否| E[核对服务端可达性 Token 与 TLS]
    D -->|是| F{代理注册成功吗}
    F -->|否| G[核对重名 端口占用与允许范围]
    F -->|是| H{后端直测成功吗}
    H -->|否| I[恢复本地应用并检查监听]
    H -->|是| J[检查公网入口 安全组和防火墙]
    E --> K[网络恢复等待重连]
    K --> L[复验代理与响应]
```

按最早失败的步骤排查。容器异常退出查看日志后核对重启次数。断网后先恢复连接条件，观察自动注册，其他故障修复后同样需要复验实际请求。
