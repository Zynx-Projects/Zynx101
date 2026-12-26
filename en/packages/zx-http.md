# `zx-http` (0.1.0): HTTP/1.1 Client & Server

[Overview](index.md) | [中文](../../zh-CN/packages/zx-http.md)

`zx-http` is a pure-Zynx, cross-platform plaintext HTTP/1.1 library built on `std/net`, `std/mem`, and `std/result`. It replaces the removed `HttpRequestLine` / `parseHttpRequestLine` helpers from `std/net.zx`.

## Scope & Security Boundaries (`0.1.0`)

- **Plaintext HTTP/1.1 only** (no TLS/HTTPS).
- **Direct IPv4 connections only** (no DNS resolution or IPv6; the `Host` header may carry a domain name).
- Built-in hardening: enforces header/body size limits, rejects `CR`/`LF`/`NUL` header injection, rejects bare `CR`, and rejects conflicting `Transfer-Encoding` + `Content-Length` headers to prevent request smuggling.
- Provides a **single-threaded blocking `HttpServer`**.

## Constants & Key API

| Group | Symbols | Notes |
| --- | --- | --- |
| Constants | `HTTP_MAX_HEADER_BYTES` (16 KiB), `HTTP_MAX_HEADERS` (64), `HTTP_MAX_BODY_BYTES` (4 MiB), `HTTP_DEFAULT_TIMEOUT_MS` (10 s) | Default limits and timeouts |
| Errors & core types | `HttpError`, `HttpUrl`, `HttpHeaders`, `HttpRequest`, `HttpResponse`, `HttpConn`, `HttpServer` | Reported via `Result<T, HttpError>` |
| Codec | `httpStatusReason`, `parseHttpUrl`, `parseRequestLine`, `parseStatusLine`, `decodeChunked`, `encodeHttpRequest`, `encodeHttpResponse` | Includes `chunked` decoding |
| Client | `httpRequest`, `httpGet`, `httpPost` | Blocking IPv4 HTTP/1.1 client calls |

> **Explicit argument note**: pass `HTTP_MAX_BODY_BYTES` explicitly to `conn.readRequest(HTTP_MAX_BODY_BYTES)`, and call `delete` explicitly inside `if`/`while`/`match` branches (branch-local `defer` triggers `E0218`).

## Example: Parsing a Request Line

```zynx
// no-compile
import "zx-http" as zx_http;
import "std/console";

fn main() => int {
    match zx_http::parseRequestLine("GET /health HTTP/1.1") {
        Ok(parts) => {
            m, target, ver = parts;
            printf("%s %s %s\n", m, target, ver);
        },
        Err(_) => { return 1; },
    }
    return 0;
}
```

- See [Chapter 22](../22-networking-with-std-net.md) for underlying TCP/UDP socket programming.
