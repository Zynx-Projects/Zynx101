# `zx-http`（`0.1.0`）实战教程

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.6.0`（正式版）** · 形态：单文件 `.zp` · 隐式 `std/` 依赖：`std/mem`、`std/net`、`std/result`

构建于 `std/net` 之上的纯 Zynx **明文 HTTP/1.1** 客户端、严格编解码器与单线程阻塞服务端库。当前版本不含 TLS/HTTPS 与 DNS 解析，专注于安全边界清晰的 IPv4 HTTP/1.1 通信与协议解析。

## 前置条件与两种导入方式

- 已安装 `Zynx >= 0.6.0` 工具链（含 `zynxc` 与 `std/`）。
- 已获取 `zx-http-0.1.0.zp`（或本地包目录中的 `zx-http.zp`）。

**方式一：`zxpkg import`**（校验 SHA-256，适用于工程项目）：

```text
zxpkg import zx-http-0.1.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
```

**方式二：`zynxc -L <包目录>`**（适用于本地开发与文档验证）：

```text
zynxc build main.zx --std-dir <std目录> -L <包含 zx-http.zp 的目录> -o app.exe
```

> **命名参数调用提示**：当前 `zynxc 0.6.0` 调用带命名参数的函数（如 `decodeChunked(..., maxBytes: 4)`、`httpGet(..., timeoutMs: 5000)`、`srv.acceptConn(timeoutMs: 5000)`）时，顶层自由函数须省略 `zx_http::` 前缀调用。

---

## 第 1 步：严格解析 URL、请求行与状态行

`parseHttpUrl`、`parseRequestLine` 与 `parseStatusLine` 在解析入口即实施安全约束：拒绝 `https://`、拒绝 DNS 域名、拒绝非法端口（`1..65535` 之外）以及拒绝裸 `\r` 控制字符。成功返回的 `*HttpUrl` 拥有内部堆缓冲，使用完必须 `delete`。

```zynx
// requires-pkg: zx-http
import "std/console";
import "std/result";
import "zx-http" as zx_http;

fn urlRejected(str raw) => bool {
    return match zx_http::parseHttpUrl(raw) {
        Ok(u) => { delete u; false },
        Err(e) => true,
    };
}

fn main() => int {
    match zx_http::parseHttpUrl("http://127.0.0.1:8080/hello?a=1#frag") {
        Ok(u) => {
            printf("host={} port={} target={} hdr={}\n", u.host(), u.port(), u.target(), u.hostHeader());
            delete u;
        },
        Err(e) => { return 1; },
    }
    printf("rej_https={} rej_dns={} rej_port={}\n",
        urlRejected("https://127.0.0.1/"),
        urlRejected("http://example.com/"),
        urlRejected("http://127.0.0.1:99999/"));

    match zx_http::parseRequestLine("POST /items?x=1 HTTP/1.1\r\n") {
        Ok(tup) => {
            str m = ""; str t = ""; str v = "";
            m, t, v = tup;
            printf("req={} {} {}\n", m, t, v);
        },
        Err(e) => { return 2; },
    }
    bool bareCrRejected = match zx_http::parseRequestLine("BAD\rline HTTP/1.1\r\n") {
        Ok(tup) => false,
        Err(e) => true,
    };
    match zx_http::parseStatusLine("HTTP/1.1 404 Not Found\r\n") {
        Ok(tup) => {
            str v = ""; int code = 0; str reason = "";
            v, code, reason = tup;
            printf("status={} {} {} bare_cr_rej={}\n", v, code, reason, bareCrRejected);
        },
        Err(e) => { return 3; },
    }
    return 0;
}
```

预计输出：

```text
host=127.0.0.1 port=8080 target=/hello?a=1 hdr=127.0.0.1:8080
rej_https=true rej_dns=true rej_port=true
req=POST /items?x=1 HTTP/1.1
status=HTTP/1.1 404 Not Found bare_cr_rej=true
```

---

## 第 2 步：`HttpHeaders` 大小写不敏感操作与报文编码

`HttpHeaders` 内部维护堆拷贝：
- **`set`** 会先删除所有同名旧项（ASCII 大小写不敏感）再写入新值；
- **`append`** 保留同名多值（如多个 `Set-Cookie`）；
- 两者都会校验合法 HTTP token 名称并拒绝 CR / LF / NUL 注入（如 `"ok\r\nEvil: 1"`）。

`encodeHttpRequest` 与 `encodeHttpResponse` 返回堆分配的报文字符串 `str`，发送或比对完必须调用 `str_free`。

```zynx
// requires-pkg: zx-http
import "std/console";
import "std/mem";
import "std/result";
import "zx-http" as zx_http;

fn main() => int {
    *HttpHeaders hdrs = new HttpHeaders();
    hdrs.set("X-Custom", "one");
    hdrs.set("x-custom", "two");
    hdrs.append("X-Tag", "alpha");
    hdrs.append("X-Tag", "beta");
    bool crlfRejected = match hdrs.set("X-Bad", "ok\r\nEvil: 1") {
        Ok(n) => false,
        Err(e) => true,
    };
    printf("count={} get={} crlf_rej={}\n", hdrs.count(), hdrs.get("X-CUSTOM"), crlfRejected);

    match zx_http::encodeHttpRequest("POST", "127.0.0.1:8080", "/echo", hdrs, "abc") {
        Ok(wire) => {
            printf("req_len={}\n", wire.len);
            str_free(wire);
        },
        Err(e) => { delete hdrs; return 1; },
    }
    match zx_http::encodeHttpResponse(200, "", null, "ok") {
        Ok(wire) => {
            bool ok = wire == "HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Length: 2\r\n\r\nok";
            printf("resp_exact={}\n", ok);
            str_free(wire);
        },
        Err(e) => { delete hdrs; return 2; },
    }
    delete hdrs;
    return 0;
}
```

预计输出：

```text
count=3 get=two crlf_rej=true
req_len=128
resp_exact=true
```

---

## 第 3 步：`decodeChunked` 分块解码、扩展与截断防护

HTTP/1.1 分块编码允许在十六进制长度后附带 `;ext=1` 扩展参数。`decodeChunked(raw, maxBytes: ...)` 会严格校验 CRLF 边界、拒绝未闭合数据以及超过 `maxBytes` 的载荷（返回 `HttpError::BodyTooLarge`）。返回的非空 `str` 同样须调用 `str_free`。

```zynx
// requires-pkg: zx-http
import "std/console";
import "std/mem";
import "std/result";
import "zx-http" as zx_http;

fn main() => int {
    match zx_http::decodeChunked("5;ext=1\r\nHello\r\n7\r\n, Zynx!\r\n0\r\n\r\n") {
        Ok(s) => {
            printf("decoded={}\n", s);
            str_free(s);
        },
        Err(e) => { return 1; },
    }
    bool overLimit = match decodeChunked("A\r\n0123456789\r\n0\r\n\r\n", maxBytes: 4) {
        Ok(s) => { str_free(s); false },
        Err(e) => match e { BodyTooLarge => true, _ => false },
    };
    bool truncated = match zx_http::decodeChunked("5\r\nHel") {
        Ok(s) => { str_free(s); false },
        Err(e) => match e { MalformedMessage(msg) => true, _ => false },
    };
    printf("over_limit={} truncated={}\n", overLimit, truncated);
    return 0;
}
```

预计输出：

```text
decoded=Hello, Zynx!
over_limit=true truncated=true
```

---

## 第 4 步：客户端辅助函数与 `HttpError` 错误匹配

`httpGet`、`httpPost` 与通用 `httpRequest` 均为阻塞式 IPv4 直连调用，默认超时 `HTTP_DEFAULT_TIMEOUT_MS = 10000`（10 s），会自动解码 `Transfer-Encoding: chunked` 响应体。下面的示例离线演示对非法 URL 的 `HttpError::InvalidUrl` 拦截与自定义 `httpRequest` 的超时/错误分类。

```zynx
// requires-pkg: zx-http
import "std/console";
import "std/result";
import "zx-http" as zx_http;

fn errTag(zx_http::HttpError e) => str {
    return match e {
        InvalidUrl(m) => "InvalidUrl",
        MalformedMessage(m) => "MalformedMessage",
        HeaderTooLarge => "HeaderTooLarge",
        BodyTooLarge => "BodyTooLarge",
        UnsupportedEncoding(m) => "UnsupportedEncoding",
        InvalidHeaderNameOrValue => "InvalidHeaderNameOrValue",
        ConnectFailed(m) => "ConnectFailed",
        IoFailed(m) => "IoFailed",
        Timeout => "Timeout",
        Closed => "Closed",
        OutOfMemory => "OutOfMemory",
    };
}

fn main() => int {
    str e1 = match httpGet("https://127.0.0.1/", timeoutMs: 1000) {
        Ok(resp) => { delete resp; "unexpected" },
        Err(e) => errTag(e),
    };
    str e2 = match httpPost("http://example.com/api", "text/plain", "hi", timeoutMs: 1000) {
        Ok(resp) => { delete resp; "unexpected" },
        Err(e) => errTag(e),
    };
    *HttpHeaders custom = new HttpHeaders();
    custom.set("X-Client", "zynx-demo");
    str e3 = match httpRequest("DELETE", "http://127.0.0.1:0/item", custom, "", timeoutMs: 1000, maxBodyBytes: 4096) {
        Ok(resp) => { delete resp; "unexpected" },
        Err(e) => errTag(e),
    };
    delete custom;
    printf("e1={} e2={} e3={}\n", e1, e2, e3);
    return 0;
}
```

预计输出：

```text
e1=InvalidUrl e2=InvalidUrl e3=InvalidUrl
```

---

## 综合实战：多线程回环迷你 REST 服务端 + 客户端

本例在子线程启动 `HttpServer`（使用 `19400..19431` 端口递增回退避开 `TIME_WAIT` 占用），顺序处理 4 个路由：
- `GET /ping` → `200 "pong"`
- `POST /echo` → `200` 回显请求体
- `GET /chunked` → 原始分块响应 `200 "hello, world"`
- 其余路径 → `404 "missing"`

注意 `delete req` 与 `delete conn` 显式写在 `match` 分支内（避免在条件分支内写 `defer` 触发 `E0218`），并显式传入 `HTTP_MAX_BODY_BYTES` 给 `conn.readRequest(...)`。

```zynx
// requires-pkg: zx-http
import "std/console";
import "std/mem";
import "std/result";
import "std/sync";
import "std/thread";
import "zx-http" as zx_http;

struct ServerState {
    AtomicInt ready;
    AtomicInt handled;
    int port;
}

fn makeUrl(int port, str path) => str {
    *u8 buf = alloc(128);
    str prefix = "http://127.0.0.1:";
    copy_bytes(buf, prefix.ptr, prefix.len);
    int n = prefix.len;
    *u8 digits = alloc(16);
    int pv = port;
    int dn = 0;
    while pv > 0 { digits[dn] = (48 + (pv % 10)) as u8; pv = pv / 10; dn += 1; }
    int di = dn - 1;
    while di >= 0 { buf[n] = digits[di]; n += 1; di -= 1; }
    free(digits);
    copy_bytes(&buf[n], path.ptr, path.len);
    return str_from_parts(buf, n + path.len);
}

fn serverWorker(*u8 rawArg) => void {
    *ServerState st = rawArg as *ServerState;
    HttpServer srv = HttpServer();
    int p = st.port;
    bool bound = false;
    int tries = 0;
    while !bound && tries < 32 {
        match srv.bind(127, 0, 0, 1, p, backlog: 4) {
            Ok(fd) => { bound = true; },
            Err(e) => { p += 1; tries += 1; },
        }
    }
    if !bound { atomicStore(&st.ready, -1); return; }
    st.port = p;
    atomicStore(&st.ready, 1);

    int count = 0;
    int i = 0;
    while i < 4 {
        match srv.acceptConn(timeoutMs: 5000) {
            Ok(conn) => {
                conn.setRecvTimeout(5000);
                conn.setSendTimeout(5000);
                match conn.readRequest(HTTP_MAX_BODY_BYTES) {
                    Ok(req) => {
                        if req.method() == "GET" && req.target() == "/ping" {
                            conn.writeText(200, "pong");
                        } else if req.method() == "POST" && req.target() == "/echo" {
                            conn.writeText(200, req.body());
                        } else if req.method() == "GET" && req.target() == "/chunked" {
                            conn.sendRaw("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\n5\r\nhello\r\n7\r\n, world\r\n0\r\n\r\n");
                        } else {
                            conn.writeText(404, "missing");
                        }
                        count += 1;
                        delete req;
                    },
                    Err(e) => {},
                }
                delete conn;
            },
            Err(e) => { break; },
        }
        i += 1;
    }
    atomicStore(&st.handled, count);
}

fn checkGet(int port, str path, int expCode, str expBody) => bool {
    str url = makeUrl(port, path);
    bool ok = match httpGet(url, timeoutMs: 5000) {
        Ok(r) => { bool m = r.statusCode() == expCode && r.body() == expBody; delete r; m },
        Err(e) => false,
    };
    str_free(url);
    return ok;
}

fn main() => int {
    ServerState st = ServerState { ready: AtomicInt { value: 0 }, handled: AtomicInt { value: 0 }, port: 19400 };
    Thread th = spawn_thread(serverWorker, &st as *u8);
    while atomicLoad(&st.ready) == 0 {}
    if atomicLoad(&st.ready) < 0 { join_thread(th); return 1; }

    bool okPing = checkGet(st.port, "/ping", 200, "pong");
    str echoUrl = makeUrl(st.port, "/echo");
    bool okEcho = match httpPost(echoUrl, "text/plain", "hello http", timeoutMs: 5000) {
        Ok(r) => { bool m = r.statusCode() == 200 && r.body() == "hello http"; delete r; m },
        Err(e) => false,
    };
    str_free(echoUrl);
    bool okChunk = checkGet(st.port, "/chunked", 200, "hello, world");
    bool ok404 = checkGet(st.port, "/missing", 404, "missing");

    join_thread(th);
    printf("ping={} echo={} chunked={} not_found={} handled={}\n",
        okPing, okEcho, okChunk, ok404, atomicLoad(&st.handled));
    return 0;
}
```

预计输出：

```text
ping=true echo=true chunked=true not_found=true handled=4
```

---

## 安全边界与常见陷阱

| 边界 / 陷阱 | 说明 | 应对方式 |
| --- | --- | --- |
| 仅明文 HTTP/1.1 | 无 TLS / HTTPS | 传入 `https://` 直接返回 `HttpError::InvalidUrl`；公网加密需求请前置 TLS 代理 |
| 仅 IPv4 直连 | 无 DNS 解析 | URL 主机必须为点分十进制 IPv4；域名可单独写入 `Host` 请求头 |
| 请求走私守卫 | 拒绝冲突的 `Transfer-Encoding` + `Content-Length` 及重复且不一致的 `Content-Length` | 服务端自动返回 `MalformedMessage`；发送端不要同时设置这两个头 |
| `conn.readRequest(HTTP_MAX_BODY_BYTES)` | 建议显式传入最大请求体上限（默认 4 MiB） | 避免对不受信任客户端敞开无界内存读取 |
| 分支内 `delete` 避免 `E0218` | Zynx 禁止在 `if`/`while`/`match` 分支内使用 `defer`（触发 `E0218`） | 在 `Ok(req)` / `Ok(conn)` 分支末尾显式调用 `delete req;` / `delete conn;` |
| `str_free` 释放规则 | `encodeHttpRequest`、`encodeHttpResponse`、`decodeChunked` 返回堆分配 `str` | 使用完调用 `str_free`（空字符串除外）；`req.body()` / `resp.body()` 为借用切片，随对象 `delete` 自动释放 |

<details>
<summary>内部实现：报文分帧与反走私状态流</summary>

```mermaid
flowchart TD
    R["接收字节流至 CRLFCRLF"] --> H["解析起始行与头字段 (<=16KiB, <=64项)"]
    H --> C{"检查 Framing 头"}
    C -->|"同时含 TE 与 CL"| E["拒绝: MalformedMessage"]
    C -->|"Transfer-Encoding: chunked"| CH["严格 decodeChunked (含 maxBytes)"]
    C -->|"Content-Length: N"| CL["精确读取 N 字节 (<=maxBodyBytes)"]
    C -->|"均无"| DF["请求体视作 0；响应读至 EOF"]
```

公开常量：`HTTP_MAX_HEADER_BYTES` (`16384`)、`HTTP_MAX_HEADERS` (`64`)、`HTTP_MAX_BODY_BYTES` (`4194304`)、`HTTP_DEFAULT_TIMEOUT_MS` (`10000`)。

</details>

---

## 分级练习

1. **入门（自定义请求头回显）**：扩展综合实战服务端，增加 `GET /ua` 路由返回 `req.header("User-Agent")`，并用 `httpRequest` 传入自定义 `HttpHeaders` 验证大小写不敏感读取。
   <details><summary>提示</summary>传入 `extraHeaders` 后别忘了在调用返回后 `delete hdrs;`。</details>
2. **进阶（严格分块测试）**：测试 `decodeChunked` 面对缺失末尾 `0\r\n\r\n`、非十六进制长度 `"Z\r\n"` 与含 Trailer 头 `"0\r\nX-Check: 1\r\n\r\n"` 的行为。
   <details><summary>提示</summary>本包支持零块后的合法 Trailer 行，但遇到裸 `\r` 或截断会返回 `MalformedMessage`。</details>
3. **挑战（并发多请求压测）**：保留端口回退逻辑，将服务端改为循环接受请求并使用多个 `spawn_thread` 并发请求 `/ping`，统计总成功数并确保无套接字泄漏。
   <details><summary>提示</summary>每个并发客户端与服务端连接都必须各自 `delete resp` / `delete req` / `delete conn`，并使用 `AtomicInt` 统计成功数。</details>

---

## 完整 API 速查

**`HttpError`（11 个变体）**：`InvalidUrl(str)`、`MalformedMessage(str)`、`HeaderTooLarge`、`BodyTooLarge`、`UnsupportedEncoding(str)`、`InvalidHeaderNameOrValue`、`ConnectFailed(str)`、`IoFailed(str)`、`Timeout`、`Closed`、`OutOfMemory`。

| 分类 | API |
| --- | --- |
| **常量** | `HTTP_MAX_HEADER_BYTES` (`16384`)、`HTTP_MAX_HEADERS` (`64`)、`HTTP_MAX_BODY_BYTES` (`4194304`)、`HTTP_DEFAULT_TIMEOUT_MS` (`10000`) |
| **编解码** | `parseHttpUrl`、`parseRequestLine`、`parseStatusLine`、`decodeChunked(raw, maxBytes:)`、`encodeHttpRequest`、`encodeHttpResponse`、`httpStatusReason` |
| **消息模型** | `HttpUrl`、`HttpHeaders`（`set`/`append`/`get`/`has`/`keyAt`/`valueAt`/`count`/`clear`）、`HttpRequest`、`HttpResponse` |
| **客户端** | `httpRequest`、`httpGet(url, timeoutMs:)`、`httpPost(url, contentType, body, timeoutMs:)` |
| **服务端** | `HttpServer`（`bind`/`acceptConn`/`rawFd`/`close`）、`HttpConn`（`setRecvTimeout`/`setSendTimeout`/`readRequest`/`writeResponse`/`writeText`/`sendRaw`/`rawFd`/`close`） |

下一步：[`zx-ui`（0.1.0）](zx-ui.md)
