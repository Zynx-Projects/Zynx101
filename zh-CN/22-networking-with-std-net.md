# 第 22 课：三端 TCP/UDP 网络编程与 HTTP 解析

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 21 课](21-concurrency-threads-and-async.md)。
- **本课目标**：
  1. 理解 `std/net` 在 Windows x64、Linux x64（静态 ELF64）与 macOS ARM64 上的三种零外部工具链实现。
  2. 掌握 RAII `TcpListener`、`TcpStream`、`UdpSocket` 与 `tcpConnectFd` 的完整收发流程。
  3. 学会使用 `parseHttpRequestLine` 解析 HTTP/1.1 请求行（注意字段只有 `method` 与 `target`）。
  4. 了解“线程每连接”并发模型与回环自测写法。

---

## 2. 核心原理：一套 API，三套平台原语 `深入` { #core-model }

```text
用户代码：TcpListener / TcpStream / UdpSocket / parseHttpRequestLine
                         │
              std/net::netInit() (惰性初始化)
        ┌────────────────┼────────────────┐
        ▼                ▼                ▼
  Windows x64       Linux x64        macOS ARM64
  dl_open(ws2_32)   linux_syscall6   dl_open(libSystem)
  WSAStartup(0x0202) 直连内核 syscall BSD sockets
  (零 PE IAT 改动)   (静态 ELF64 可用) (sin_len=16)
```

> 三端基础 IPv4 TCP/UDP 原语现已可用（Linux 端启用了 `SO_REUSEADDR` 与 `MSG_NOSIGNAL` 防 `SIGPIPE`）。**拆包说明（`v0.6` 预览）**：`HttpRequestLine` / `parseHttpRequestLine` 已从 `std/net.zx` 迁出，完整明文 HTTP/1.1 编解码、客户端与单线程服务端见官方独立包 [`zx-http` `0.1.0`](packages/zx-http.md)；`epoll`/`IOCP`/`kqueue` 事件多路复用见 `std/poll`（第 21 课）。

---

## 3. 渐进式实战 `必学` { #hands-on }

### 示例 1：HTTP/1.1 请求行解析（已迁至官方包 `zx-http`）

以下为 `v0.5.0` 的 `std/net::parseHttpRequestLine` 历史写法（预览版请改用 [`zx-http`](packages/zx-http.md) 的 `zx_http::parseRequestLine`）：

```zynx
// no-compile
import "std/console";
import "std/net";

fn main() => int {
    str raw = "GET /api/v1/health HTTP/1.1\r\nHost: 127.0.0.1\r\n\r\n";
    match parseHttpRequestLine(raw) {
        Ok(req) => printf("method={} target={}\n", req.method, req.target),
        Err(_) => printf("bad request line\n"),
    }
    return 0;
}
```

预计输出：

```text
method=GET target=/api/v1/health
```

### 示例 2：多线程本地回环 TCP 回显（Echo）

这是一个完整的单文件服务端+客户端自测程序：主线程绑定 `127.0.0.1:18765`，子线程连接并发送 `"ping"`，服务端接收并原样回传。

```zynx
import "std/console";
import "std/mem";
import "std/net";
import "std/thread";

struct EchoClientCtx {
    int port;
    bool ok;
}

fn clientThread(*u8 raw) => void {
    *EchoClientCtx ctx = raw as *EchoClientCtx;
    match tcpConnectFd(127, 0, 0, 1, ctx.port) {
        Ok(fd) => {
            TcpStream sock = TcpStream(fd);
            sock.send("ping");
            *u8 buf = allocZeroed<u8>(64);
            int n = sock.recv(buf, 64);
            if n == 4 {
                str reply = str_from_parts(buf, n);
                ctx.ok = reply == "ping";
            }
            free(buf);
        },
        Err(_) => { ctx.ok = false; },
    }
}

fn main() => int {
    int port = 18765;
    TcpListener listener = TcpListener();
    match listener.bindAndListen(127, 0, 0, 1, port, 8) {
        Ok(_) => {},
        Err(_) => {
            printf("bind failed\n");
            return 1;
        },
    }

    EchoClientCtx ctx = EchoClientCtx { port: port, ok: false };
    Thread ct = spawn_thread(clientThread, (&ctx) as *u8);

    int cfd = listener.acceptFd();
    if cfd >= 0 {
        TcpStream conn = TcpStream(cfd);
        *u8 buf = allocZeroed<u8>(64);
        int n = conn.recv(buf, 64);
        if n > 0 {
            conn.send(str_from_parts(buf, n));
        }
        free(buf);
    }
    join_thread(ct);
    printf("echo_ok={}\n", ctx.ok);
    return 0;
} // ~TcpListener() 自动关闭监听套接字
```

运行说明：依赖本机 TCP 端口与对端收发，输出随连接与分包时序变化（详见文末 TCP 字节流补充说明）。

### 示例 3：UDP 单播发送（简化单向演示；接收端使用 `recvFrom`）

```zynx
import "std/console";
import "std/net";

fn main() => int {
    UdpSocket udp = UdpSocket();
    match udp.bind(127, 0, 0, 1, 0) {
        Ok(_) => {
            int sent = udp.sendTo("hi-udp", 127, 0, 0, 1, 18766);
            printf("udp_sent={}\n", sent);
        },
        Err(_) => printf("udp bind failed\n"),
    }
    return 0;
}
```

预计输出：

```text
udp_sent=6
```

---

## 4. 底层原理与设计边界 `深入` { #under-the-hood }

- **`encodeSockAddrV4` 字节序差异**：Windows/Linux 的 `sockaddr_in` 前 2 字节是 16 位小端 `AF_INET`（`[2, 0]`）；macOS/BSD 前 2 字节是 `u8 sin_len = 16, u8 sin_family = 2`（`[16, 2]`）。`std/net` 自动按 `os_id()` 处理！
- **并发模型**：当前 `std/net` 采用**线程每连接**（配合 `std/thread`），尚无 `epoll` / `IOCP` / `kqueue` 异步事件循环。在 C10K 级别的高并发场景需自行规划连接上限。
- **尚未内置**：DNS 域名解析、TLS/OpenSSL、完整 HTTP 请求头/请求体解析（`parseHttpRequestLine` 仅解析首行）。
- **`TcpStream` 所有权**：`tcpConnectFd` 和 `listener.acceptFd()` 返回的是原始 `int fd`；务必立刻包进 `TcpStream(fd)` 让 `~TcpStream()` 在作用域结束时自动 `close()`。

---

## 5. 常见报错与排查实录 `必学` { #common-errors }

- **误读 `req.version`**：`HttpRequestLine` 只有 `method` 和 `target` 两个字段。
- **端口被占用导致 `bind() failed`**：Windows/Linux 测试时建议换用高位未占用端口，或绑定 `port = 0`（UDP 场景）。
- **忘记包装 `acceptFd()` 返回值**：裸 `fd` 不会自动关闭，长运行服务端会泄漏文件描述符。

---

## 6. 横向对比与分级练习 `选学` { #comparison-and-exercises }

| 平台 | `benchmarks/tcp_echo.zx`（1000 次回环往返实测） |
| --- | --- |
| Windows x64 | ~18–22 ms |
| Linux x64（Debian 13 VM） | ~35–50 ms |

### 练习
1. **入门**：测试 `parseHttpRequestLine` 对 `"POST /submit HTTP/1.1\r\n"` 和畸形串 `"BAD"` 的返回分支。
2. **进阶**：把示例 2 的服务端改成收到任意请求后返回一个完整的最小 HTTP/1.1 响应：`"HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok"`。
3. **挑战**：写一个循环 `acceptFd()` 的多连接回显服务器（每连接起一个线程处理，处理完退出线程；限定接收 3 个连接后正常退出）。

<details>
<summary>参考思路（点击展开）</summary>

- 挑战题中为 3 个连接分别保存 `Thread` 句柄并在循环结束后统一 `join_thread`。

</details>

---

## 7. 本课速查卡 `必学` { #cheat-sheet }

| 操作 | 写法 |
| --- | --- |
| 监听 | `TcpListener l = TcpListener(); l.bindAndListen(127, 0, 0, 1, 8080, 16);` |
| 接受/连接 | `TcpStream s = TcpStream(l.acceptFd());` / `tcpConnectFd(127, 0, 0, 1, 8080)` |
| 收发/关闭 | `s.send(str)` / `s.recv(buf, cap)` / `s.close()`（或 RAII） |
| UDP | `UdpSocket u = UdpSocket(); u.bind(...); u.sendTo(...);` |
| HTTP 请求行 | `parseHttpRequestLine(raw)` → `HttpRequestLine { method, target }` |
| 下一步 | [第 23 课：错误码体系、排查方法论与综合 CLI 项目](23-diagnostics-and-capstone.md) |

---

## 补充：TCP 字节流收发、`recv`/`send` 三态与基准说明 `深入` { #supplement-notes }

- **TCP 是字节流，而非消息包！** 上文示例中单次 `recv(buf, 64)` 与忽略 `send` 返回值仅为演示简化——真实网络中可能只收到/发出部分字节！生产代码请写循环收满/发完：

```zynx
fn sendAll(*TcpStream s, str data) => bool {
    int sent = 0;
    while sent < data.len {
        int n = s.send(str_from_parts(&data.ptr[sent], data.len - sent));
        if n <= 0 { return false; }
        sent += n;
    }
    return true;
}
```

- **三态返回值与阻塞**：`TcpStream.recv` 返回 `> 0`（读取字节数）、`0`（对端正常关闭 EOF）、`-1`（错误）；`send` 返回写入字节数或 `-1`；`acceptFd` 为**阻塞调用且无超时**，失败返回 `-1`。
- **`HttpRequestLine` 寿命与弃用预告**：解析结果中的切片字段**借用原始请求缓冲区**，缓冲释放或复用后即悬垂；自 `0.4.0` 起 `HttpRequestLine` 已标 deprecated (`v0.6`)，计划在 `v0.7` 迁出为独立包。
- **`0.4.0` 超时、非阻塞与 `poll`**：支持 `setSocketRecvTimeout(fd, ms)`、`setSocketSendTimeout(fd, ms)`、`setNonBlocking(fd, enabled)`（以及 `TcpStream`/`TcpListener`/`UdpSocket` 同名方法）、`tcpConnectTimeout(a, b, c, d, port, ms)`、`pollFds(fds, ms)` 与 `pollOne(fd, events, ms)`（事件掩码：`POLL_IN`、`POLL_OUT`、`POLL_ERR`、`POLL_HUP`）。
- **基准条件说明**：`benchmarks/tcp_echo.zx` 历史记录（Windows x64 实机 `18–22 ms` vs Linux x64 VM `35–48 ms`，无 macOS 数据，测量日期 2026-12-21）中 VM 与物理机结果不可直接横向对比。
