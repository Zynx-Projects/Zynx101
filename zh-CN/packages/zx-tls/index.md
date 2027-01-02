# `zx-tls`（`0.1.0`）：简介与 API 总览

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.7.0 <1.0.0`** · 形态：多模块 `ZXA1` 包（6 个模块，`exports = ["src/lib.zx"]`） · **官方包依赖：`zx-core 0.1.0, zx-crypto 0.2.0, zx-x509 0.1.0, zx-net 0.1.0`**

> **安全声明**：纯 Zynx TLS 1.3 参考实现，**尚未经过独立第三方密码学安全审计**。常量时间原语仅表达源码级意图。

严格仅支持 **TLS 1.3（`0x0304`，RFC 8446）** 的客户端与最小服务端库，不做 TLS 1.2 降级；支持三大密码套件、`x25519`/`secp256r1`/`secp384r1`（含 `HelloRetryRequest`）、`ed25519`/ECDSA P-256/P-384/RSA-PSS、`KeyUpdate` 与 `close_notify`。返回 [官方包总览](../index.md) · [离线 `.zp` 指南](../guide.md)

## 1. 安装与导入

```text
# 方式 A：zxpkg 安装（同时需传递依赖 zx-bigint、zx-dns）
zxpkg install zx-core-0.1.0.zp   --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-bigint-0.1.0.zp --project --dir my_app --sha256 <sha256-bigint>
zxpkg install zx-crypto-0.2.0.zp --project --dir my_app --sha256 <sha256-crypto>
zxpkg install zx-x509-0.1.0.zp   --project --dir my_app --sha256 <sha256-x509>
zxpkg install zx-dns-0.2.0.zp    --project --dir my_app --sha256 <sha256-dns>
zxpkg install zx-net-0.1.0.zp    --project --dir my_app --sha256 <sha256-net>
zxpkg install zx-tls-0.1.0.zp    --project --dir my_app --sha256 <sha256-tls>

# 方式 B：zynxc -L 直接加载
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

使用 `import "zx-core" as zx_core;` 与 `import "zx-tls" as zx_tls;` 导入。

## 2. 快速示例

```zynx
// no-compile: requires zx-core, zx-bigint, zx-crypto (0.2.0), zx-x509, zx-dns (0.2.0), zx-net, and zx-tls
import "zx-core" as zx_core;
import "zx-tls" as zx_tls;

TlsConfig cfg = TlsConfig();
TlsStream tls = TlsStream();
tls.connect("example.com:443", &cfg);
tls.sendAll("GET / HTTP/1.1\r\nHost: example.com\r\nConnection: close\r\n\r\n");
ByteBuf body = ByteBuf();
tls.readAll(&body, 1048576);
```

服务端使用 `TlsServerConfig.loadCertAndKeyPem`（或 `loadCertAndKeyFiles`）配合 `tls.accept(&netStream, &srvCfg)`。

## 3. 密码套件、错误枚举与核心 API

- **模块结构**：`src/keyschedule.zx`、`src/record.zx`、`src/handshake_client.zx`、`src/handshake_server.zx`、`src/stream.zx`、`src/lib.zx`。
- **密码套件**：`TLS_AES_128_GCM_SHA256`、`TLS_AES_256_GCM_SHA384`、`TLS_CHACHA20_POLY1305_SHA256`。
- **密钥交换组**：`TLS_GROUP_X25519`、`TLS_GROUP_SECP256R1`、`TLS_GROUP_SECP384R1`。
- **签名算法**：`TLS_SIG_ED25519`、`TLS_SIG_ECDSA_SECP256R1_SHA256`、`TLS_SIG_ECDSA_SECP384R1_SHA384`、`TLS_SIG_RSA_PSS_RSAE_SHA{256,384,512}`。
- **`TlsError`（19 个变体）**：`InvalidInput`、`IoFailed`、`Timeout`、`Closed`、`UnexpectedEof`、`RecordTooLarge`、`ProtocolError`、`DowngradeDetected`、`UnsupportedCipher`、`UnsupportedGroup`、`UnsupportedSignature`、`BadCertificate`、`CertificateVerifyFailed`、`FinishedMismatch`、`DecryptFailed`、`KeyExhausted`、`AlertReceived(int)`、`InvalidPrivateKey`、`OutOfMemory`（配合 `tlsErrorMsg` / `tlsErrorMessage`）。

| 分类 | API |
| --- | --- |
| **客户端配置** | `TlsConfig`（`loadSystemRoots` / `addCaPemStr` / `addCaPemFile` / `addCaDer` / `setServerName` / `addAlpn` / `setTimeoutMs` / `setPreferredGroup` / `setInsecureSkipVerify`） |
| **服务端配置** | `TlsServerConfig`（`loadCertAndKeyPem` / `loadCertAndKeyFiles` / `addAlpn` / `setPreferredCipher` / `setForceHrrGroup` / `setTimeoutMs`） |
| **连接与流** | `tlsConnect`、`tlsAccept`、`TlsStream`（`connect` / `wrapClient` / `accept` / `wrapServer` / `negotiatedCipher` / `negotiatedCipherName` / `negotiatedAlpn` / `sendAll` / `sendAllRaw` / `recvSomeRaw` / `recvExact` / `readLine` / `readAll` / `sendKeyUpdate` / `close`） |
