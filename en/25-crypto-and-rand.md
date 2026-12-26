# Chapter 25: Cryptography (`std/crypto`) and Randomness (`std/rand`)

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 6](06-option-result-and-try.md) (`Result<T, E>`), [Chapter 10](10-slices-strings-and-utf8.md) (slices & `str` ownership), [Chapter 12](12-defer-and-raii-lifetime.md) (`defer`/RAII), and [Chapter 14](14-memory-alloc-and-arena.md) (`allocZeroed` / `free`).
- **Goals**:
  1. Distinguish the two randomness tiers: fast non-cryptographic PRNGs (`Rng` / `SplitMix64`) vs OS hardware-seeded entropy (`deviceRandom*` / `std/crypto` CSPRNG).
  2. Use `std/crypto` (new in `v0.3.0`, Tier 1): SHA-256/512, HMAC, HKDF, PBKDF2, strict Hex/Base64/Base64URL, and RFC 8439 ChaCha20-Poly1305 AEAD.
  3. Use `std/rand` (new in `v0.3.0`): deterministic seeding, `jump()` parallel streams, unbiased range sampling, `shuffleSlice`, `choose`, and `rngFromDevice`.
  4. Avoid critical pitfalls: nonce reuse, ignoring CSPRNG errors, confusing FNV-1a with cryptographic hashes, and leaking `*Hex` return strings.

> **Extraction complete (`v0.6` preview)**
>
> - **Staying in `std/` long-term**: `std/entropy` (OS entropy and memory zeroing) and `std/rand` (non-crypto PRNGs + `rngFromDevice()` / `deviceRandom*`).
> - **Extracted to official package**: `std/crypto.zx` has been removed from `std/` and moved to [`zx-crypto` `0.1.0`](packages/zx-crypto.md) (`import "zx-crypto" as zx_crypto;`). Legacy `std/crypto` blocks below are marked `// no-compile`.
>
> **Security disclaimer**: `std/crypto` is a pure-Zynx Tier 1 module with zero external dependencies and has **not been independently audited**. It covers CSPRNG, hashing, HMAC, KDFs, and ChaCha20-Poly1305 AEAD; it does not yet include X25519/Ed25519, AES-256-GCM, or BLAKE2b/3.

---

## 2. Core Architecture: Two Randomness Tiers & Three API Layers `Core` { #architecture }

```text
                       User Code
              ┌───────────┴───────────┐
              ▼                       ▼
     Non-crypto PRNG (reproducible)  CSPRNG / Device Entropy
     std/rand::SplitMix64            std/rand::deviceRandom*
     std/rand::Rng (Xoshiro256**)    std/crypto::random*
              │                       │
              │       ┌───────────────┼───────────────┐
              │       ▼               ▼               ▼
              │  Windows x64     Linux x64       macOS ARM64
              │  bcrypt.dll      SYS_getrandom   libSystem
              │  BCryptGenRandom (ENOSYS/EPERM   arc4random_buf
              │                  -> /dev/urandom)
              ▼
   Simulations / games / tests    Keys / tokens / nonces / salts
   (NEVER for security!)          (Returns Err; no weak-PRNG fallback!)
```

### `std/crypto` Three-Layer API

| Layer | Representative Signature | When to Use | Ownership |
| --- | --- | --- | --- |
| **Primary slice API** (zero-alloc) | `sha256([]u8 data, []u8 out32)`, `chacha20Poly1305Open(...)` | Default choice (slices carry length) | Caller-provided buffer |
| **Low-level raw API** (`*Raw`) | `sha256Raw(*u8 data, int len, *u8 out32)` | `std` internals and C FFI glue | Caller ensures bounds |
| **String helpers** (`*Hex`) | `sha256Hex(str s) => Result<str, CryptoError>`, `randomHex(int n)` | CLIs, logs, quick scripts | **Heap-owned `str`: call `str_free(s)` on `Ok(s)`** |

### Choosing the Right Primitive

| Use Case | Recommended API | Avoid |
| --- | --- | --- |
| Games, simulations, deterministic tests | `std/rand::rngFromSeed(seed)` or `rngFromDevice()` | — |
| Keys, session tokens, salts, nonces | `std/crypto::randomBytes` / `deviceRandomBytes` | Never `Rng` / `SplitMix64` |
| File / message integrity digest | `std/crypto::Sha256` / `sha256Hex` | Never non-cryptographic hashes (e.g., legacy `<=0.4.0` `zxpkg` FNV-1a; `0.5.0+` `zxpkg` uses SHA-256) |
| Keyed message authentication | `std/crypto::hmacSha256` + `ctEqual` | Never `sha256(key + msg)` |
| Deriving subkeys from a master key | `std/crypto::hkdfSha256` | — |
| Deriving keys from user passwords | `std/crypto::pbkdf2HmacSha256` (high iteration count) | Never single-pass SHA-256 |
| Authenticated encryption (AEAD) | `std/crypto::chacha20Poly1305SealRandomNonce` / `Open` | Never reuse `(key, nonce)` |

---

## 3. Progressive Hands-On (4 Compilable Examples) `Core` { #hands-on }

### Example 1: One-Shot SHA-256, Streaming RAII `Sha256`, and HMAC-SHA256

Demonstrates freeing `*Hex` results with `str_free`, streaming RAII cleanup, the `AlreadyFinalized` guard, and `reset()` reuse.

```zynx
// no-compile (migrated to zx-crypto package; see packages/zx-crypto.md)
import "std/console";
import "std/crypto";
import "std/mem";

fn main() => int {
    // 1. Convenience *Hex helper (heap-owned str -> must call str_free)
    match sha256Hex("abc") {
        Ok(hex) => {
            printf("sha256(abc) = {}\n", hex);
            str_free(hex);
        },
        Err(e) => { return 1; },
    }

    // 2. Streaming RAII hasher (destructor zeroizes internal state & buffer)
    Sha256 h = Sha256();
    h.updateStr("a");
    h.updateStr("bc");
    *u8 digRaw = allocZeroed<u8>(SHA256_DIGEST_SIZE);
    defer free(digRaw);
    []u8 dig = sliceFromParts<u8>(digRaw, SHA256_DIGEST_SIZE);
    match h.finalizeInto(dig) {
        Ok(n) => {},
        Err(e) => { return 2; },
    }

    // Calling finalizeInto again without reset() returns AlreadyFinalized
    match h.finalizeInto(dig) {
        Ok(n) => { return 3; },
        Err(e) => {
            match e {
                AlreadyFinalized => { println("double finalize rejected: AlreadyFinalized"); },
                _ => { return 4; },
            }
        },
    }

    // Safe reuse after reset()
    h.reset();
    h.updateStr("abc");
    match h.finalizeInto(dig) {
        Ok(n) => {},
        Err(e) => { return 5; },
    }

    // 3. HMAC-SHA256 (RFC 4231 Case 2)
    match hmacSha256Hex("Jefe", "what do ya want for nothing?") {
        Ok(mac) => {
            printf("hmac = {}\n", mac);
            str_free(mac);
        },
        Err(e) => { return 6; },
    }
    return 0;
}
```

Expected output:

```text
sha256(abc) = ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
double finalize rejected: AlreadyFinalized
hmac = 5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843
```

---

### Example 2: PBKDF2, HKDF-SHA256, and Strict Hex / Base64URL Encoding

Derives keys with `pbkdf2HmacSha256` and `hkdfSha256`, encodes them without heap allocation via `hexEncode` and `base64UrlEncodeNoPad`, and verifies strict decoding rejections.

```zynx
// no-compile (migrated to zx-crypto package; see packages/zx-crypto.md)
import "std/console";
import "std/crypto";
import "std/mem";

fn main() => int {
    str pw = "password";
    str salt = "salt";
    str info = "zynx-demo-key";

    *u8 dkRaw = allocZeroed<u8>(32);
    *u8 okmRaw = allocZeroed<u8>(32);
    *u8 encRaw = allocZeroed<u8>(64);
    defer free(dkRaw);
    defer free(okmRaw);
    defer free(encRaw);

    []u8 dk = sliceFromParts<u8>(dkRaw, 32);
    []u8 okm = sliceFromParts<u8>(okmRaw, 32);
    []u8 enc = sliceFromParts<u8>(encRaw, 64);

    // 1. PBKDF2-HMAC-SHA256 (4096 iterations for demo; use higher in production)
    match pbkdf2HmacSha256(sliceFromParts<u8>(pw.ptr, pw.len), sliceFromParts<u8>(salt.ptr, salt.len), 4096, dk) {
        Ok(n) => {},
        Err(e) => { return 1; },
    }
    match hexEncode(dk, enc) {
        Ok(n) => { printf("pbkdf2(4096) = {}\n", str_from_parts(encRaw, n)); },
        Err(e) => { return 2; },
    }

    // 2. HKDF-SHA256 subkey derivation (max 8160 output bytes)
    match hkdfSha256(sliceFromParts<u8>(salt.ptr, salt.len), dk, sliceFromParts<u8>(info.ptr, info.len), okm) {
        Ok(n) => {},
        Err(e) => { return 3; },
    }
    match base64UrlEncodeNoPad(okm, enc) {
        Ok(n) => { printf("hkdf b64url = {}\n", str_from_parts(encRaw, n)); },
        Err(e) => { return 4; },
    }

    // 3. Strict decoding rejects whitespace, odd lengths, and non-canonical pad bits
    *u8 tmpRaw = allocZeroed<u8>(8);
    defer free(tmpRaw);
    []u8 tmp = sliceFromParts<u8>(tmpRaw, 8);
    match hexDecode("0a 0b", tmp) {
        Ok(n) => { return 5; },
        Err(e) => { println("hex whitespace rejected"); },
    }
    match base64Decode("Zh==", tmp) {
        Ok(n) => { return 6; },
        Err(e) => { println("base64 non-canonical pad rejected"); },
    }

    secureZero(dk);
    secureZero(okm);
    return 0;
}
```

Expected output:

```text
pbkdf2(4096) = c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a
hkdf b64url = PYLMZDjqLwZt4XZ_0TBG_Jd_W8mJwPKSc2HztQ1o_hs
hex whitespace rejected
base64 non-canonical pad rejected
```

---

### Example 3: ChaCha20-Poly1305 AEAD with Random Nonce & Tamper Rejection

Prefer `chacha20Poly1305SealRandomNonce`, which draws the 12-byte nonce directly from the OS CSPRNG to prevent accidental nonce reuse.

```zynx
// no-compile (migrated to zx-crypto package; see packages/zx-crypto.md)
import "std/console";
import "std/crypto";
import "std/mem";

fn main() => int {
    str aadStr = "hdr-v1";
    str msg = "Hello, AEAD!";
    []u8 aad = sliceFromParts<u8>(aadStr.ptr, aadStr.len);
    []u8 pt = sliceFromParts<u8>(msg.ptr, msg.len);

    *u8 keyRaw = allocZeroed<u8>(CHACHA20_KEY_SIZE);
    *u8 nonceRaw = allocZeroed<u8>(CHACHA20_NONCE_SIZE);
    *u8 tagRaw = allocZeroed<u8>(POLY1305_TAG_SIZE);
    *u8 ctRaw = allocZeroed<u8>(msg.len);
    *u8 outRaw = allocZeroed<u8>(msg.len);
    defer free(keyRaw);
    defer free(nonceRaw);
    defer free(tagRaw);
    defer free(ctRaw);
    defer free(outRaw);

    []u8 key = sliceFromParts<u8>(keyRaw, CHACHA20_KEY_SIZE);
    []u8 nonce = sliceFromParts<u8>(nonceRaw, CHACHA20_NONCE_SIZE);
    []u8 tag = sliceFromParts<u8>(tagRaw, POLY1305_TAG_SIZE);
    []u8 ct = sliceFromParts<u8>(ctRaw, msg.len);
    []u8 out = sliceFromParts<u8>(outRaw, msg.len);

    // 1. Draw a 32-byte key from the OS CSPRNG (never ignore the Result!)
    match randomBytes(key) {
        Ok(n) => {},
        Err(e) => { return 1; },
    }
    defer secureZero(key);

    // 2. Seal with an OS-generated random nonce
    match chacha20Poly1305SealRandomNonce(key, aad, pt, ct, nonce, tag) {
        Ok(n) => {},
        Err(e) => { return 2; },
    }

    // 3. Verify MAC before decrypting
    match chacha20Poly1305Open(key, nonce, aad, ct, tag, out) {
        Ok(n) => {
            if !ctEqual(out, pt) { return 3; }
            printf("aead open OK: {}\n", str_from_parts(outRaw, n));
        },
        Err(e) => { return 4; },
    }

    // 4. Flipping a tag bit must fail with AuthFailed
    tagRaw[0] = (tagRaw[0] ^ 1) as u8;
    match chacha20Poly1305Open(key, nonce, aad, ct, tag, out) {
        Ok(n) => { return 5; },
        Err(e) => {
            match e {
                AuthFailed => { println("tamper rejected: AuthFailed"); },
                _ => { return 6; },
            }
        },
    }
    return 0;
}
```

Expected output:

```text
aead open OK: Hello, AEAD!
tamper rejected: AuthFailed
```

---

### Example 4: `std/rand` Deterministic PRNG, `jump()`, Shuffling & Device Entropy

Shows both reproducible simulation (`rngFromSeed(42)` + `jump()`) and OS hardware-seeded entropy (`deviceRandom*` / `rngFromDevice()`).

```zynx
import "std/console";
import "std/mem";
import "std/option";
import "std/rand";

fn main() => int {
    // 1. Deterministic Xoshiro256** (non-crypto: games/tests/simulations)
    Rng r = rngFromSeed(42);
    printf("x[0] = {}\n", r.nextU64());
    r.jump(); // advance 2^128 steps for non-overlapping parallel streams
    printf("after jump = {}\n", r.nextU64());

    // 2. Fisher-Yates shuffle & random choice
    *int arr = allocZeroed<int>(5);
    defer free(arr as *u8);
    int i = 0;
    while i < 5 { arr[i] = i + 1; i += 1; }
    []int sl = sliceFromParts<int>(arr, 5);
    shuffleSlice<int>(&r, sl);
    match choose<int>(&r, sl) {
        Some(v) => { printf("chosen = {}\n", v); },
        None => { return 1; },
    }

    // 3. Device true random source (OS entropy pool; no weak-PRNG fallback)
    printf("entropy backend = {}\n", deviceEntropySource());
    match deviceRandomIntRange(1, 7) {
        Ok(die) => { printf("device die (1..6) = {}\n", die); },
        Err(e) => { return 2; },
    }

    // 4. Seed a fast non-crypto Rng from device entropy
    match rngFromDevice() {
        Ok(seeded) => {
            Rng fast = seeded;
            printf("seeded float in [0,1) = {%.4}\n", fast.nextFloat());
        },
        Err(e) => { return 3; },
    }
    return 0;
}
```

Expected output (first 3 lines are deterministic; `device die` and `seeded float` vary per run):

```text
x[0] = 1546998764402558742
after jump = -5032668395946387709
chosen = 1
entropy backend = windows:bcrypt-BCryptGenRandom   (Linux: linux:getrandom / linux:dev-urandom; macOS: macos:libSystem-arc4random_buf)
device die (1..6) = <1..6>
seeded float in [0,1) = <0.0000..0.9999>
```

---

## 4. Pitfalls, Security Boundaries & Comparisons `Deep Dive` { #pitfalls }

### Common Pitfalls & Exact Boundaries

| Pitfall / Boundary | Actual Behavior & Rule |
| --- | --- |
| **Using `Rng`/`SplitMix64` for secrets** | `Xoshiro256**` state can be recovered from outputs; always use `std/crypto::random*` or `std/rand::deviceRandom*` for secrets. |
| **Ignoring `Result` from `randomBytes`** | On `Err`, the buffer is unfilled; use `randomBytesOrPanic` if you want immediate abort instead of propagating `Result`. |
| **In-place `chacha20Poly1305Open` failure** | Non-overlapping `outPlaintext` stays untouched on failure; **in-place** (`ciphertext == outPlaintext`) failure zeroizes the buffer so unauthenticated data never lingers. |
| **ChaCha20 counter overflow** | Plaintexts exceeding `MAX_CHACHA20_BYTES` (`(2^32 - 2) * 64`) or counter wrap return `Err(InvalidInput)`. |
| **`ctEqual` / `secureZero` optimizer caveat** | Best-effort implementation intent: `zynxc` currently lacks dead-store elimination; future optimizing backends will need compiler barriers / volatile stores. |
| **`Sha256` / `Sha512` OOM & reuse** | Constructors `panic` on allocation failure; destructors zeroize state scalars and buffer; `finalizeInto` requires `reset()` before calling `update*` again. |
| **Leaking `*Hex` return strings** | `sha256Hex`, `sha512Hex`, `hmacSha256Hex`, `hmacSha512Hex`, and `randomHex` return heap-owned `str` on `Ok(s)` — always call `str_free(s)`. |
| **`std/rand` current limits** | No direct `RDRAND`/`RDSEED`/`RNDR` inline asm (delegates to OS entropy); `rngFromState(0,0,0,0)` returns `Err`; no Gaussian helper yet (`std/math` lacks `ln`/`cos`). |

### Comparison with Rust and Go

| Aspect | Zynx `0.5.0` | Rust | Go |
| --- | --- | --- | --- |
| Cryptography | Pure-Zynx `std/crypto` (deprecated v0.6 in `0.4.0`, entropy moved to `std/entropy`, extraction planned v0.7) | External crates (`ring` / `RustCrypto`) | Stdlib `crypto/*` |
| Non-crypto PRNG | Built-in `std/rand` (`Xoshiro256**`) | External `rand` crate | Stdlib `math/rand/v2` |
| OS entropy | `randomBytes` / `deviceRandomBytes` | `getrandom` / `OsRng` | `crypto/rand.Read` |
| Output style | Zero-alloc caller buffers (`[]u8` primary) | Slices / arrays | `[]byte` slices |
| Audit status | **Not independently audited** | Mature (parts audited) | Widely audited |

---

## 5. Exercises & Next Steps `Optional` { #exercises }

1. **Starter**: Compute `sha512Hex("abc")`, assert length `128`, and release it with `str_free`.
2. **Intermediate**: Derive a master key via `pbkdf2HmacSha256`, then expand two distinct 32-byte subkeys via `hkdfSha256` using `"enc"` and `"mac"` as `info`, and print both in Base64URL.
3. **Challenge**: Build a small file SHA-256 verifier combining `std/fs`, streaming `Sha256`, and `ctEqual` (and note why legacy `<=0.4.0` `zxpkg` FNV-1a could not replace SHA-256).
