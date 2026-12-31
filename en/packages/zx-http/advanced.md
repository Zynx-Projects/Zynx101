# `zx-http` Advanced: Client, Loopback Server, and Anti-Smuggling Guards

This page builds on the codecs to demonstrate blocking HTTP/1.1 client calls, a multi-threaded loopback mini REST server, and the framing, anti-smuggling, and lifetime rules behind them.

## Prerequisites

- Completed [`zx-http` Basics](basics.md) (`parseHttpUrl`, `HttpHeaders`, `decodeChunked`, and `str_free` rules).
- Familiarity with `defer` / `delete` lifetime rules (see [Chapter 12: `defer` and RAII](../../tour/12-defer-and-raii.md)) and threads/atomics (see [Chapter 20: Concurrency and Async](../../tour/20-concurrency-and-async.md)).
- For constants and the full API table, see [`zx-http` Overview & API Reference](index.md).

---

## Step 4: Client Helpers and `HttpError` Handling

`httpGet`, `httpPost`, and `httpRequest` perform blocking IPv4 HTTP/1.1 calls with default timeout `HTTP_DEFAULT_TIMEOUT_MS = 10000` (10 s) and decode `Transfer-Encoding: chunked` automatically. This offline example exercises `InvalidUrl` validation across all three entry points and matches all 11 `HttpError` variants.

```zynx
// requires-pkg: zx-http
import "std/io/console";
import "std/core/result";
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
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "std/sync/sync";
import "std/sync/thread";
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
2. **Challenge (Concurrent Load Test)**: Keep the port-increment bind loop, accept requests in a loop, spawn multiple `spawn_thread` workers hitting `/ping`, and verify zero socket leaks and exact success counts.
   <details><summary>Hint</summary>Every response, request, and connection pointer must be deleted on its owning path; accumulate counts with `AtomicInt`.</details>

---

Previous: [Basics Tutorial (`basics.md`)](basics.md) · Overview: [`zx-http` (`index.md`)](index.md) · Next: [`zx-ui` (`0.1.0`)](../zx-ui/index.md)
