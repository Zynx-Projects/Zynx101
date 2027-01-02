# `zx-tls` (`0.1.0`): Overview & API Reference

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.7.0 <1.0.0`** · Layout: multi-module `ZXA1` package (6 modules, `exports = ["src/lib.zx"]`) · **Package deps: `zx-core 0.1.0, zx-crypto 0.2.0, zx-x509 0.1.0, zx-net 0.1.0`**

> **Security notice**: Pure-Zynx TLS 1.3 reference implementation; **NOT independently audited by a third-party cryptographer**. Constant-time primitives express source-level intent only.

Strict **TLS 1.3-only (`0x0304`, RFC 8446)** client and minimal server library with no TLS 1.2 fallback. Supports all three mandatory/common suites, `x25519`/`secp256r1`/`secp384r1` (including `HelloRetryRequest`), `ed25519`/ECDSA P-256/P-384/RSA-PSS, `KeyUpdate`, and `close_notify`. Back to [Official Packages Overview](../index.md) · [Offline `.zp` Guide](../guide.md)

## 1. Install & Import

```text
# Option A: zxpkg install (including transitive zx-bigint and zx-dns)
zxpkg install zx-core-0.1.0.zp   --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-bigint-0.1.0.zp --project --dir my_app --sha256 <sha256-bigint>
zxpkg install zx-crypto-0.2.0.zp --project --dir my_app --sha256 <sha256-crypto>
zxpkg install zx-x509-0.1.0.zp   --project --dir my_app --sha256 <sha256-x509>
zxpkg install zx-dns-0.2.0.zp    --project --dir my_app --sha256 <sha256-dns>
zxpkg install zx-net-0.1.0.zp    --project --dir my_app --sha256 <sha256-net>
zxpkg install zx-tls-0.1.0.zp    --project --dir my_app --sha256 <sha256-tls>

# Option B: zynxc -L direct load
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

Import with `import "zx-core" as zx_core;` and `import "zx-tls" as zx_tls;`.

## 2. Quickstart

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

For servers, use `TlsServerConfig.loadCertAndKeyPem` (or `loadCertAndKeyFiles`) with `tls.accept(&netStream, &srvCfg)`.

## 3. Suites, Errors & Core API

- **Modules**: `src/keyschedule.zx`, `src/record.zx`, `src/handshake_client.zx`, `src/handshake_server.zx`, `src/stream.zx`, `src/lib.zx`.
- **Cipher suites**: `TLS_AES_128_GCM_SHA256`, `TLS_AES_256_GCM_SHA384`, `TLS_CHACHA20_POLY1305_SHA256`.
- **Groups**: `TLS_GROUP_X25519`, `TLS_GROUP_SECP256R1`, `TLS_GROUP_SECP384R1`.
- **Signature schemes**: `TLS_SIG_ED25519`, `TLS_SIG_ECDSA_SECP256R1_SHA256`, `TLS_SIG_ECDSA_SECP384R1_SHA384`, `TLS_SIG_RSA_PSS_RSAE_SHA{256,384,512}`.
- **`TlsError` (19 variants)**: `InvalidInput`, `IoFailed`, `Timeout`, `Closed`, `UnexpectedEof`, `RecordTooLarge`, `ProtocolError`, `DowngradeDetected`, `UnsupportedCipher`, `UnsupportedGroup`, `UnsupportedSignature`, `BadCertificate`, `CertificateVerifyFailed`, `FinishedMismatch`, `DecryptFailed`, `KeyExhausted`, `AlertReceived(int)`, `InvalidPrivateKey`, `OutOfMemory` (with `tlsErrorMsg` / `tlsErrorMessage`).

| Area | API |
| --- | --- |
| **Client config** | `TlsConfig` (`loadSystemRoots` / `addCaPemStr` / `addCaPemFile` / `addCaDer` / `setServerName` / `addAlpn` / `setTimeoutMs` / `setPreferredGroup` / `setInsecureSkipVerify`) |
| **Server config** | `TlsServerConfig` (`loadCertAndKeyPem` / `loadCertAndKeyFiles` / `addAlpn` / `setPreferredCipher` / `setForceHrrGroup` / `setTimeoutMs`) |
| **Connections & streams** | `tlsConnect`, `tlsAccept`, `TlsStream` (`connect` / `wrapClient` / `accept` / `wrapServer` / `negotiatedCipher` / `negotiatedCipherName` / `negotiatedAlpn` / `sendAll` / `sendAllRaw` / `recvSomeRaw` / `recvExact` / `readLine` / `readAll` / `sendKeyUpdate` / `close`) |
