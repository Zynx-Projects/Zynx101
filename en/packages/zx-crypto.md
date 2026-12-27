# `zx-crypto` (`0.1.0`)

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.6.0` (stable)** · Layout: single-file `.zp` · Implicit `std/` deps: `std/entropy`, `std/mem`, `std/result`, `std/sync`

Pure-Zynx, zero-dependency Tier 1 cryptography reference suite for Windows x64, Linux x64 (static ELF64), and macOS ARM64.

> **Security notice**: `zx-crypto` `0.1.0` is a pure-Zynx reference implementation and has **NOT undergone an independent third-party cryptographic security audit**. `ctEqual` and `secureZero` express constant-time and zeroization intent; Zynx currently has no aggressive dead-store-elimination optimizer, and future optimizing backends will require explicit compiler barrier / volatile intrinsics.

## 1. Importing

```text
zxpkg import zx-crypto-0.1.0.zp --dir my_app --sha256 <64-hex-sha256>
```

```zynx
// no-compile: requires importing zx-crypto via `zxpkg import` or `zynxc -L`
import "zx-crypto" as zx_crypto;
```

For migration details from the `v0.5.0` standard library layout, see [Migrating from `v0.5.0` to `v0.6.0`](../reference/v05-to-v06-migration.md). OS entropy continues to come from the toolchain's `std/entropy`.

## 2. Constants and Error Enum

- **Constants**: `SHA256_DIGEST_SIZE` (`32`), `SHA256_BLOCK_SIZE` (`64`), `SHA512_DIGEST_SIZE` (`64`), `SHA512_BLOCK_SIZE` (`128`), `CHACHA20_KEY_SIZE` (`32`), `CHACHA20_NONCE_SIZE` (`12`), `CHACHA20_BLOCK_SIZE` (`64`), `POLY1305_TAG_SIZE` (`16`), `MAX_CHACHA20_BYTES` (`274877906816`).
- **`CryptoError`**: `InvalidInput`, `InvalidKeyLength`, `InvalidNonceLength`, `InvalidEncoding`, `BufferTooSmall`, `AlreadyFinalized`, `AuthFailed`, `RngUnavailable`, `RngFailed`, `OutOfMemory`.

## 3. API Summary

| Area | Key Functions / Classes | Notes |
| --- | --- | --- |
| **Security helpers** | `ctEqual(a, b)` / `ctEqualRaw(a, b, len)`, `secureZero(buf)` / `secureZeroRaw(dst, len)` | Equal-length XOR-accumulated compare & zero-fill |
| **Strict codecs** | `hexEncode`/`hexDecode`, `base64Encode`/`base64Decode`, `base64UrlEncodeNoPad`/`base64UrlDecodeNoPad` | Rejects odd-length hex, whitespace, and non-canonical padding bits |
| **CSPRNG** | `rngBackendName()`, `randomBytes(out)` / `randomBytesRaw`, `randomBytesOrPanic(out)`, `randomU64()`, `randomHex(n)` | Delegates to `std/entropy`; `randomHex` returns heap-owned `str` (call `str_free`) |
| **Hashing (FIPS 180-4)** | `Sha256` / `Sha512` (streaming `update`/`updateStr`/`finalizeInto`/`reset`), `sha256`/`sha256Hex`, `sha512`/`sha512Hex` | Double-finalize returns `AlreadyFinalized`; `*Hex` requires `str_free` |
| **MAC / KDF** | `hmacSha256` / `hmacSha256Hex`, `hmacSha512` / `hmacSha512Hex`, `hkdfSha256Extract`/`Expand`/`hkdfSha256`, `pbkdf2HmacSha256` | RFC 4231, RFC 5869 (rejects `>8160` B expand), RFC 8018 |
| **AEAD (RFC 8439)** | `chacha20BlockRaw`, `chacha20Xor`, `poly1305Raw`, `chacha20Poly1305Seal`, `chacha20Poly1305SealRandomNonce`, `chacha20Poly1305Open` | Counter overflow guard; zeroizes in-place buffer on failed `Open` |

## 4. Minimal Usage Example

```zynx
// no-compile: requires official package zx-crypto (0.1.0)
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

For shuffling, random-nonce AEAD, and security pitfalls combined with `std/entropy` and `std/rand`, see [04 Randomness & Cryptography Recipes](../guides/04-crypto-and-random-recipes.md).
