# `zx-crypto`（0.1.0）：密码学套件

[总览](index.md) | [English](../../en/packages/zx-crypto.md)

`zx-crypto` 由原 `std/crypto.zx` 迁出，是纯 Zynx、零第三方依赖的 Tier 1 跨平台 `.zp` 库包，覆盖 Windows x64、Linux x64（静态 ELF64）与 macOS ARM64。

> **安全声明**：`zx-crypto` 是纯 Zynx v1 参考实现，**尚未经过独立第三方密码学安全审计**。`ctEqual` 与 `secureZero` 表达了常量时间比较与内存清零意图，但未来引入更激进优化的后端时仍需配合显式编译器屏障 / volatile 原语。

## 隐式 `std/` 依赖

- `std/entropy`（CSPRNG 与 OS 硬件熵源已独立保留在标准库）
- `std/mem`、`std/result`、`std/sync`

## 核心特性与公开 API

| 能力域 | 常量 / 类型 / 函数 | 说明 |
| --- | --- | --- |
| 常量 | `SHA256_DIGEST_SIZE` (32)、`SHA256_BLOCK_SIZE` (64)、`SHA512_DIGEST_SIZE` (64)、`SHA512_BLOCK_SIZE` (128)、`CHACHA20_KEY_SIZE` (32)、`CHACHA20_NONCE_SIZE` (12)、`CHACHA20_BLOCK_SIZE` (64)、`POLY1305_TAG_SIZE` (16)、`MAX_CHACHA20_BYTES` | 与 RFC / FIPS 标准对齐的定长常量 |
| 错误类型 | `CryptoError` | 通过 `Result<T, CryptoError>` 显式传播错误 |
| 常量时间与清零 | `ctEqualRaw`/`ctEqual`、`secureZeroRaw`/`secureZero` | 摘要比较与敏感缓冲清零 |
| 编码 | `hexEncode`/`hexDecode`、`base64Encode`/`base64Decode`、`base64UrlEncodeNoPad`/`base64UrlDecodeNoPad` | 严格解码，拒绝非法字符/填充 |
| CSPRNG | `rngBackendName`、`randomBytesRaw`/`randomBytes`/`randomBytesOrPanic`、`randomU64`、`randomHex` | 委托 `std/entropy`（Win `BCryptGenRandom`、Linux `getrandom`、macOS `arc4random_buf`） |
| 哈希（FIPS 180-4） | `Sha256`、`sha256Raw`/`sha256`/`sha256Hex`、`Sha512`、`sha512Raw`/`sha512`/`sha512Hex` | 支持一次性调用与流式 RAII 类 |
| MAC / KDF | `hmacSha256Raw` 等（RFC 2104 / 4231）、HKDF-SHA256（RFC 5869）、PBKDF2-HMAC-SHA256（RFC 8018） | 密钥派生与消息认证 |
| AEAD | ChaCha20-Poly1305（RFC 8439） | 含随机 nonce 辅助接口；**切勿重用 `(key, nonce)`** |

暂不包含：X25519 / Ed25519、AES-256-GCM、BLAKE2b/3、TLS。

## 从 `std/crypto` 迁移

```zynx
// no-compile
// 旧写法（v0.5.0 及以前）：
// import "std/crypto";

// 新写法（v0.6.0-beta.1+ / 预览版）：
import "zx-crypto" as zx_crypto;
import "std/console";

fn main() => int {
    match zx_crypto::sha256Hex("hello") {
        Ok(hex) => {
            println(hex);
            str_free(hex);
        },
        Err(_) => { return 1; },
    }
    return 0;
}
```

- 若仅需要 OS 真随机数与敏感缓冲清零，无需引入 `zx-crypto`，直接 `import "std/entropy";` 即可。
- `*Hex` 返回的 `str` 为堆所有权，使用完毕后须调用 `str_free`。
- 深入原理与随机源分层说明见[第 25 课](../25-crypto-and-rand.md)。
