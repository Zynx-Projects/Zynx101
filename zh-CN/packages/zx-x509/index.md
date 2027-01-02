# `zx-x509`（`0.1.0`）：简介与 API 总览

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.7.0 <1.0.0`** · 形态：多模块 `ZXA1` 包（7 个模块，`exports = ["src/lib.zx"]`） · **官方包依赖：`zx-core 0.1.0, zx-bigint 0.1.0, zx-crypto 0.2.0`**

> **安全声明**：纯 Zynx 参考实现，**尚未经过独立第三方密码学安全审计**。常量时间原语仅表达源码级意图，生产环境请结合威胁模型审慎评估。

严格 ASN.1 DER 与多块 PEM 解码、RSA PKCS#1 v1.5 / PSS（最小 `2048` 位模数）、X.509 v3 证书解析与证书链验证、RFC 6125 主机名/IP SAN 校验，以及跨平台系统根证书 `TrustStore`。返回 [官方包总览](../index.md) · [离线 `.zp` 指南](../guide.md)

## 1. 安装与导入

```text
# 方式 A：zxpkg 安装（按拓扑序导入传递依赖）
zxpkg install zx-core-0.1.0.zp   --project --dir my_app --sha256 <sha256-core>
zxpkg install zx-bigint-0.1.0.zp --project --dir my_app --sha256 <sha256-bigint>
zxpkg install zx-crypto-0.2.0.zp --project --dir my_app --sha256 <sha256-crypto>
zxpkg install zx-x509-0.1.0.zp   --project --dir my_app --sha256 <sha256-x509>

# 方式 B：zynxc -L 直接加载
zynxc build -L libs my_app/src/main.zx -o my_app/app
```

使用 `import "zx-core" as zx_core;` 与 `import "zx-x509" as zx_x509;` 导入。

## 2. 快速示例

```zynx
// no-compile: requires official packages zx-core, zx-bigint, zx-crypto (0.2.0), and zx-x509
import "zx-core" as zx_core;
import "zx-x509" as zx_x509;

TrustStore roots = TrustStore();
roots.loadSystemRoots();
```

## 3. 错误枚举与核心 API

- **模块结构**：`src/asn1.zx`、`src/pem.zx`、`src/rsa.zx`、`src/hostname.zx`、`src/x509.zx`、`src/trust.zx`、`src/lib.zx`。
- **`X509Error`（12 个变体）**：`InvalidDer`、`InvalidPem`、`UnsupportedAlgorithm`、`SignatureInvalid`、`Expired`、`NotYetValid`、`HostnameMismatch`、`NotCa`、`PathLenExceeded`、`UntrustedRoot`、`ChainTooDeep`、`OutOfMemory`（配合 `errorMessage` / `x509ErrorMessage`）。
- **公钥与签名类型**：`X509_KEY_{RSA,EC_P256,EC_P384,ED25519}`；`X509_SIG_RSA_{PKCS1,PSS}_SHA{256,384,512}`、`X509_SIG_ECDSA_SHA{256,384}`、`X509_SIG_ED25519`；`RSA_MIN_MODULUS_BITS = 2048`。

| 分类 | API |
| --- | --- |
| **ASN.1 DER / PEM** | `derReadNext`、`derReadExact`、`derReadBool`、`derReadUnsignedIntSlice`、`derReadSmallInt`、`derOidEq`、`derOidEqHex`、`derSigToRaw`/`rawSigToDer`、`pemDecodeFirst`、`pemDecodeNext`、`decodePemFirst` |
| **RSA** | `rsaVerifyPkcs1v15`、`rsaVerifyPss`/`verifyRsaPss`、`rsaSignPss`/`signRsaPss` |
| **证书与主机名** | `X509Cert`、`parseDer`/`x509ParseDer`、`verifyHostname`/`x509VerifyHostname`、`x509MatchDnsPattern`、`x509MatchIpSan`、`verifySig`/`x509VerifySignatureWithAlg`、`x509VerifyIssuedBy`、`x509CheckValidity` |
| **信任库与链验证** | `TrustStore`（`addDerCert` / `addPemStr` / `addPemFile` / `loadSystemRoots` / `verifyServerChain` / `count` / `rootAt` / `clear`） |
