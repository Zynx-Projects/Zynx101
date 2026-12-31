# `zx-http` Basics: Strict Parsing, `HttpHeaders`, and Chunked Decoding

This page covers the offline HTTP/1.1 codec features of `zx-http` (`0.2.1`) that run without opening sockets (Steps 1–3).

## Prerequisites

- Read [`zx-http` Overview & API Reference](index.md) and choose either `zxpkg import` or `zynxc -L <pkg-dir>`.
- Familiarity with `Result<T, E>` and `match` (see [Chapter 9: `Option`, `Result`, and `?`](../../tour/09-option-result-and-try.md)) and basic networking concepts (see [Chapter 21: Networking and Entropy](../../tour/21-networking-and-entropy.md)).
- **Named-argument note**: In `zynxc 0.8.0-alpha.1`, top-level functions called with named arguments (such as `decodeChunked(..., maxBytes: 4)`) must be called unqualified without `zx_http::`.

---

## Step 1: Strict Parsing (`parseHttpUrl`, `parseRequestLine`, `parseStatusLine`)

Parsers enforce protocol boundaries up front: rejecting `https://`, DNS hostnames, out-of-range ports (outside `1..65535`), and bare `\r`. Returned `*HttpUrl` objects own heap buffers and must be released with `delete`.

```zynx
// requires-pkg: zx-http
import "std/io/console";
import "std/core/result";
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
import "std/io/console";
import "std/core/mem";
import "std/core/result";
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
import "std/io/console";
import "std/core/mem";
import "std/core/result";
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

## Basic Pitfalls

| Pitfall | Details | Mitigation |
| --- | --- | --- |
| Missing `delete u` / `delete hdrs` | `*HttpUrl` and `*HttpHeaders` own heap-allocated internal buffers | Call `delete` explicitly on every return path (including early `return` and `Ok` arms) |
| `str_free` rules | `encodeHttpRequest`, `encodeHttpResponse`, and `decodeChunked` return heap-owned `str` | Call `str_free` when non-empty |
| `https://` and hostnames rejected | `parseHttpUrl` accepts only plaintext dotted-quad IPv4 URLs | Use `http://127.0.0.1:<port>/...` in test inputs |
| Qualifying named-argument calls | `zynxc 0.8.0-alpha.1` rejects `zx_http::` on top-level free functions called with named arguments | Drop the `zx_http::` prefix when calling `decodeChunked(..., maxBytes: 4)` |

---

## Basic Exercise

1. **Intermediate (Strict Chunked Cases)**: Probe `decodeChunked` with missing terminating `0\r\n\r\n`, non-hex size `"Z\r\n"`, and a valid trailer `"0\r\nX-Check: 1\r\n\r\n"`.
   <details><summary>Hint</summary>Valid trailers after the zero chunk are accepted, while bare `\r` and truncated frames return `MalformedMessage`.</details>

---

Previous: [Overview & API Reference (`index.md`)](index.md) · Next: [Advanced Guide (`advanced.md`)](advanced.md)
