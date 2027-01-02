# 04 Randomness & Cryptography Recipes

Separate deterministic simulation PRNGs (`std/math/rand::Rng`) from OS hardware-seeded entropy (`std/math/entropy`), grab verified recipes for shuffling, sampling, stream jumping, and zeroization, and step cleanly into `zx-crypto` for hashes and AEAD.

**Time**: 8 min · **Prereq**: [21 Networking, `std/math/entropy` & `std/math/rand`](../tour/21-networking-and-entropy.md)

## 1. Pick the Right Layer

| Need | Recommended Module | Cryptographically Secure? |
| --- | --- | :---: |
| Games, simulations, benchmarks, reproducible tests | `std/math/rand` (`Rng` / `SplitMix64`) | **No** (deterministic PRNG) |
| Keys, salts, nonces, session tokens, seeds | `std/math/entropy` or `std/math/rand::deviceRandom*` | **Yes** (OS hardware-seeded CSPRNG) |
| SHA-256/384/512, BLAKE2b, Argon2, AES-GCM, ChaCha20-Poly1305, X25519/Ed25519/P-256/P-384, Hex/Base64 | Official package `zx-crypto` (`0.2.0`) | **Reference impl (not third-party audited)** |

`std/math/entropy` talks directly to the OS entropy pool (Windows `BCryptGenRandom`, Linux `SYS_getrandom(318)` with `/dev/urandom` fallback on `ENOSYS`/`EPERM`, macOS `arc4random_buf`) and **never falls back to a weak userspace PRNG**.

## 2. Recipe 1: Deterministic `Rng`, Parallel `jump()`, Shuffle & Sample

```zynx
import "std/io/console";
import "std/core/mem";
import "std/core/option";
import "std/math/rand";
import "std/core/result";

fn main() => int {
    // 1. Fixed seed yields identical sequences on Windows, Linux, and macOS
    Rng base = rngFromSeed(42);
    int roll = match base.nextIntRange(1, 7) {
        Ok(v) => v,
        Err(e) => 0,
    };
    float f = base.nextFloat();

    // 2. Official Xoshiro256** jump() advances 2^128 steps for disjoint worker streams
    Rng worker = base;
    worker.jump();
    int wVal = worker.nextU64();

    // 3. Unbiased Fisher-Yates shuffle and uniform random pick
    *int arr = allocArray<int>(5);
    defer free(arr as *u8);
    arr[0] = 10; arr[1] = 20; arr[2] = 30; arr[3] = 40; arr[4] = 50;
    []int items = sliceFromParts<int>(arr, 5);
    shuffleSlice<int>(&base, items);

    int pick = match choose<int>(&base, items) {
        Some(v) => v,
        None => -1,
    };

    printf("roll={} f={} worker={} pick={}\n", roll, f, wVal, pick);
    printf("shuffled: {} {} {} {} {}\n", arr[0], arr[1], arr[2], arr[3], arr[4]);
    return 0;
}
```

> `Rng` is a 32-byte inline state with no destructor, so copying `Rng worker = base;` and calling `worker.jump()` is safe and produces a disjoint stream.

## 3. Recipe 2: Device Entropy, `rngFromDevice`, and Buffer Zeroization

```zynx
import "std/io/console";
import "std/math/entropy";
import "std/core/mem";
import "std/math/rand";
import "std/core/result";

fn main() => int {
    // Active OS entropy backend identifier on this host
    printf("backend={}\n", deviceEntropySource());

    // 1. Draw an unbiased integer in [1000, 10000) directly from OS entropy
    int code = match deviceRandomIntRange(1000, 10000) {
        Ok(v) => v,
        Err(e) => {
            eprintln("entropy failed");
            return 1;
        },
    };
    printf("otp_sample={}\n", code);

    // 2. Seed a non-crypto Rng with 256 bits from the OS entropy pool
    match rngFromDevice() {
        Ok(seeded) => {
            Rng r = seeded;
            printf("seeded_u64={}\n", r.nextU64());
        },
        Err(e) => {
            eprintln("rngFromDevice failed");
            return 1;
        },
    }

    // 3. Fill a 32-byte secret buffer and zero it before freeing
    *u8 secret = allocZeroed<u8>(32);
    if secret == null {
        return 1;
    }
    defer free(secret);
    []u8 secSlice = sliceFromParts<u8>(secret, 32);
    match entropyBytes(secSlice) {
        Ok(n) => {
            printf("filled={} bytes\n", n);
        },
        Err(e) => {
            zeroSensitiveRaw(secret, 32);
            return 1;
        },
    }
    zeroSensitiveRaw(secret, 32);
    return 0;
}
```

## 4. Security Pitfalls Table

| Pitfall | Risk | Safe Fix |
| --- | --- | --- |
| Using `Rng`, `SplitMix64`, or `randU64()` for keys, tokens, nonces, or salts | Predictable state breaks confidentiality | Use `std/math/entropy::entropyBytes`, `std/math/rand::deviceRandomBytes`, or `zx-crypto::randomBytes` |
| Reusing a 12-byte ChaCha20-Poly1305 `nonce` under the same key | Breaks stream confidentiality and authenticity | Prefer `chacha20Poly1305SealRandomNonce`, or enforce a non-repeating counter |
| Forgetting `str_free` on `*Hex` outputs | `sha256Hex`, `sha512Hex`, `hmacSha256Hex`, `hmacSha512Hex`, and `randomHex` return heap-owned `str` | Call `str_free(s)` inside the `Ok(s)` arm |
| Ignoring `Result` from `entropyBytes` / `deviceRandom*` | Proceeds with zeroed or unfilled buffer | Always handle `Result::Ok` / `Err` and abort on error |
| Using plain `==` to compare MACs or auth tags | Early-exit comparison leaks timing | Use `zx-crypto::ctEqual` (mind the optimizer note below) |
| Assuming `zeroSensitiveRaw` / `ctEqual` emit hardware barriers | Zynx currently lacks aggressive dead-store elimination, but future optimizing backends will need volatile/barrier intrinsics | Evaluate against your production threat model |

## 5. Recipe 3: Official `zx-crypto` (`0.2.0`) Package

In `v0.7.x`, cryptographic primitives live in the standalone official package `zx-crypto` (`0.2.0`, depending on `zx-core` `0.1.0`; `0.2.0` adds SHA-384, AES-128/256-GCM, X25519, Ed25519, and P-256/P-384). See [zx-crypto (0.2.0)](../packages/zx-crypto/index.md) for installation and full API tables.

```zynx
// no-compile: requires official packages zx-core (0.1.0) and zx-crypto (0.2.0) via `zxpkg install` or `zynxc -L`
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "zx-crypto" as zx_crypto;

fn main() => int {
    // 1. SHA-256 hex digest (heap-owned str — call str_free)
    match zx_crypto::sha256Hex("abc") {
        Ok(digest) => {
            printf("sha256(abc)={}\n", digest);
            str_free(digest);
        },
        Err(e) => { return 1; },
    }

    // 2. 16-byte CSPRNG hex token (32 chars)
    match zx_crypto::randomHex(16) {
        Ok(token) => {
            printf("token={}\n", token);
            str_free(token);
        },
        Err(e) => { return 1; },
    }

    // 3. ChaCha20-Poly1305 seal & open with a random nonce
    *u8 keyRaw = allocZeroed<u8>(32);
    *u8 nonceRaw = allocZeroed<u8>(12);
    *u8 tagRaw = allocZeroed<u8>(16);
    str msg = "hello zynx";
    *u8 ctRaw = allocZeroed<u8>(msg.len);
    *u8 outRaw = allocZeroed<u8>(msg.len);
    defer free(keyRaw);
    defer free(nonceRaw);
    defer free(tagRaw);
    defer free(ctRaw);
    defer free(outRaw);

    []u8 key = sliceFromParts<u8>(keyRaw, 32);
    []u8 nonce = sliceFromParts<u8>(nonceRaw, 12);
    []u8 tag = sliceFromParts<u8>(tagRaw, 16);
    []u8 aad = sliceFromParts<u8>(null, 0);
    []u8 pt = sliceFromParts<u8>(msg.ptr, msg.len);
    []u8 ct = sliceFromParts<u8>(ctRaw, msg.len);
    []u8 out = sliceFromParts<u8>(outRaw, msg.len);

    zx_crypto::randomBytesOrPanic(key);
    match zx_crypto::chacha20Poly1305SealRandomNonce(key, aad, pt, ct, nonce, tag) {
        Ok(n) => {},
        Err(e) => { zx_crypto::secureZero(key); return 1; },
    }
    match zx_crypto::chacha20Poly1305Open(key, nonce, aad, ct, tag, out) {
        Ok(n) => {
            printf("opened_ok={}\n", zx_crypto::ctEqual(out, pt));
        },
        Err(e) => { zx_crypto::secureZero(key); return 1; },
    }
    zx_crypto::secureZero(key);
    return 0;
}
```

## Next Step

- Full `zx-crypto` API and security notice → [zx-crypto (0.2.0)](../packages/zx-crypto/index.md)
- Browse all official packages → [Official Packages Overview](../packages/index.md)
