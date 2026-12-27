# `zx-http` (`0.1.0`)

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.6.0` (stable)** · Layout: single-file `.zp` · Implicit `std/` deps: `std/mem`, `std/net`, `std/result`

Pure-Zynx **plaintext HTTP/1.1** client, codecs, and single-threaded blocking server built on top of `std/net`.

## 1. Scope and Security Guards (`0.1.0`)

- **Plaintext HTTP/1.1 only**: no TLS / HTTPS (`https://` URLs are rejected).
- **Direct IPv4 only**: no DNS resolution (`http://example.com/` is rejected; the `Host` header may still carry a domain name).
- **Anti-CRLF injection & anti-smuggling guards**:
  - Caps headers at `HTTP_MAX_HEADER_BYTES = 16384` (16 KiB), `HTTP_MAX_HEADERS = 64` fields, default body limit `HTTP_MAX_BODY_BYTES = 4194304` (4 MiB), and default timeout `HTTP_DEFAULT_TIMEOUT_MS = 10000` (10 s);
  - Rejects CR / LF / NUL injection in header names and values;
  - Rejects bare `\r` in request lines, status lines, and headers;
  - Rejects conflicting `Transfer-Encoding` + `Content-Length` headers to prevent request smuggling.

## 2. Importing and Core API

```text
zxpkg import zx-http-0.1.0.zp --dir my_app --sha256 <64-hex-sha256>
```

| Area | API | Notes |
| --- | --- | --- |
| **Errors** | `HttpError` | `InvalidUrl`, `MalformedMessage`, `HeaderTooLarge`, `BodyTooLarge`, `UnsupportedEncoding`, `InvalidHeaderNameOrValue`, `ConnectFailed`, `IoFailed`, `Timeout`, `Closed`, `OutOfMemory` |
| **Codecs** | `parseHttpUrl`, `parseRequestLine`, `parseStatusLine`, `decodeChunked(raw, maxBytes)`, `encodeHttpRequest`, `encodeHttpResponse`, `httpStatusReason` | Validates port range, truncated `chunked` input, and byte caps |
| **Models** | `HttpHeaders` (`set`/`append`/`get`/`has`/`clear`/`count`), `HttpUrl`, `HttpRequest`, `HttpResponse` | Case-insensitive header lookup; free heap-returned objects with `delete` |
| **Client** | `httpRequest(...)`, `httpGet(url, timeoutMs)`, `httpPost(url, contentType, body, timeoutMs)` | Blocking IPv4 direct connections with automatic `chunked` decoding |
| **Single-threaded server** | `HttpServer` (`bind(a, b, c, d, port, backlog)`, `acceptConn(timeoutMs)`, `close`), `HttpConn` (`setRecvTimeout`, `setSendTimeout`, `readRequest(maxBodyBytes)`, `writeResponse`, `writeText`, `sendRaw`, `close`) | Typical read: `conn.readRequest(HTTP_MAX_BODY_BYTES)` |

## 3. Minimal Server & Client Example

```zynx
// no-compile: requires official package zx-http (0.1.0)
import "std/console";
import "std/result";
import "zx-http" as zx_http;

fn runServerOnce(int port) => int {
    HttpServer srv = HttpServer();
    match srv.bind(127, 0, 0, 1, port, backlog: 4) {
        Ok(fd) => {},
        Err(e) => { return 1; },
    }
    match srv.acceptConn(timeoutMs: 5000) {
        Ok(conn) => {
            conn.setRecvTimeout(5000);
            conn.setSendTimeout(5000);
            match conn.readRequest(HTTP_MAX_BODY_BYTES) {
                Ok(req) => {
                    if req.method() == "GET" && req.target() == "/ping" {
                        conn.writeText(200, "pong");
                    } else {
                        conn.writeText(404, "missing");
                    }
                    delete req;
                },
                Err(e) => {},
            }
            delete conn;
        },
        Err(e) => { return 1; },
    }
    return 0;
}

fn fetchPing() => bool {
    return match httpGet("http://127.0.0.1:19400/ping", timeoutMs: 5000) {
        Ok(resp) => {
            bool ok = resp.statusCode() == 200 && resp.body() == "pong";
            delete resp;
            ok
        },
        Err(e) => false,
    };
}
```
