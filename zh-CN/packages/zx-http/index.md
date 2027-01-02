# `zx-http`（`0.3.0`）简介与 API 总览

> **包元数据**：版本 `0.3.0` · 适用 **`Zynx >= 0.7.0 <1.0.0`** · 形态：多模块 `ZXA1` 包（9 个模块，`exports = ["src/lib.zx"]`） · **官方包依赖：`zx-core 0.1.0, zx-dns 0.2.0, zx-net 0.1.0, zx-tls 0.1.0, zx-zlib 0.1.0`**

> **`0.3.0` 升级亮点（`Zynx-Packages V0.1.2`）**：由单文件拆分为 `url`/`headers`/`chunk`/`codec`/`cookie`/`pool`/`client`/`server`/`lib` 9 个模块，在兼容 `0.2.1` 明文 API 的基础上新增 **HTTPS（TLS 1.3，依赖 `zx-tls`）**、自动 `gzip`/`deflate` 协商解压（带防炸弹上限）、安全重定向（最多 5 跳、跨源剥离 `Authorization`/`Cookie`、拒 `https:// -> http://` 降级）、IPv6 字面量 URL、RFC 6265 `CookieJar`（含 `__Host-`/`__Secure-`）、Keep-Alive `HttpConnPool`、`HttpRequestBuilder`、`HttpRouter`（自动 `404`/`405`）与 `getText`/`getBytes`/`postJson`。底层 TLS/密码学为纯 Zynx 参考实现，尚未经过独立第三方安全审计。下方的 `basics.md` / `advanced.md` 主要覆盖既有的 `0.2.x` 明文编解码与回环示例。

---

## 安全边界与限制

| 边界 / 限制 | 当前行为 | 应对方式 |
| --- | --- | --- |
| HTTPS 仅限 TLS 1.3 | 经 `zx-tls 0.1.0` 提供，无 TLS 1.2 降级 | 遇到仅 TLS 1.2 站点需前置代理；底层密码学未做第三方审计 |
| 防重定向泄漏与降级 | 默认最多 5 跳；跨源剥离 `Authorization`/`Cookie`；拒绝 `https:// -> http://` 降级 | 通过 `HttpClient.setFollowRedirects` / `setMaxRedirects` 调整 |
| 防 CRLF 注入 | 拒绝裸 `\r` 以及头名/头值中的 CR / LF / NUL | 使用 `HttpHeaders` 的 `set` / `append` 与严格解析函数，不要手动拼接未校验头行 |
| 防请求走私守卫 | 拒绝冲突的 `Transfer-Encoding` + `Content-Length` 及重复且不一致的 `Content-Length` | 服务端自动返回 `MalformedMessage`；发送端不要同时设置这两个头 |
| 资源与解压上限 | 默认头区 `16 KiB` / `64` 项、请求体 `4 MiB`、硬上限 `256 MiB`、超时 `10 s` | 显式设置 `maxBodyBytes` / `readRequest(HTTP_MAX_BODY_BYTES)` 防止无界解压或读取 |

---

## 常量与 `HttpError`（11 个变体）

**公开常量**：

| 常量 | 值 | 说明 |
| --- | :---: | --- |
| `HTTP_MAX_HEADER_BYTES` | `16384` | 起始行与头字段总字节上限（16 KiB） |
| `HTTP_MAX_HEADERS` | `64` | 单条报文允许的头字段数量上限 |
| `HTTP_MAX_BODY_BYTES` | `4194304` | 默认最大消息体字节上限（4 MiB） |
| `HTTP_DEFAULT_TIMEOUT_MS` | `10000` | 客户端默认阻塞超时（10 s） |

**`HttpError`（11 个变体）**：`InvalidUrl(str)`、`MalformedMessage(str)`、`HeaderTooLarge`、`BodyTooLarge`、`UnsupportedEncoding(str)`、`InvalidHeaderNameOrValue`、`ConnectFailed(str)`、`IoFailed(str)`、`Timeout`、`Closed`、`OutOfMemory`。

---

## 前置条件与两种导入方式

- 已安装 `Zynx >= 0.7.0 <1.0.0` 工具链（含 `zynxc` 与 `std/`）。
- 已获取 `zx-http-0.3.0.zp` 及传递依赖（`zx-core`、`zx-bigint`、`zx-crypto`、`zx-x509`、`zx-dns`、`zx-net`、`zx-tls`、`zx-zlib`）。

**方式一：`zxpkg import`**（校验 SHA-256，适用于工程项目）：

```text
zxpkg import zx-http-0.3.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
```

**方式二：`zynxc -L <包目录>`**（适用于本地开发与文档验证）：

```text
zynxc build main.zx --std-dir <std目录> -L <包含 zx-http.zp 的目录> -o app.exe
```

> **命名参数调用提示**：当前 `zynxc 0.7.0` 调用带命名参数的函数（如 `decodeChunked(..., maxBytes: 4)`、`httpGet(..., timeoutMs: 5000)`、`srv.acceptConn(timeoutMs: 5000)`）时，顶层自由函数须省略 `zx_http::` 前缀调用。

更多打包与容器规范见 [离线 `.zp` 打包与使用指南](../guide.md) 与 [官方包总览](../index.md)。

---

## 完整 API 总览

| 分类 | API |
| --- | --- |
| **常量** | `HTTP_MAX_HEADER_BYTES` (`16384`)、`HTTP_MAX_HEADERS` (`64`)、`HTTP_MAX_BODY_BYTES` (`4194304`)、`HTTP_DEFAULT_TIMEOUT_MS` (`10000`) |
| **编解码** | `parseHttpUrl`、`parseRequestLine`、`parseStatusLine`、`decodeChunked(raw, maxBytes:)`、`encodeHttpRequest`、`encodeHttpResponse`、`httpStatusReason` |
| **消息模型** | `HttpUrl`、`HttpHeaders`（`set`/`append`/`get`/`has`/`keyAt`/`valueAt`/`count`/`clear`）、`HttpRequest`、`HttpResponse` |
| **客户端（`0.3.0` 扩展）** | `getText`、`getBytes`、`postJson`、`httpRequest`、`httpGet`、`httpPost`、`httpGetText`、`httpGetBytes`、`httpPostJson`、`HttpClient`（`CookieJar`/`HttpConnPool`/`TlsConfig`/自动解压/安全重定向）、`HttpRequestBuilder` |
| **服务端（`0.3.0` 扩展）** | `HttpServer`（`bind`/`listen`/`listenTls`/`listenTlsFiles`/`localPort`/`acceptConn`/`serveOnce`/`serve`/`close`）、`HttpRouter`（`route`/`get`/`post`/`put`/`del`/`dispatch`）、`HttpConn`（`adoptTls`/`isTls`/`readRequest`/`writeResponse`/`writeText`/`writeJson`/`writeHtml`/`writeRedirect`/`writeGzip`/`sendRaw`/`close`） |

---

## 阅读路线图

| 篇章 | 内容 | 适合时机 |
| --- | --- | --- |
| **1. 本页（简介与总览）** | 包元数据、安全边界、常量与 `HttpError`、两种导入方式、完整 API 表 | 首次接触 `zx-http` 或速查签名 |
| **2. [基础教程（`basics.md`）](basics.md)** | 第 1–3 步：`parseHttpUrl` / `parseRequestLine` / `parseStatusLine`、`HttpHeaders` 防 CRLF 与报文编码、`decodeChunked` 与 `maxBytes:`、基础陷阱与分块练习 | 掌握无网络依赖的严格编解码 |
| **3. [进阶实战（`advanced.md`）](advanced.md)** | 第 4 步客户端调用与 `HttpError` 匹配、多线程回环迷你 REST 服务端 + 客户端、安全与生命周期陷阱、分帧与反走私流程图、分级练习 | 构建完整的本地 HTTP/1.1 服务与客户端 |

相关参考：
- 底层套接字与熵源：[第 21 章：网络与熵源](../../tour/21-networking-and-entropy.md)
- 从 `v0.5.0` `std/net/net.zx` 迁出说明：[从 `v0.5.0` 迁移至 `v0.6.0`](../../reference/v05-to-v06-migration.md)
- 返回 [官方包总览](../index.md) · 下一包：[`zx-ui`（`0.1.1`）](../zx-ui/index.md)

下一步：[基础教程（`basics.md`）](basics.md)
