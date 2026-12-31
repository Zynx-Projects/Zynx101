# `zx-http` 基础教程：严格解析、`HttpHeaders` 与分块解码

本篇覆盖 `zx-http`（`0.2.1`）无需真实套接字即可本地验证的核心编解码能力（第 1–3 步）。

## 前置条件

- 已阅读 [`zx-http` 简介与 API 总览](index.md)，完成 `zxpkg import` 或 `zynxc -L <包目录>` 环境准备。
- 熟悉 `Result<T, E>` 与 `match` 匹配（见 [第 9 章：`Option`、`Result` 与 `?`](../../tour/09-option-result-and-try.md)）及基础网络概念（见 [第 21 章：网络与熵源](../../tour/21-networking-and-entropy.md)）。
- **命名参数提示**：在 `zynxc 0.8.0-alpha.1` 中调用带命名参数的顶层自由函数（如 `decodeChunked(..., maxBytes: 4)`）时，须省略 `zx_http::` 前缀。

---

## 第 1 步：严格解析 URL、请求行与状态行

`parseHttpUrl`、`parseRequestLine` 与 `parseStatusLine` 在解析入口即实施安全约束：拒绝 `https://`、拒绝 DNS 域名、拒绝非法端口（`1..65535` 之外）以及拒绝裸 `\r` 控制字符。成功返回的 `*HttpUrl` 拥有内部堆缓冲，使用完必须 `delete`。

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

预计输出：

```text
decoded=Hello, Zynx!
over_limit=true truncated=true
```

---

## 基础常见陷阱

| 陷阱 | 说明 | 应对方式 |
| --- | --- | --- |
| 遗漏 `delete u` / `delete hdrs` | `*HttpUrl` 与 `*HttpHeaders` 在堆上分配内部缓冲 | 在每条返回路径（含提前 `return` 与 `Ok` 分支）显式调用 `delete` |
| `str_free` 释放规则 | `encodeHttpRequest`、`encodeHttpResponse`、`decodeChunked` 返回堆分配 `str` | 使用完调用 `str_free`（空字符串除外） |
| 入口即拒绝 `https://` 与域名 | `parseHttpUrl` 仅接受明文点分十进制 IPv4 URL | 测试用例使用 `http://127.0.0.1:<port>/...` |
| 命名参数带模块前缀 | `zynxc 0.8.0-alpha.1` 对带命名参数的顶层自由函数不支持 `zx_http::` 限定 | 调用 `decodeChunked(..., maxBytes: 4)` 时省略 `zx_http::` 前缀 |

---

## 基础练习

1. **进阶（严格分块测试）**：测试 `decodeChunked` 面对缺失末尾 `0\r\n\r\n`、非十六进制长度 `"Z\r\n"` 与含 Trailer 头 `"0\r\nX-Check: 1\r\n\r\n"` 的行为。
   <details><summary>提示</summary>本包支持零块后的合法 Trailer 行，但遇到裸 `\r` 或截断会返回 `MalformedMessage`。</details>

---

上一步：[简介与 API 总览（`index.md`）](index.md) · 下一步：[进阶实战（`advanced.md`）](advanced.md)
