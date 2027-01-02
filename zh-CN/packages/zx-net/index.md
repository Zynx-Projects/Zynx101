# `zx-net`（`0.1.0`）：简介与 API 总览

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.7.0 <1.0.0`** · 形态：多模块 `ZXA1` 包（6 个模块，`exports = ["src/lib.zx"]`） · **官方包依赖：`zx-core 0.1.0, zx-dns 0.2.0`**

面向应用层与协议层的双栈 TCP/UDP 封装，统一接受 `"host:port"`、`"127.0.0.1:8080"`、`"[::1]:8080"` 端点字符串，提供 `ByteTransport` 抽象与无 socket 内存双向管道 `MemPipe`（方便 `zx-tls` / `zx-http` 做确定性协议测试）。返回 [官方包总览](../index.md) · [离线 `.zp` 指南](../guide.md)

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
| **底层封装** | `ZNET_SHUT_{RD,WR,RDWR}`、`znetSetReuseAddr`、`znetSetNoDelay`、`znetSetKeepAlive`、`znetSetV6Only`、`znetConnectSocketAddr` |
