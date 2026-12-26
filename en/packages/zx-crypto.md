# `zx-crypto` (0.1.0): Cryptography Suite

[Overview](index.md) | [中文](../../zh-CN/packages/zx-crypto.md)

`zx-crypto` was extracted from `std/crypto.zx` as a pure-Zynx, zero-dependency Tier 1 cross-platform `.zp` library supporting Windows x64, Linux x64 (static ELF64), and macOS ARM64.

> **Security notice**: `zx-crypto` is a pure-Zynx v1 reference implementation and has **NOT undergone an independent third-party cryptographic audit**. `ctEqual` and `secureZero` express constant-time comparison and zeroization intent; future optimizing backends will require explicit compiler barriers / volatile intrinsics.

## Implicit `std/` Dependencies

- `std/entropy` (OS CSPRNG and zeroization remain in the standard library)
- `std/mem`, `std/result`, `std/sync`

## Core Features & Public API

| Area | Constants / Types / Functions | Notes |
| --- | --- | --- |
| Constants | `SHA256_DIGEST_SIZE` (32), `SHA256_BLOCK_SIZE` (64), `SHA512_DIGEST_SIZE` (64), `SHA512_BLOCK_SIZE` (128), `CHACHA20_KEY_SIZE` (32), `CHACHA20_NONCE_SIZE` (12), `CHACHA20_BLOCK_SIZE` (64), `POLY1305_TAG_SIZE` (16), `MAX_CHACHA20_BYTES` | RFC / FIPS aligned byte lengths |
| Error enum | `CryptoError` | Returned explicitly via `Result<T, CryptoError>` |
| Constant-time & zeroing | `ctEqualRaw`/`ctEqual`, `secureZeroRaw`/`secureZero` | Digest comparison and secret-buffer clearing |
| Encodings | `hexEncode`/`hexDecode`, `base64Encode`/`base64Decode`, `base64UrlEncodeNoPad`/`base64UrlDecodeNoPad` | Strict decoding rejecting invalid characters/padding |
| CSPRNG | `rngBackendName`, `randomBytesRaw`/`randomBytes`/`randomBytesOrPanic`, `randomU64`, `randomHex` | Delegates to `std/entropy` (Win `BCryptGenRandom`, Linux `getrandom`, macOS `arc4random_buf`) |
| Hashing (FIPS 180-4) | `Sha256`, `sha256Raw`/`sha256`/`sha256Hex`, `Sha512`, `sha512Raw`/`sha512`/`sha512Hex` | One-shot helpers and streaming RAII classes |
| MAC / KDF | `hmacSha256Raw` etc. (RFC 2104 / 4231), HKDF-SHA256 (RFC 5869), PBKDF2-HMAC-SHA256 (RFC 8018) | Message authentication and key derivation |
| AEAD | ChaCha20-Poly1305 (RFC 8439) | Includes random-nonce helper; **never reuse `(key, nonce)`** |

Not included: X25519 / Ed25519, AES-256-GCM, BLAKE2b/3, TLS.

## Migrating from `std/crypto`

```zynx
// no-compile
// Previous (v0.5.0 and earlier):
// import "std/crypto";

// Current (v0.6.0-beta.1+ / preview):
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

- If you only need OS CSPRNG bytes or buffer zeroization, import `std/entropy` directly without adding `zx-crypto`.
- `*Hex` functions return heap-owned `str` values—call `str_free` when done.
- See [Chapter 25](../25-crypto-and-rand.md) for the two-tier randomness architecture and safety caveats.
