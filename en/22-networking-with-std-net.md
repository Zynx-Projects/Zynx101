# Chapter 22: Cross-Platform TCP/UDP Networking and HTTP Parsing

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 21](21-concurrency-threads-and-async.md).
- **Goals**:
  1. Understand how `std/net` runs on Windows x64, Linux x64 (static ELF64), and macOS ARM64 with zero external toolchains.
  2. Use RAII `TcpListener`, `TcpStream`, `UdpSocket`, and `tcpConnectFd`.
  3. Parse HTTP/1.1 request lines via `parseHttpRequestLine` (`HttpRequestLine { method, target }`).
  4. Apply the thread-per-connection concurrency model safely.

---

## 2. Core Model: One API, Three Platform Backends `Deep Dive` { #core-model }

```text
User code: TcpListener / TcpStream / UdpSocket / parseHttpRequestLine
                         │
              std/net::netInit() (lazy init)
        ┌────────────────┼────────────────┐
        ▼                ▼                ▼
  Windows x64       Linux x64        macOS ARM64
  dl_open(ws2_32)   linux_syscall6   dl_open(libSystem)
  WSAStartup(0x0202) direct syscalls  BSD sockets
  (no PE IAT edits) (static ELF64)   (sin_len=16)
```

> On Linux x64, `std/net` enables `SO_REUSEADDR` and `MSG_NOSIGNAL` (preventing `SIGPIPE` on closed peers). **Extraction notice (`v0.6` preview)**: `HttpRequestLine` / `parseHttpRequestLine` have been extracted from `std/net.zx`; see [`zx-http` `0.1.0`](packages/zx-http.md) for plaintext HTTP/1.1, and `std/poll` (Chapter 21) for `epoll`/`IOCP`/`kqueue` multiplexing.

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: Parsing an HTTP/1.1 Request Line (Moved to `zx-http`)

The snippet below shows the `v0.5.0` `std/net::parseHttpRequestLine` API (use `zx_http::parseRequestLine` from [`zx-http`](packages/zx-http.md) in the preview toolchain):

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

Expected output:

```text
method=GET target=/api/v1/health
```

### Example 2: Multi-Threaded Loopback TCP Echo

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
}
```

Runtime note: Requires a local TCP peer/port; output depends on socket arrival and OS scheduling (see the TCP byte-stream supplement below).

### Example 3: UDP Datagram Send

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

Expected output:

```text
udp_sent=6
```

---

## 4. Under the Hood & Boundaries `Deep Dive` { #under-the-hood }

- `encodeSockAddrV4` matches Windows/Linux (`u16 sin_family`) vs macOS/BSD (`u8 sin_len = 16, u8 sin_family = 2`) using `os_id()`.
- Concurrency model: **thread-per-connection** (no `epoll`/`IOCP`/`kqueue` event loop yet).
- DNS resolution, TLS, and full HTTP header/body parsing are not yet included in `std/net`.
- Always wrap raw descriptors from `acceptFd()` / `tcpConnectFd()` immediately in `TcpStream(fd)`.

---

## 5. Performance Notes & Exercises `Optional` { #exercises }

`tcp_echo` (1,000 loopback round-trips): Windows x64 ~18–22 ms; Linux x64 VM ~35–50 ms.

1. **Starter**: Test `parseHttpRequestLine` on `"POST /submit HTTP/1.1\r\n"` and malformed `"BAD"`.
2. **Intermediate**: Return `"HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok"` from Example 2's server.
3. **Challenge**: Accept 3 connections sequentially, handling each on its own thread and joining all threads before exit.

| Action | Syntax |
| --- | --- |
| Listen | `TcpListener l = TcpListener(); l.bindAndListen(127, 0, 0, 1, 8080, 16);` |
| Accept / Connect | `TcpStream(l.acceptFd())` / `tcpConnectFd(127, 0, 0, 1, 8080)` |
| Send / Recv | `s.send(str)` / `s.recv(buf, cap)` |
| UDP | `UdpSocket u = UdpSocket(); u.bind(...); u.sendTo(...);` |
| HTTP | `parseHttpRequestLine(raw)` → `{ method, target }` |
| Next | [Chapter 23: Diagnostics, Debugging Methodology and Capstone CLI](23-diagnostics-and-capstone.md) |

---

## Supplement: TCP Byte-Stream Semantics, Return Codes & Limits `Deep Dive` { #supplement-notes }

- **TCP is a byte stream**: The short examples use a single `recv`/`send` call for brevity. In real networking, loop until all expected bytes are sent/received (partial reads/writes happen!).
- **Return codes & blocking**: `recv` returns `> 0` (bytes read), `0` (EOF / peer closed), or `-1` (error). `send` returns bytes written or `-1`. `acceptFd` blocks with no timeout (`-1` on error).
- **Missing features**: No DNS resolution, no TLS, no IPv6, and no `epoll`/`kqueue` event loop.
- **`0.4.0` timeouts, non-blocking & `poll`**: `setSocketRecvTimeout(fd, ms)`, `setSocketSendTimeout(fd, ms)`, `setNonBlocking(fd, enabled)` (also as methods on `TcpStream`/`TcpListener`/`UdpSocket`), `tcpConnectTimeout(a, b, c, d, port, ms)`, `pollFds(fds, ms)`, and `pollOne(fd, events, ms)` (flags: `POLL_IN`, `POLL_OUT`, `POLL_ERR`, `POLL_HUP`).
- **`HttpRequestLine` lifetime & deprecation**: Slice fields borrow the raw input buffer; marked deprecated (`v0.6`) in `0.4.0` for planned extraction in `v0.7`.
- **Benchmark note**: Historical `tcp_echo.zx` figures (2026-12-21: Windows host `18–22 ms` vs Linux VM `35–48 ms`, no macOS figure) mix bare metal and VM environments.
