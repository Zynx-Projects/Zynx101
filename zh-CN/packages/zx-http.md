# `zx-http`（0.1.0）：HTTP/1.1 客户端与服务端

[总览](index.md) | [English](../../en/packages/zx-http.md)

`zx-http` 是基于 `std/net`、`std/mem` 与 `std/result` 构建的跨平台纯 Zynx 明文 HTTP/1.1 库包，替代了已从 `std/net.zx` 移除的 `HttpRequestLine` / `parseHttpRequestLine`。

## 范围与安全边界（`0.1.0`）

- 仅支持**明文 HTTP/1.1**（不含 TLS/HTTPS）。
- 仅支持 **IPv4 直连**（不含 DNS 解析与 IPv6；`Host` 请求头允许填写域名）。
- 内置安全校验：限制头部与请求体大小，拒绝头字段中的 `CR`/`LF`/`NUL` 注入，拒绝裸 `CR` 以及同时出现冲突的 `Transfer-Encoding` + `Content-Length`（防请求走私）。
- 服务端为**单线程阻塞式 `HttpServer`**。

## 常量与主要 API

| 分类 | 符号 | 说明 |
| --- | --- | --- |
| 常量 | `HTTP_MAX_HEADER_BYTES` (16 KiB)、`HTTP_MAX_HEADERS` (64)、`HTTP_MAX_BODY_BYTES` (4 MiB)、`HTTP_DEFAULT_TIMEOUT_MS` (10 s) | 默认限额与超时 |
| 错误与核心类型 | `HttpError`、`HttpUrl`、`HttpHeaders`、`HttpRequest`、`HttpResponse`、`HttpConn`、`HttpServer` | 均通过 `Result<T, HttpError>` 返回解析与网络错误 |
| 解析与编码 | `httpStatusReason`、`parseHttpUrl`、`parseRequestLine`、`parseStatusLine`、`decodeChunked`、`encodeHttpRequest`、`encodeHttpResponse` | 支持 `chunked` 传输解码 |
| 客户端 | `httpRequest`、`httpGet`、`httpPost` | 阻塞式 IPv4 HTTP/1.1 请求 |

> **显式传参提示**：调用 `conn.readRequest(HTTP_MAX_BODY_BYTES)` 时请显式传入最大字节数上限；在 `if`/`while`/`match` 分支内请显式 `delete` 句柄（避免触发 `E0218` 分支内 `defer` 限制）。

## 示例：解析请求行与构造响应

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

- 底层 TCP/UDP  socket 编程见[第 22 课](../22-networking-with-std-net.md)。
