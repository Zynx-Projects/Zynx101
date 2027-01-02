# `zx-crypto` (`0.2.0`): Overview & API Reference

> **Package metadata**: Version `0.2.0` · Requires **`Zynx >= 0.7.0 <1.0.0`** · Layout: multi-module `ZXA1` package (`exports = ["src/lib.zx"]`) · **Package deps: `zx-core 0.1.0`** · Implicit `std/` deps: `std/math/entropy`, `std/core/mem`, `std/core/result`, `std/sync/sync` · Tier 1 (Windows x64 / Linux x64 static ELF64 / macOS ARM64)

> **Security notice**: `zx-crypto` `0.2.0` is a pure-Zynx, zero-dependency reference implementation and has **NOT undergone an independent third-party cryptographic security audit**. `ctEqual` and `secureZero` express constant-time comparison and zeroization intent; Zynx currently has no aggressive dead-store-elimination optimizer, and future optimizing backends will require explicit compiler barriers or volatile store intrinsics.

> **Added in `0.2.0` (`Zynx-Packages V0.1.2`)**: `src/sha384.zx` (SHA-384 / HMAC-SHA384 / HKDF-SHA384), `src/aes_gcm.zx` (table-free AES-128/256-GCM), `src/curve25519.zx` (X25519 / Ed25519), and `src/ec_field.zx` + `src/p256.zx` + `src/p384.zx` (NIST P-256 / P-384), plus an Argon2i/id initial address-block fix and bounds hardening. `basics.md` and `advanced.md` below walk through the core `0.1.x` hash, codec, HMAC, PBKDF2/HKDF, and ChaCha20-Poly1305 flows.

This page covers requirements, import paths, error variants, public constants, the complete API overview, and RFC/FIPS alignment for `zx-crypto`. Runnable `// requires-pkg: zx-crypto` walkthroughs are organized into two progressive pages. Back to [Packages Index](../index.md) · [Package Management Guide](../guide.md).

---

## Reading Roadmap

| Page | Topics Covered | Best For |
| --- | --- | --- |
| **This page (Overview & API)** | Metadata, security notice, two import paths, `CryptoError`, public constants, full API table, and RFC/FIPS mapping | First-time setup or looking up signatures and error variants |
| [Basics Tutorial (`basics.md`)](basics.md) | Steps 1–3: one-shot & streaming RAII SHA-256 / SHA-512, strict Hex/Base64/Base64URL codecs, RFC 4231 HMAC-SHA256 + `ctEqual`, beginner pitfalls, basic exercise, and cheat sheet | Developers new to `zx-crypto` |
| [Advanced Recipes (`advanced.md`)](advanced.md) | Steps 4–5 & capstone: `PBKDF2` → `HKDF` domain separation, ChaCha20-Poly1305 AEAD seal/open & in-place zeroing, password envelope encryption round-trip, full security boundaries table, and graded exercises | Building key derivation, AEAD, and envelope protocols |

---

## Prerequisites and Two Import Paths

- `Zynx >= 0.7.0 <1.0.0` toolchain installed (`zynxc` and `std/`).
- `zx-crypto-0.2.0.zp` (or local `zx-crypto.zp` inside your package directory).

**Option 1: `zxpkg import`** (recommended for applications; verifies SHA-256):

```text
zxpkg import zx-crypto-0.2.0.zp --dir my_app --sha256 <64-hex-sha256>
```

**Option 2: `zynxc -L <pkg-dir>`** (recommended for local experiments and testing):

```text
zynxc build main.zx --std-dir <std-dir> -L <dir-containing-zx-crypto.zp> -o app.exe
```

Import the package as `import "zx-crypto" as zx_crypto;`. Every Zynx code block in the tutorial pages carries `// requires-pkg: zx-crypto` so automated docs verification compiles and runs it. For migration notes from `v0.5.0`, see [Migrating from `v0.5.0` to `v0.6.0`](../../reference/v05-to-v06-migration.md).

---

## Error Enum and Public Constants

**`CryptoError` (10 variants)**: `InvalidInput`, `InvalidKeyLength`, `InvalidNonceLength`, `InvalidEncoding`, `BufferTooSmall`, `AlreadyFinalized`, `AuthFailed`, `RngUnavailable`, `RngFailed`, `OutOfMemory`.

| Constant | Value | Description |
| --- | --- | --- |
| `SHA256_DIGEST_SIZE` | `32` | SHA-256 digest size in bytes |
| `SHA256_BLOCK_SIZE` | `64` | SHA-256 block size in bytes |
| `SHA512_DIGEST_SIZE` | `64` | SHA-512 digest size in bytes |
| `SHA512_BLOCK_SIZE` | `128` | SHA-512 block size in bytes |
| `CHACHA20_KEY_SIZE` | `32` | ChaCha20 key size in bytes |
| `CHACHA20_NONCE_SIZE` | `12` | ChaCha20-Poly1305 nonce size in bytes |
| `CHACHA20_BLOCK_SIZE` | `64` | ChaCha20 keystream block size in bytes |
| `POLY1305_TAG_SIZE` | `16` | Poly1305 authentication tag size in bytes |
| `MAX_CHACHA20_BYTES` | `274877906816` | Per-call ChaCha20 limit (guards against 32-bit block counter wrap) |

---

## Full API Overview

| Area | Functions / Classes |
| --- | --- |
| **Security helpers** | `ctEqual`, `ctEqualRaw`, `secureZero`, `secureZeroRaw` |
| **Strict codecs** | `hexEncode`, `hexDecode`, `base64Encode`, `base64Decode`, `base64UrlEncodeNoPad`, `base64UrlDecodeNoPad` |
| **OS CSPRNG** | `rngBackendName`, `randomBytes`, `randomBytesRaw`, `randomBytesOrPanic`, `randomU64`, `randomHex` |
| **Hashing** | `Sha256`, `Sha512` (`update`/`updateRaw`/`updateStr`/`finalizeInto`/`finalizeIntoRaw`/`reset`), `sha256`/`sha256Raw`/`sha256Hex`, `sha512`/`sha512Raw`/`sha512Hex` |
| **MAC / KDF** | `hmacSha256`/`hmacSha256Raw`/`hmacSha256Hex`, `hmacSha512`/`hmacSha512Raw`/`hmacSha512Hex`, `hkdfSha256Extract`/`hkdfSha256ExtractRaw`, `hkdfSha256Expand`/`hkdfSha256ExpandRaw`, `hkdfSha256`, `pbkdf2HmacSha256`/`pbkdf2HmacSha256Raw` |
| **AEAD** | `chacha20BlockRaw`, `chacha20Xor`/`chacha20XorRaw`, `poly1305Raw`, `chacha20Poly1305Seal`/`chacha20Poly1305SealRaw`, `chacha20Poly1305SealRandomNonce`, `chacha20Poly1305Open`/`chacha20Poly1305OpenRaw`, `aesGcmSealRaw`, `aesGcmOpenRaw` (`0.2.0`) |
| **SHA-384, BLAKE2b & Argon2** | `sha384Raw`, `hmacSha384Raw`, `hkdfSha384ExtractRaw`, `hkdfSha384ExpandRaw` (`0.2.0`); `Blake2b` / `blake2b*`, `argon2Hash*` / `argon2idHash` / `argon2idEncodePhc` / `argon2VerifyPhc*` |
| **Asymmetric / ECC (`0.2.0`)** | `x25519`, `x25519Base`, `ed25519PublicKey`, `ed25519Sign`, `ed25519Verify`, `p256PublicFromPriv`, `p256Ecdh`, `p256Sign`, `p256Verify`, `p384PublicFromPriv`, `p384Ecdh`, `p384Sign`, `p384Verify` |

<details>
<summary>Internals & Standards Mapping (RFC / FIPS and Constants)</summary>

| Component | Standard | Implementation Notes |
| --- | --- | --- |
| `Sha256` / `Sha512` | FIPS 180-4 | Thread-safe lazy constant tables; SHA-512 tracks 128-bit bit length and logical right shifts |
| `hmacSha256` / `hmacSha512` | RFC 2104 / RFC 4231 | Hashes keys longer than block size; zeroes `kblk`/`ipad`/`opad`/`innerDig` before free |
| `hkdfSha256` | RFC 5869 | Empty salt expands to 32 zero bytes; `Expand` rejects `> 255 * 32 = 8160` bytes |
| `pbkdf2HmacSha256` | RFC 8018 §5.2 | Zeroes `sblk`/`uBuf`/`tBuf`/`nextBuf` on both success and error paths |
| `ChaCha20-Poly1305` | RFC 8439 | Radix-26 Poly1305 limbs (no 128-bit multiply; max product `< 2^58`) |

Public constants: `SHA256_DIGEST_SIZE` (`32`), `SHA256_BLOCK_SIZE` (`64`), `SHA512_DIGEST_SIZE` (`64`), `SHA512_BLOCK_SIZE` (`128`), `CHACHA20_KEY_SIZE` (`32`), `CHACHA20_NONCE_SIZE` (`12`), `CHACHA20_BLOCK_SIZE` (`64`), `POLY1305_TAG_SIZE` (`16`), `MAX_CHACHA20_BYTES` (`274877906816`).

</details>

---

Next step: [Basics Tutorial: Hashing, Strict Codecs & HMAC (`basics.md`)](basics.md) · Or jump to [Advanced Recipes: KDF, AEAD & Password Envelope (`advanced.md`)](advanced.md)
