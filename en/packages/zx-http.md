# `zx-http` (`0.1.0`) Hands-On Tutorial

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.6.0` (stable)** · Layout: single-file `.zp` · Implicit `std/` deps: `std/mem`, `std/net`, `std/result`

Pure-Zynx **plaintext HTTP/1.1** client, strict codecs, and single-threaded blocking server built on `std/net`. It intentionally omits TLS/HTTPS and DNS resolution, focusing on strict IPv4 HTTP/1.1 framing and safety guards.

## Prerequisites and Two Import Paths

- `Zynx >= 0.6.0` toolchain installed (`zynxc` and `std/`).
- `zx-http-0.1.0.zp` (or local `zx-http.zp` inside your package directory).

**Option 1: `zxpkg import`** (verifies SHA-256; recommended for applications):

```text
zxpkg import zx-http-0.1.0.zp --dir my_app --sha256 <64-hex-sha256>
```

**Option 2: `zynxc -L <pkg-dir>`** (recommended for local experiments and testing):

```text
zynxc build main.zx --std-dir <std-dir> -L <dir-containing-zx-http.zp> -o app.exe
```

> **Named-argument note**: In `zynxc 0.6.0`, top-level functions called with named arguments (`decodeChunked(..., maxBytes: 4)`, `httpGet(..., timeoutMs: 5000)`) must be called unqualified without `zx_http::`.

---

## Step 1: Strict Parsing (`parseHttpUrl`, `parseRequestLine`, `parseStatusLine`)

Parsers enforce protocol boundaries up front: rejecting `https://`, DNS hostnames, out-of-range ports (outside `1..65535`), and bare `\r`. Returned `*HttpUrl` objects own heap buffers and must be released with `delete`.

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

Expected output:

```text
host=127.0.0.1 port=8080 target=/hello?a=1 hdr=127.0.0.1:8080
rej_https=true rej_dns=true rej_port=true
req=POST /items?x=1 HTTP/1.1
status=HTTP/1.1 404 Not Found bare_cr_rej=true
```

---

## Step 2: `HttpHeaders` and Wire Message Encoding

`HttpHeaders` stores heap copies of names and values:
- **`set`** replaces any existing entries matching the name (ASCII case-insensitive);
- **`append`** preserves multiple entries (such as repeated `Set-Cookie` headers);
- both validate HTTP token syntax and reject CR / LF / NUL injection (such as `"ok\r\nEvil: 1"`).

`encodeHttpRequest` and `encodeHttpResponse` return heap-owned wire strings — release them with `str_free`.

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

Expected output:

```text
count=3 get=two crlf_rej=true
req_len=128
resp_exact=true
```

---

## Step 3: `decodeChunked` (Extensions, Limits, and Truncation)

HTTP/1.1 chunk size lines may include `;ext=1` extensions. `decodeChunked(raw, maxBytes: ...)` validates CRLF framing, rejects truncated bodies, and returns `HttpError::BodyTooLarge` when decoded bytes exceed `maxBytes`. Free non-empty decoded strings with `str_free`.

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

Expected output:

```text
decoded=Hello, Zynx!
over_limit=true truncated=true
```

---

## Step 4: Client Helpers and `HttpError` Handling

`httpGet`, `httpPost`, and `httpRequest` perform blocking IPv4 HTTP/1.1 calls with default timeout `HTTP_DEFAULT_TIMEOUT_MS = 10000` (10 s) and decode `Transfer-Encoding: chunked` automatically. This offline example exercises `InvalidUrl` validation across all three entry points and matches all 11 `HttpError` variants.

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

Expected output:

```text
e1=InvalidUrl e2=InvalidUrl e3=InvalidUrl
```

---

## Capstone Mini-Project: Multi-Threaded Loopback Mini REST Server + Client

A background thread binds `HttpServer` with port-increment fallback (`19400..19431`) to sidestep `TIME_WAIT` collisions and serves four sequential routes:
- `GET /ping` → `200 "pong"`
- `POST /echo` → `200` echoing request body
- `GET /chunked` → raw chunked `200 "hello, world"`
- everything else → `404 "missing"`

Notice explicit `delete req` and `delete conn` inside `match` branches (avoiding `E0218`) and passing `HTTP_MAX_BODY_BYTES` explicitly to `conn.readRequest(...)`.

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

Expected output:

```text
ping=true echo=true chunked=true not_found=true handled=4
```

---

## Security Boundaries and Pitfalls

| Boundary / Pitfall | Details | Mitigation |
| --- | --- | --- |
| Plaintext HTTP/1.1 only | No TLS / HTTPS | `https://` returns `HttpError::InvalidUrl`; terminate TLS in front via a reverse proxy if needed |
| IPv4 literals only | No DNS resolution | Pass dotted-quad IPv4 in URLs; domain names may still appear in the `Host` header |
| Request smuggling guard | Rejects conflicting `Transfer-Encoding` + `Content-Length` and mismatched duplicate `Content-Length` | Server rejects with `MalformedMessage`; never set both framing headers simultaneously |
| `conn.readRequest(HTTP_MAX_BODY_BYTES)` | Pass the body cap explicitly (default 4 MiB) | Bounds memory consumption against untrusted peers |
| Explicit `delete` avoids `E0218` | Zynx rejects `defer` inside `if`/`while`/`match` branches (`E0218`) | Call `delete req;` / `delete conn;` explicitly at the end of `Ok` branches |
| `str_free` rules | `encodeHttpRequest`, `encodeHttpResponse`, and `decodeChunked` return heap-owned `str` | Call `str_free` when non-empty; `req.body()` / `resp.body()` are borrowed slices released on `delete` |

<details>
<summary>Internals: Message Framing and Anti-Smuggling Flow</summary>

```mermaid
flowchart TD
    R["Read bytes until CRLFCRLF"] --> H["Parse start line & headers (<=16KiB, <=64 fields)"]
    H --> C{"Inspect framing headers"}
    C -->|"Both TE and CL"| E["Reject: MalformedMessage"]
    C -->|"Transfer-Encoding: chunked"| CH["Strict decodeChunked (with maxBytes)"]
    C -->|"Content-Length: N"| CL["Read exactly N bytes (<=maxBodyBytes)"]
    C -->|"Neither"| DF["0 bytes for requests; read to EOF for responses"]
```

Public constants: `HTTP_MAX_HEADER_BYTES` (`16384`), `HTTP_MAX_HEADERS` (`64`), `HTTP_MAX_BODY_BYTES` (`4194304`), `HTTP_DEFAULT_TIMEOUT_MS` (`10000`).

</details>

---

## Graded Exercises

1. **Beginner (Custom Header Echo)**: Add a `GET /ua` route to the capstone returning `req.header("User-Agent")`, and test it with `httpRequest` and custom `HttpHeaders` to confirm case-insensitive lookup.
   <details><summary>Hint</summary>Remember to `delete hdrs;` after `httpRequest` returns.</details>
2. **Intermediate (Strict Chunked Cases)**: Probe `decodeChunked` with missing terminating `0\r\n\r\n`, non-hex size `"Z\r\n"`, and a valid trailer `"0\r\nX-Check: 1\r\n\r\n"`.
   <details><summary>Hint</summary>Valid trailers after the zero chunk are accepted, while bare `\r` and truncated frames return `MalformedMessage`.</details>
3. **Challenge (Concurrent Load Test)**: Keep the port-increment bind loop, accept requests in a loop, spawn multiple `spawn_thread` workers hitting `/ping`, and verify zero socket leaks and exact success counts.
   <details><summary>Hint</summary>Every response, request, and connection pointer must be deleted on its owning path; accumulate counts with `AtomicInt`.</details>

---

## Full API Cheat Sheet

**`HttpError` (11 variants)**: `InvalidUrl(str)`, `MalformedMessage(str)`, `HeaderTooLarge`, `BodyTooLarge`, `UnsupportedEncoding(str)`, `InvalidHeaderNameOrValue`, `ConnectFailed(str)`, `IoFailed(str)`, `Timeout`, `Closed`, `OutOfMemory`.

| Area | API |
| --- | --- |
| **Constants** | `HTTP_MAX_HEADER_BYTES` (`16384`), `HTTP_MAX_HEADERS` (`64`), `HTTP_MAX_BODY_BYTES` (`4194304`), `HTTP_DEFAULT_TIMEOUT_MS` (`10000`) |
| **Codecs** | `parseHttpUrl`, `parseRequestLine`, `parseStatusLine`, `decodeChunked(raw, maxBytes:)`, `encodeHttpRequest`, `encodeHttpResponse`, `httpStatusReason` |
| **Models** | `HttpUrl`, `HttpHeaders` (`set`/`append`/`get`/`has`/`keyAt`/`valueAt`/`count`/`clear`), `HttpRequest`, `HttpResponse` |
| **Client** | `httpRequest`, `httpGet(url, timeoutMs:)`, `httpPost(url, contentType, body, timeoutMs:)` |
| **Server** | `HttpServer` (`bind`/`acceptConn`/`rawFd`/`close`), `HttpConn` (`setRecvTimeout`/`setSendTimeout`/`readRequest`/`writeResponse`/`writeText`/`sendRaw`/`rawFd`/`close`) |

Next step: [`zx-ui` (`0.1.0`)](zx-ui.md)
