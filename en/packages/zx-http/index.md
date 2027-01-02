# `zx-http` (`0.3.0`) Overview & API Reference

> **Package metadata**: Version `0.3.0` · Requires **`Zynx >= 0.7.0 <1.0.0`** · Layout: multi-module `ZXA1` package (9 modules, `exports = ["src/lib.zx"]`) · **Package deps: `zx-core 0.1.0, zx-dns 0.2.0, zx-net 0.1.0, zx-tls 0.1.0, zx-zlib 0.1.0`**

> **What's new in `0.3.0` (`Zynx-Packages V0.1.2`)**: Split into 9 modules (`url`, `headers`, `chunk`, `codec`, `cookie`, `pool`, `client`, `server`, `lib`). While keeping `0.2.1` plaintext APIs compatible, it adds **HTTPS (TLS 1.3 via `zx-tls`)**, automatic `gzip`/`deflate` negotiation and bounded decompression, safe redirects (max 5 hops, stripping `Authorization`/`Cookie` cross-origin, rejecting `https:// -> http://` downgrades), IPv6 literal URLs, RFC 6265 `CookieJar` (`__Host-`/`__Secure-`), Keep-Alive `HttpConnPool`, `HttpRequestBuilder`, `HttpRouter` (`404`/`405`), and `getText`/`getBytes`/`postJson`. Underlying TLS/crypto is a pure-Zynx reference implementation without an independent third-party audit. `basics.md` and `advanced.md` below mainly walk through the `0.2.x` plaintext codec and loopback flows.

---

## Security Boundaries & Limits

| Boundary / Limit | Behavior | Mitigation |
| --- | --- | --- |
| HTTPS is TLS 1.3 only | Provided via `zx-tls 0.1.0`; no TLS 1.2 fallback | Put a proxy in front for TLS 1.2-only peers; crypto stack is unaudited |
| Redirect leak & downgrade guards | Max 5 hops by default; strips `Authorization`/`Cookie` cross-origin; rejects `https:// -> http://` | Tune with `HttpClient.setFollowRedirects` / `setMaxRedirects` |
| Anti-CRLF guards | Rejects bare `\r` and CR / LF / NUL in header names or values | Use `HttpHeaders` `set` / `append` and the strict parsers instead of concatenating unvalidated header lines |
| Request smuggling guards | Rejects conflicting `Transfer-Encoding` + `Content-Length` and mismatched duplicate `Content-Length` | Server rejects with `MalformedMessage`; never set both framing headers simultaneously |
| Resource & decompression caps | Defaults: `16 KiB` / `64` headers, `4 MiB` body, `256 MiB` hard cap, `10 s` timeout | Set `maxBodyBytes` / pass `HTTP_MAX_BODY_BYTES` explicitly to avoid unbounded reads |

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

- `Zynx >= 0.7.0 <1.0.0` toolchain installed (`zynxc` and `std/`).
- Obtain `zx-http-0.3.0.zp` and its transitive dependencies (`zx-core`, `zx-bigint`, `zx-crypto`, `zx-x509`, `zx-dns`, `zx-net`, `zx-tls`, `zx-zlib`).

**Option 1: `zxpkg import`** (verifies SHA-256; recommended for applications):

```text
zxpkg import zx-http-0.3.0.zp --dir my_app --sha256 <64-hex-sha256>
```

**Option 2: `zynxc -L <pkg-dir>`** (recommended for local experiments and testing):

```text
zynxc build main.zx --std-dir <std-dir> -L <dir-containing-zx-http.zp> -o app.exe
```

> **Named-argument note**: In `zynxc 0.7.0`, top-level functions called with named arguments (`decodeChunked(..., maxBytes: 4)`, `httpGet(..., timeoutMs: 5000)`, `srv.acceptConn(timeoutMs: 5000)`) must be called unqualified without `zx_http::`.

For packaging and container details, see [Offline `.zp` Packaging & Usage Guide](../guide.md) and [Official Packages Overview](../index.md).

---

## Full API Overview

| Area | API |
| --- | --- |
| **Constants** | `HTTP_MAX_HEADER_BYTES` (`16384`), `HTTP_MAX_HEADERS` (`64`), `HTTP_MAX_BODY_BYTES` (`4194304`), `HTTP_DEFAULT_TIMEOUT_MS` (`10000`) |
| **Codecs** | `parseHttpUrl`, `parseRequestLine`, `parseStatusLine`, `decodeChunked(raw, maxBytes:)`, `encodeHttpRequest`, `encodeHttpResponse`, `httpStatusReason` |
| **Models** | `HttpUrl`, `HttpHeaders` (`set`/`append`/`get`/`has`/`keyAt`/`valueAt`/`count`/`clear`), `HttpRequest`, `HttpResponse` |
| **Client (`0.3.0` additions)** | `getText`, `getBytes`, `postJson`, `httpRequest`, `httpGet`, `httpPost`, `httpGetText`, `httpGetBytes`, `httpPostJson`, `HttpClient` (`CookieJar` / `HttpConnPool` / `TlsConfig` / auto-decompress / safe redirects), `HttpRequestBuilder` |
| **Server (`0.3.0` additions)** | `HttpServer` (`bind`/`listen`/`listenTls`/`listenTlsFiles`/`localPort`/`acceptConn`/`serveOnce`/`serve`/`close`), `HttpRouter` (`route`/`get`/`post`/`put`/`del`/`dispatch`), `HttpConn` (`adoptTls`/`isTls`/`readRequest`/`writeResponse`/`writeText`/`writeJson`/`writeHtml`/`writeRedirect`/`writeGzip`/`sendRaw`/`close`) |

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
