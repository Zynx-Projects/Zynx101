# `zx-http` (`0.2.1`) Overview & API Reference

> **Package metadata**: Version `0.2.1` · Requires **`Zynx >= 0.6.0`** (verified on `v0.8.0-alpha.1`) · Layout: single-file `.zp` · **Package deps: `zx-core 0.1.0, zx-dns 0.1.0`** · Implicit `std/` deps: `std/core/mem`, `std/net/net`, `std/core/result`

Pure-Zynx **plaintext HTTP/1.1** client, strict codecs, and single-threaded blocking server built on `std/net/net`. It intentionally omits TLS/HTTPS and DNS resolution, focusing on strict IPv4 HTTP/1.1 framing and safety guards.

---

## Security Boundaries & Limits

| Boundary / Limit | Behavior | Mitigation |
| --- | --- | --- |
| Plaintext HTTP/1.1 only | No TLS / HTTPS | `https://` returns `HttpError::InvalidUrl`; terminate TLS in front via a reverse proxy if needed |
| IPv4 literals only | No DNS resolution | Pass dotted-quad IPv4 in URLs; domain names may still appear in the `Host` header |
| Anti-CRLF guards | Rejects bare `\r` and CR / LF / NUL in header names or values | Use `HttpHeaders` `set` / `append` and the strict parsers instead of concatenating unvalidated header lines |
| Request smuggling guards | Rejects conflicting `Transfer-Encoding` + `Content-Length` and mismatched duplicate `Content-Length` | Server rejects with `MalformedMessage`; never set both framing headers simultaneously |
| Resource & timeout caps | Defaults: `16 KiB` / `64` header fields, `4 MiB` body, `10 s` timeout | Pass `HTTP_MAX_BODY_BYTES` explicitly to `conn.readRequest(...)` to avoid unbounded reads |

---

## Constants & `HttpError` (11 Variants)

**Public constants**:

| Constant | Value | Description |
| --- | :---: | --- |
| `HTTP_MAX_HEADER_BYTES` | `16384` | Max combined start-line and header bytes (16 KiB) |
| `HTTP_MAX_HEADERS` | `64` | Max number of header fields per message |
| `HTTP_MAX_BODY_BYTES` | `4194304` | Default max message body bytes (4 MiB) |
| `HTTP_DEFAULT_TIMEOUT_MS` | `10000` | Default blocking client timeout (10 s) |

**`HttpError` (11 variants)**: `InvalidUrl(str)`, `MalformedMessage(str)`, `HeaderTooLarge`, `BodyTooLarge`, `UnsupportedEncoding(str)`, `InvalidHeaderNameOrValue`, `ConnectFailed(str)`, `IoFailed(str)`, `Timeout`, `Closed`, `OutOfMemory`.

---

## Prerequisites and Two Import Paths

- `Zynx >= 0.6.0` toolchain installed (`zynxc` and `std/`).
- `zx-http-0.2.1.zp` (or local `zx-http.zp` inside your package directory).

**Option 1: `zxpkg import`** (verifies SHA-256; recommended for applications):

```text
zxpkg import zx-http-0.2.1.zp --dir my_app --sha256 <64-hex-sha256>
```

**Option 2: `zynxc -L <pkg-dir>`** (recommended for local experiments and testing):

```text
zynxc build main.zx --std-dir <std-dir> -L <dir-containing-zx-http.zp> -o app.exe
```

> **Named-argument note**: In `zynxc 0.8.0-alpha.1`, top-level functions called with named arguments (`decodeChunked(..., maxBytes: 4)`, `httpGet(..., timeoutMs: 5000)`, `srv.acceptConn(timeoutMs: 5000)`) must be called unqualified without `zx_http::`.

For packaging and container details, see [Offline `.zp` Packaging & Usage Guide](../guide.md) and [Official Packages Overview](../index.md).

---

## Full API Overview

| Area | API |
| --- | --- |
| **Constants** | `HTTP_MAX_HEADER_BYTES` (`16384`), `HTTP_MAX_HEADERS` (`64`), `HTTP_MAX_BODY_BYTES` (`4194304`), `HTTP_DEFAULT_TIMEOUT_MS` (`10000`) |
| **Codecs** | `parseHttpUrl`, `parseRequestLine`, `parseStatusLine`, `decodeChunked(raw, maxBytes:)`, `encodeHttpRequest`, `encodeHttpResponse`, `httpStatusReason` |
| **Models** | `HttpUrl`, `HttpHeaders` (`set`/`append`/`get`/`has`/`keyAt`/`valueAt`/`count`/`clear`), `HttpRequest`, `HttpResponse` |
| **Client** | `httpRequest`, `httpGet(url, timeoutMs:)`, `httpPost(url, contentType, body, timeoutMs:)` |
| **Server** | `HttpServer` (`bind`/`acceptConn`/`rawFd`/`close`), `HttpConn` (`setRecvTimeout`/`setSendTimeout`/`readRequest`/`writeResponse`/`writeText`/`sendRaw`/`rawFd`/`close`) |

---

## Reading Roadmap

| Page | Topics | Best For |
| --- | --- | --- |
| **1. This page (Overview)** | Metadata, security boundaries, constants & `HttpError`, both import paths, full API table | First look at `zx-http` or quick signature lookup |
| **2. [Basics Tutorial (`basics.md`)](basics.md)** | Steps 1–3: `parseHttpUrl` / `parseRequestLine` / `parseStatusLine`, `HttpHeaders` anti-CRLF & wire encoding, `decodeChunked` & `maxBytes:`, basic pitfalls, chunked exercise | Learning offline strict codecs |
| **3. [Advanced Guide (`advanced.md`)](advanced.md)** | Step 4 client helpers & `HttpError`, multi-threaded loopback mini REST server + client, security/lifetime pitfalls, framing & anti-smuggling diagram, graded exercises | Building a complete local HTTP/1.1 client/server |

Related references:
- Underlying sockets and entropy: [Chapter 21: Networking and Entropy](../../tour/21-networking-and-entropy.md)
- Extraction notes from `v0.5.0` `std/net/net.zx`: [Migrating from `v0.5.0` to `v0.6.0`](../../reference/v05-to-v06-migration.md)
- Back to [Official Packages Overview](../index.md) · Next package: [`zx-ui` (`0.1.1`)](../zx-ui/index.md)

Next step: [Basics Tutorial (`basics.md`)](basics.md)
