# `zx-crypto`（`0.2.0`）：简介与 API 总览

> **包元数据**：版本 `0.2.0` · 适用 **`Zynx >= 0.7.0 <1.0.0`** · 形态：多模块 `ZXA1` 包（`exports = ["src/lib.zx"]`） · **官方包依赖：`zx-core 0.1.0`** · 隐式 `std/` 依赖：`std/math/entropy`、`std/core/mem`、`std/core/result`、`std/sync/sync` · Tier 1（Windows x64 / Linux x64 静态 ELF64 / macOS ARM64）

> **安全声明**：`zx-crypto` `0.2.0` 为纯 Zynx、零外部依赖的参考实现，**尚未经过独立第三方密码学安全审计**。`ctEqual` 与 `secureZero` 表达常量时间比较与敏感内存清零意图；当前 Zynx 无激进死存储消除优化器，未来更强优化后端将需要显式编译器屏障或 volatile 写入原语。

> **`0.2.0` 新增（`Zynx-Packages V0.1.2`）**：新增 `src/sha384.zx`（SHA-384 / HMAC-SHA384 / HKDF-SHA384）、`src/aes_gcm.zx`（无查表 AES-128/256-GCM）、`src/curve25519.zx`（X25519 / Ed25519）、`src/ec_field.zx` + `src/p256.zx` + `src/p384.zx`（NIST P-256 / P-384）；同时修复了 Argon2i/id 初始地址块实现与边界检查。下方的 `basics.md` / `advanced.md` 主要演示 `0.1.x` 既有的哈希、编解码、HMAC、PBKDF2/HKDF 与 ChaCha20-Poly1305。

本页提供 `zx-crypto` 的环境要求、导入方式、错误枚举、公开常量、完整 API 速查与标准映射；可运行的 `// requires-pkg: zx-crypto` 教程按由浅入深分为两篇。返回 [包目录](../index.md) · [包管理与发布指南](../guide.md)。

---

## 阅读路线

| 篇章 | 覆盖内容 | 适合读者 |
| --- | --- | --- |
| **本页（简介与 API 总览）** | 元数据、安全声明、两种导入方式、`CryptoError`、公开常量、完整 API 表与 RFC/FIPS 映射 | 初次接入或查阅签名 / 错误变体 |
| [基础教程（`basics.md`）](basics.md) | 第 1–3 步：SHA-256 / SHA-512 一次性与流式 RAII 哈希、严格 Hex/Base64/Base64URL 编解码、RFC 4231 HMAC-SHA256 与 `ctEqual`、入门常见陷阱、入门练习与速查表 | 刚接触 `zx-crypto` 的开发者 |
| [进阶实战（`advanced.md`）](advanced.md) | 第 4–5 步与综合实战：`PBKDF2` → `HKDF` 域分离、ChaCha20-Poly1305 AEAD 密封 / 解封与原地清零、口令信封加密端到端往返、完整安全边界表与进阶 / 挑战练习 | 需要密钥派生、AEAD 与协议封装的开发者 |

---

## 前置条件与两种导入方式

- 已安装 `Zynx >= 0.7.0 <1.0.0` 工具链（含 `zynxc` 与 `std/`）。
- 已获取 `zx-crypto-0.2.0.zp`（或本地包目录中的 `zx-crypto.zp`）。

**方式一：通过 `zxpkg import` 引入项目**（推荐用于业务工程，校验 SHA-256）：

```text
zxpkg import zx-crypto-0.2.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
```

**方式二：通过 `zynxc -L <包目录>` 直接构建**（推荐用于本地实验与教学验证）：

```text
zynxc build main.zx --std-dir <std目录> -L <包含 zx-crypto.zp 的目录> -o app.exe
```

代码中使用 `import "zx-crypto" as zx_crypto;` 引入。后续两篇教程中的每个代码块都带有 `// requires-pkg: zx-crypto`，可直接由编译与运行脚本验证。从 `v0.5.0` 迁出的映射关系见 [从 `v0.5.0` 迁移至 `v0.6.0`](../../reference/v05-to-v06-migration.md)。

---

## 错误类型与公开常量

**`CryptoError`（10 个变体）**：`InvalidInput`、`InvalidKeyLength`、`InvalidNonceLength`、`InvalidEncoding`、`BufferTooSmall`、`AlreadyFinalized`、`AuthFailed`、`RngUnavailable`、`RngFailed`、`OutOfMemory`。

| 常量 | 数值 | 说明 |
| --- | --- | --- |
| `SHA256_DIGEST_SIZE` | `32` | SHA-256 摘要长度（字节） |
| `SHA256_BLOCK_SIZE` | `64` | SHA-256 分组长度（字节） |
| `SHA512_DIGEST_SIZE` | `64` | SHA-512 摘要长度（字节） |
| `SHA512_BLOCK_SIZE` | `128` | SHA-512 分组长度（字节） |
| `CHACHA20_KEY_SIZE` | `32` | ChaCha20 密钥长度（字节） |
| `CHACHA20_NONCE_SIZE` | `12` | ChaCha20-Poly1305 Nonce 长度（字节） |
| `CHACHA20_BLOCK_SIZE` | `64` | ChaCha20 密钥流分组长度（字节） |
| `POLY1305_TAG_SIZE` | `16` | Poly1305 认证标签长度（字节） |
| `MAX_CHACHA20_BYTES` | `274877906816` | 单次 ChaCha20 调用上限（防 32 位计数器回绕） |

---

## 完整 API 总览

| 分类 | 函数 / 类 |
| --- | --- |
| **安全辅助** | `ctEqual`、`ctEqualRaw`、`secureZero`、`secureZeroRaw` |
| **严格编解码** | `hexEncode`、`hexDecode`、`base64Encode`、`base64Decode`、`base64UrlEncodeNoPad`、`base64UrlDecodeNoPad` |
| **OS CSPRNG** | `rngBackendName`、`randomBytes`、`randomBytesRaw`、`randomBytesOrPanic`、`randomU64`、`randomHex` |
| **哈希** | `Sha256`、`Sha512`（`update`/`updateRaw`/`updateStr`/`finalizeInto`/`finalizeIntoRaw`/`reset`）、`sha256`/`sha256Raw`/`sha256Hex`、`sha512`/`sha512Raw`/`sha512Hex` |
| **MAC / KDF** | `hmacSha256`/`hmacSha256Raw`/`hmacSha256Hex`、`hmacSha512`/`hmacSha512Raw`/`hmacSha512Hex`、`hkdfSha256Extract`/`hkdfSha256ExtractRaw`、`hkdfSha256Expand`/`hkdfSha256ExpandRaw`、`hkdfSha256`、`pbkdf2HmacSha256`/`pbkdf2HmacSha256Raw` |
| **AEAD** | `chacha20BlockRaw`、`chacha20Xor`/`chacha20XorRaw`、`poly1305Raw`、`chacha20Poly1305Seal`/`chacha20Poly1305SealRaw`、`chacha20Poly1305SealRandomNonce`、`chacha20Poly1305Open`/`chacha20Poly1305OpenRaw`、`aesGcmSealRaw`、`aesGcmOpenRaw`（`0.2.0`） |
| **SHA-384 & BLAKE2b / Argon2** | `sha384Raw`、`hmacSha384Raw`、`hkdfSha384ExtractRaw`、`hkdfSha384ExpandRaw`（`0.2.0`）；`Blake2b` / `blake2b*`、`argon2Hash*` / `argon2idHash` / `argon2idEncodePhc` / `argon2VerifyPhc*` |
| **非对称 / 椭圆曲线（`0.2.0`）** | `x25519`、`x25519Base`、`ed25519PublicKey`、`ed25519Sign`、`ed25519Verify`、`p256PublicFromPriv`、`p256Ecdh`、`p256Sign`、`p256Verify`、`p384PublicFromPriv`、`p384Ecdh`、`p384Sign`、`p384Verify` |

<details>
<summary>内部实现与标准映射（RFC / FIPS 与常量）</summary>

| 组件 | 对齐标准 | 实现要点 |
| --- | --- | --- |
| `Sha256` / `Sha512` | FIPS 180-4 | 线程安全惰性初始化常量表；SHA-512 维护 128 位位计数与 64 位逻辑右移 |
| `hmacSha256` / `hmacSha512` | RFC 2104 / RFC 4231 | 密钥超块长时先哈希，结束前清零 `kblk`/`ipad`/`opad`/`innerDig` |
| `hkdfSha256` | RFC 5869 | 空盐自动替换为 32 字节全零盐；`Expand` 上限 `255 * 32 = 8160` 字节 |
| `pbkdf2HmacSha256` | RFC 8018 §5.2 | 每块结束清零中间缓冲 `sblk`/`uBuf`/`tBuf`/`nextBuf` |
| `ChaCha20-Poly1305` | RFC 8439 | Radix-26 Poly1305 实现（无需 128 位乘法，单次乘积 `< 2^58`） |

公开常量：`SHA256_DIGEST_SIZE` (`32`)、`SHA256_BLOCK_SIZE` (`64`)、`SHA512_DIGEST_SIZE` (`64`)、`SHA512_BLOCK_SIZE` (`128`)、`CHACHA20_KEY_SIZE` (`32`)、`CHACHA20_NONCE_SIZE` (`12`)、`CHACHA20_BLOCK_SIZE` (`64`)、`POLY1305_TAG_SIZE` (`16`)、`MAX_CHACHA20_BYTES` (`274877906816`)。

</details>

---

下一步：[基础教程：哈希、严格编解码与 HMAC（`basics.md`）](basics.md) · 也可直接跳至 [进阶实战：KDF、AEAD 与口令信封加密（`advanced.md`）](advanced.md)
