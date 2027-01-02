# `zx-net` (`0.1.0`): Overview & API Reference

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.7.0 <1.0.0`** · Layout: multi-module `ZXA1` package (6 modules, `exports = ["src/lib.zx"]`) · **Package deps: `zx-core 0.1.0, zx-dns 0.2.0`**

Dual-stack TCP/UDP wrapper accepting unified `"host:port"`, `"127.0.0.1:8080"`, and `"[::1]:8080"` endpoints, alongside the `ByteTransport` abstraction and socketless `MemPipe` pairs for deterministic protocol testing in `zx-tls` and `zx-http`. Back to [Official Packages Overview](../index.md) · [Offline `.zp` Guide](../guide.md)

## 1. Install & Import

```text
# Option A: zxpkg install (in topological dependency order)
zxpkg install zx-core-0.1.0.zp --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-dns-0.2.0.zp  --project --dir my_app --sha256 <sha256-dns>
zxpkg install zx-net-0.1.0.zp  --project --dir my_app --sha256 <sha256-net>

# Option B: zynxc -L direct load
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

Import with `import "zx-core" as zx_core;` and `import "zx-net" as zx_net;`.

## 2. Quickstart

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

## 3. Errors & Core API

- **Modules**: `src/addr.zx`, `src/socket_os.zx`, `src/transport.zx`, `src/stream.zx`, `src/listener.zx`, `src/lib.zx`.
- **`NetError` (11 variants)**: `InvalidAddress(str)`, `DnsFailed(str)`, `ConnectFailed(str)`, `BindFailed(str)`, `IoFailed(str)`, `Timeout`, `Closed`, `UnexpectedEof`, `TooLarge`, `Unsupported`, `OutOfMemory` (with `netErrorMessage`).

| Area | API |
| --- | --- |
| **Endpoints** | `Endpoint`, `parseEndpoint`, `parseEndpointDefault`, `resolveEndpoint` |
| **TCP client** | `tcpConnectInto`, `NetStream` (`connect` / `connectHost` / `adoptFd` / `setTimeout` / `setNoDelay` / `setKeepAlive` / `shutdownWrite` / `localAddr` / `peerAddr` / `localPort` / `sendAll` / `sendAllRaw` / `recvSomeRaw` / `recvExact` / `readLine` / `readAll` / `asTransport` / `close`) |
| **TCP/UDP listeners** | `NetListener` (`bind` / `bindWithBacklog` / `bindAny` / `localAddr` / `localPort` / `acceptInto` / `close`), `NetUdp` (`bind` / `localPort` / `sendTo` / `recvFrom` / `close`) |
| **Transport & testing** | `ByteTransport`, `PipeHalf`, `MemPipe` (`endA` / `endB`) |
| **Low-level socket helpers** | `ZNET_SHUT_{RD,WR,RDWR}`, `znetSetReuseAddr`, `znetSetNoDelay`, `znetSetKeepAlive`, `znetSetV6Only`, `znetConnectSocketAddr` |
