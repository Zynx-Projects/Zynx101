# `zx-http`（`0.1.0`）

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.6.0`（正式版）** · 形态：单文件 `.zp` · 隐式 `std/` 依赖：`std/mem`、`std/net`、`std/result`

构建于 `std/net` 之上的纯 Zynx **明文 HTTP/1.1** 客户端、编解码器与单线程阻塞服务端库。

## 1. 安全边界与限制（`0.1.0`）

- **仅明文 HTTP/1.1**：不含 TLS / HTTPS（传入 `https://` 直接返回 `Err`）。
- **仅 IPv4 字面量直连**：不含 DNS 解析（传入 `http://example.com/` 会拒绝；但 `Host` 请求头可填域名）。
- **反 CRLF 注入与反请求走私守卫**：
  - 限制头部最大 `HTTP_MAX_HEADER_BYTES = 16384`（16 KiB）、最多 `HTTP_MAX_HEADERS = 64` 个头部字段、默认请求/响应体最大 `HTTP_MAX_BODY_BYTES = 4194304`（4 MiB）、默认超时 `HTTP_DEFAULT_TIMEOUT_MS = 10000`（10 s）；
  - 拒绝请求头名/值中的 CR / LF / NUL 注入；
  - 拒绝请求行、状态行与头部中的裸 `\r`；
  - 拒绝冲突的 `Transfer-Encoding` + `Content-Length` 组合，防止请求走私。

## 2. 导入与核心 API

```text
zxpkg import zx-http-0.1.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
```

| 分类 | API | 说明 |
| --- | --- | --- |
| **错误类型** | `HttpError` | `InvalidUrl`、`MalformedMessage`、`HeaderTooLarge`、`BodyTooLarge`、`UnsupportedEncoding`、`InvalidHeaderNameOrValue`、`ConnectFailed`、`IoFailed`、`Timeout`、`Closed`、`OutOfMemory` |
| **编解码** | `parseHttpUrl`、`parseRequestLine`、`parseStatusLine`、`decodeChunked(raw, maxBytes)`、`encodeHttpRequest`、`encodeHttpResponse`、`httpStatusReason` | 严格校验端口范围、`chunked` 截断与大小上限 |
| **消息模型** | `HttpHeaders`（`set`/`append`/`get`/`has`/`clear`/`count`）、`HttpUrl`、`HttpRequest`、`HttpResponse` | `HttpHeaders` 大小写不敏感查找；堆对象用 `delete` 释放 |
| **客户端** | `httpRequest(...)`、`httpGet(url, timeoutMs)`、`httpPost(url, contentType, body, timeoutMs)` | 阻塞式 IPv4 直连，自动处理 `chunked` 解码 |
| **单线程服务端** | `HttpServer`（`bind(a, b, c, d, port, backlog)`、`acceptConn(timeoutMs)`、`close`）、`HttpConn`（`setRecvTimeout`、`setSendTimeout`、`readRequest(maxBodyBytes)`、`writeResponse`、`writeText`、`sendRaw`、`close`） | 典型调用：`conn.readRequest(HTTP_MAX_BODY_BYTES)` |

## 3. 最小服务端与客户端示例

```zynx
// no-compile: 需要官方包 zx-http (0.1.0)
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
