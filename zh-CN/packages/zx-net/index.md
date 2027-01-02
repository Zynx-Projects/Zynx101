# `zx-net`（`0.1.0`）：简介与 API 总览

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.7.1 <1.0.0`** · 形态：多模块 `ZXA1` 包（6 个模块，`exports = ["src/lib.zx"]`） · **官方包依赖：`zx-core 0.1.0, zx-dns 0.2.0`**

构建在 `std/net/net` 底层原语之上的**高层易用双栈 TCP/UDP 抽象库**（`socket_os.zx` 直接复用 `std/net/net`，无重复系统调用或 FFI），统一接受 `"host:port"`、`"127.0.0.1:8080"`、`"[::1]:8080"` 端点字符串，提供 `NetStream`（`sendAll`/`recvExact`/`readLine`/`readAll`）、`NetListener`/`NetUdp`、`ByteTransport` 抽象与无 socket 内存双向管道 `MemPipe`。

> **分层选型**：`zx-net` 封装更方便、更省心，适合快速开启网络应用开发；但底层灵活性不如 `std/net/net`。如果你要开发自定义协议、操作原始 L2 以太网帧或精确控制裸 `fd`/缓冲策略，请直接使用 [`std/net/net`](../../tour/21-networking-and-entropy.md)。返回 [官方包总览](../index.md) · [离线 `.zp` 指南](../guide.md)

## 1. 安装与导入

```text
# 方式 A：zxpkg 安装（按拓扑序导入传递依赖）
zxpkg install zx-core-0.1.0.zp --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-dns-0.2.0.zp  --project --dir my_app --sha256 <sha256-dns>
zxpkg install zx-net-0.1.0.zp  --project --dir my_app --sha256 <sha256-net>

# 方式 B：zynxc -L 直接加载
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

使用 `import "zx-core" as zx_core;` 与 `import "zx-net" as zx_net;` 导入。

## 2. 快速示例

```zynx
// no-compile: requires official packages zx-core (0.1.0), zx-dns (0.2.0), and zx-net (0.1.0)
import "zx-core" as zx_core;
import "zx-net" as zx_net;

NetStream s = NetStream();
s.connect("example.com:80", 5000);
s.sendAll("GET / HTTP/1.1\r\nHost: example.com\r\nConnection: close\r\n\r\n", 5000);
ByteBuf resp = ByteBuf();
s.readAll(&resp, 1048576, 5000);
```

## 3. 错误枚举与核心 API

- **模块结构**：`src/addr.zx`、`src/socket_os.zx`、`src/transport.zx`、`src/stream.zx`、`src/listener.zx`、`src/lib.zx`。
- **`NetError`（11 个变体）**：`InvalidAddress(str)`、`DnsFailed(str)`、`ConnectFailed(str)`、`BindFailed(str)`、`IoFailed(str)`、`Timeout`、`Closed`、`UnexpectedEof`、`TooLarge`、`Unsupported`、`OutOfMemory`（配合 `netErrorMessage`）。

| 分类 | API |
| --- | --- |
| **端点解析** | `Endpoint`、`parseEndpoint`、`parseEndpointDefault`、`resolveEndpoint` |
| **TCP 客户端** | `tcpConnectInto`、`NetStream`（`connect` / `connectHost` / `adoptFd` / `setTimeout` / `setNoDelay` / `setKeepAlive` / `shutdownWrite` / `localAddr` / `peerAddr` / `localPort` / `sendAll` / `sendAllRaw` / `recvSomeRaw` / `recvExact` / `readLine` / `readAll` / `asTransport` / `close`） |
| **TCP/UDP 监听与收发** | `NetListener`（`bind` / `bindWithBacklog` / `bindAny` / `localAddr` / `localPort` / `acceptInto` / `close`）、`NetUdp`（`bind` / `localPort` / `sendTo` / `recvFrom` / `close`） |
| **抽象传输与测试管道** | `ByteTransport`、`PipeHalf`、`MemPipe`（`endA` / `endB`） |
| **底层透传辅助** | `ZNET_SHUT_{RD,WR,RDWR}`、`znetAfInet6`、`znetInit`、`znetEncodeSockAddrV6`、`znetDecodeSockAddr`、`znetSetReuseAddr`、`znetSetNoDelay`、`znetSetKeepAlive`、`znetShutdown`、`znetQueryAddr`、`znetConnectSocketAddr`（均薄封装 `std/net/net`） |
