# `zx-crypto`（`0.1.0`）

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.6.0`（正式版）** · 形态：单文件 `.zp` · 隐式 `std/` 依赖：`std/entropy`、`std/mem`、`std/result`、`std/sync`

纯 Zynx、零外部依赖的 Tier 1 密码学参考套件，覆盖 Windows x64、Linux x64（静态 ELF64）与 macOS ARM64。

> **安全声明**：`zx-crypto` `0.1.0` 为纯 Zynx 参考实现，**尚未经过独立第三方密码学安全审计**。`ctEqual` 与 `secureZero` 表达常量时间比较与清零意图；当前 Zynx 无激进死存储消除优化器，未来更强优化后端将需要显式编译器屏障 / volatile 写入原语。

## 1. 导入方式

```text
zxpkg import zx-crypto-0.1.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
```

```zynx
// no-compile: 需先通过 `zxpkg import` 或 `zynxc -L` 引入 zx-crypto
import "zx-crypto" as zx_crypto;
```

从 `v0.5.0` 的旧标准库路径迁移的完整对照与替换说明，请见 [从 `v0.5.0` 迁移至 `v0.6.0`](../reference/v05-to-v06-migration.md)。底层 OS 熵源仍由工具链 `std/entropy` 提供。

## 2. 常量与错误枚举

- **常量**：`SHA256_DIGEST_SIZE` (`32`)、`SHA256_BLOCK_SIZE` (`64`)、`SHA512_DIGEST_SIZE` (`64`)、`SHA512_BLOCK_SIZE` (`128`)、`CHACHA20_KEY_SIZE` (`32`)、`CHACHA20_NONCE_SIZE` (`12`)、`CHACHA20_BLOCK_SIZE` (`64`)、`POLY1305_TAG_SIZE` (`16`)、`MAX_CHACHA20_BYTES` (`274877906816`)。
- **`CryptoError`**：`InvalidInput`、`InvalidKeyLength`、`InvalidNonceLength`、`InvalidEncoding`、`BufferTooSmall`、`AlreadyFinalized`、`AuthFailed`、`RngUnavailable`、`RngFailed`、`OutOfMemory`。

## 3. 核心 API 速查

| 分类 | 主要函数 / 类 | 说明 |
| --- | --- | --- |
| **安全辅助** | `ctEqual(a, b)` / `ctEqualRaw(a, b, len)`、`secureZero(buf)` / `secureZeroRaw(dst, len)` | 等长字节切片异或累积比较与缓冲清零 |
| **严格编解码** | `hexEncode`/`hexDecode`、`base64Encode`/`base64Decode`、`base64UrlEncodeNoPad`/`base64UrlDecodeNoPad` | 拒绝奇数长度 Hex、空白字符、非规范填充位 |
| **CSPRNG** | `rngBackendName()`、`randomBytes(out)` / `randomBytesRaw`、`randomBytesOrPanic(out)`、`randomU64()`、`randomHex(n)` | 委派至 `std/entropy`；`randomHex` 返回堆所有权 `str`（须 `str_free`） |
| **哈希（FIPS 180-4）** | `Sha256` / `Sha512`（流式 `update`/`updateStr`/`finalizeInto`/`reset`）、`sha256`/`sha256Hex`、`sha512`/`sha512Hex` | 流式重复 finalize 报 `AlreadyFinalized`；`*Hex` 须 `str_free` |
| **MAC / KDF** | `hmacSha256` / `hmacSha256Hex`、`hmacSha512` / `hmacSha512Hex`、`hkdfSha256Extract`/`Expand`/`hkdfSha256`、`pbkdf2HmacSha256` | 对齐 RFC 4231 / RFC 5869（含 `>8160` 字节溢出拒绝）/ RFC 8018 |
| **AEAD（RFC 8439）** | `chacha20BlockRaw`、`chacha20Xor`、`poly1305Raw`、`chacha20Poly1305Seal`、`chacha20Poly1305SealRandomNonce`、`chacha20Poly1305Open` | 计数器溢出保护；原地解封认证失败时自动清零输出缓冲 |

## 4. 最小用法示例

```zynx
// no-compile: 需要官方包 zx-crypto (0.1.0)
import "std/console";
import "std/mem";
import "std/result";
import "zx-crypto" as zx_crypto;

fn main() => int {
    match zx_crypto::sha256Hex("abc") {
        Ok(hex) => {
            println(hex); // ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
            str_free(hex);
        },
        Err(e) => { return 1; },
    }
    match zx_crypto::hmacSha256Hex("Jefe", "what do ya want for nothing?") {
        Ok(mac) => {
            println(mac);
            str_free(mac);
        },
        Err(e) => { return 1; },
    }
    return 0;
}
```

更多与 `std/entropy` / `std/rand` 结合的洗牌、随机 Nonce 密封与安全避坑清单见 [04 随机数与密码学任务配方](../guides/04-crypto-and-random-recipes.md)。
