# `zx-crypto` Basics Tutorial: Hashing, Strict Codecs & HMAC

Back to [Overview & API Reference](index.md) · Next: [Advanced Recipes](advanced.md)

## Prerequisites

- `Zynx >= 0.6.0` toolchain installed with `zx-crypto` `0.1.1` configured via `zxpkg import` or `zynxc -L` (full commands and security notice are in [Overview & API Reference](index.md)).
- Import the package with `import "zx-crypto" as zx_crypto;`. Every Zynx code block below carries `// requires-pkg: zx-crypto` so automated docs verification compiles and runs it.

---

## Step 1: One-Shot and Streaming SHA-256 / SHA-512

Short strings can use `sha256Hex` / `sha512Hex`, but the returned `str` is heap-owned and must be released with `str_free`. For chunked streams (files, sockets), use the RAII `Sha256` / `Sha512` classes:

- `finalizeInto` wipes internal state and sets the finalized flag;
- calling `update*` or `finalizeInto*` again without `reset()` returns `CryptoError::AlreadyFinalized`;
- calling `reset()` safely reuses the same hasher instance.

```zynx
// requires-pkg: zx-crypto
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "zx-crypto" as zx_crypto;

fn main() => int {
    str expected256 = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad";
    match zx_crypto::sha256Hex("abc") {
        Ok(h) => {
            printf("sha256_ok={}\n", h == expected256);
            str_free(h);
        },
        Err(e) => { return 1; },
    }
    match zx_crypto::sha512Hex("abc") {
        Ok(h) => {
            printf("sha512_len={}\n", h.len);
            str_free(h);
        },
        Err(e) => { return 2; },
    }

    // Streaming hash: split updates + AlreadyFinalized guard + reset reuse
    *u8 digRaw = allocZeroed<u8>(zx_crypto::SHA256_DIGEST_SIZE);
    *u8 hexRaw = allocZeroed<u8>(zx_crypto::SHA256_DIGEST_SIZE * 2);
    []u8 dig = sliceFromParts<u8>(digRaw, zx_crypto::SHA256_DIGEST_SIZE);
    []u8 hex = sliceFromParts<u8>(hexRaw, zx_crypto::SHA256_DIGEST_SIZE * 2);
    zx_crypto::Sha256 h = zx_crypto::Sha256();
    h.updateStr("a");
    h.updateStr("bc");
    h.finalizeInto(dig);
    zx_crypto::hexEncode(dig, hex);
    printf("stream_match={}\n", str_from_parts(hexRaw, 64) == expected256);

    bool guardHit = match h.updateStr("x") {
        Ok(n) => false,
        Err(e) => match e { AlreadyFinalized => true, _ => false },
    };
    printf("already_finalized={}\n", guardHit);

    h.reset();
    h.updateStr("abc");
    h.finalizeInto(dig);
    zx_crypto::hexEncode(dig, hex);
    printf("reset_match={}\n", str_from_parts(hexRaw, 64) == expected256);
    free(digRaw);
    free(hexRaw);
    return 0;
}
```

Expected output:

```text
sha256_ok=true
sha512_len=128
stream_match=true
already_finalized=true
reset_match=true
```

---

## Step 2: Strict Hex, Base64, and Base64URL Codecs

Many parser bugs at cryptographic boundaries stem from permissive decoders. All six codecs in `zx-crypto` are **zero-allocation, caller-buffered, and strict**:

- `hexDecode` accepts `0-9`, `a-f`, `A-F`, rejecting odd lengths, any whitespace, and non-hex characters.
- `base64Decode` (padded RFC 4648) rejects whitespace, non-trailing `=`, and non-canonical padding bits (e.g., `"Zh=="` has non-zero lower 4 bits; `"Zm9="` has non-zero lower 2 bits).
- `base64UrlDecodeNoPad` uses `-` / `_` with **no** `=`, rejecting `len % 4 == 1` and non-canonical trailing bits.

```zynx
// requires-pkg: zx-crypto
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "zx-crypto" as zx_crypto;

fn isErr(Result<int, zx_crypto::CryptoError> r) => bool {
    return match r { Ok(n) => false, Err(e) => true };
}

fn main() => int {
    *u8 outRaw = allocZeroed<u8>(32);
    *u8 encRaw = allocZeroed<u8>(32);
    []u8 out = sliceFromParts<u8>(outRaw, 32);
    []u8 enc = sliceFromParts<u8>(encRaw, 32);

    // 1. Strict Hex decoding
    match zx_crypto::hexDecode("0a0Bff", out) {
        Ok(n) => { printf("hex_len={} b0={} b2={}\n", n, outRaw[0] as int, outRaw[2] as int); },
        Err(e) => { return 1; },
    }
    printf("hex_odd_rejected={}\n", isErr(zx_crypto::hexDecode("0a0", out)));
    printf("hex_ws_rejected={}\n", isErr(zx_crypto::hexDecode("0a 0b", out)));

    // 2. Standard Base64 and non-canonical padding rejection
    str foobar = "foobar";
    match zx_crypto::base64Encode(sliceFromParts<u8>(foobar.ptr, 6), enc) {
        Ok(n) => { printf("b64={}\n", str_from_parts(encRaw, n)); },
        Err(e) => { return 2; },
    }
    printf("b64_bad_pad2_rejected={}\n", isErr(zx_crypto::base64Decode("Zh==", out)));
    printf("b64_bad_pad1_rejected={}\n", isErr(zx_crypto::base64Decode("Zm9=", out)));

    // 3. Unpadded URL-safe Base64
    *u8 raw3 = allocZeroed<u8>(3);
    raw3[0] = 0xfb; raw3[1] = 0xff; raw3[2] = 0xfe;
    match zx_crypto::base64UrlEncodeNoPad(sliceFromParts<u8>(raw3, 3), enc) {
        Ok(n) => { printf("b64url={}\n", str_from_parts(encRaw, n)); },
        Err(e) => { return 3; },
    }
    printf("b64url_pad_rejected={}\n", isErr(zx_crypto::base64UrlDecodeNoPad("Zg==", out)));
    free(raw3);
    free(encRaw);
    free(outRaw);
    return 0;
}
```

Expected output:

```text
hex_len=3 b0=10 b2=255
hex_odd_rejected=true
hex_ws_rejected=true
b64=Zm9vYmFy
b64_bad_pad2_rejected=true
b64_bad_pad1_rejected=true
b64url=-__-
b64url_pad_rejected=true
```

---

## Step 3: RFC 4231 HMAC-SHA256 and Constant-Time Verification

Never verify a MAC with early-exit `==`; use `ctEqual` to XOR-accumulate across equal-length slices. When a key exceeds the hash block size (`SHA256_BLOCK_SIZE = 64` or `SHA512_BLOCK_SIZE = 128`), RFC 2104 / RFC 4231 hash the key first before applying `ipad`/`opad`, which `zx-crypto` handles automatically.

```zynx
// requires-pkg: zx-crypto
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "zx-crypto" as zx_crypto;

fn main() => int {
    // RFC 4231 Case 2
    str expectedC2 = "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843";
    match zx_crypto::hmacSha256Hex("Jefe", "what do ya want for nothing?") {
        Ok(mac) => {
            printf("rfc4231_c2={}\n", mac == expectedC2);
            str_free(mac);
        },
        Err(e) => { return 1; },
    }

    // RFC 4231 Case 6 (131-byte key > SHA256_BLOCK_SIZE = 64)
    *u8 longKey = allocZeroed<u8>(131);
    int i = 0;
    while i < 131 { longKey[i] = 0xaa; i += 1; }
    *u8 tagBuf = allocZeroed<u8>(32);
    *u8 expBuf = allocZeroed<u8>(32);
    []u8 tag = sliceFromParts<u8>(tagBuf, 32);
    []u8 exp = sliceFromParts<u8>(expBuf, 32);
    str msg6 = "Test Using Larger Than Block-Size Key - Hash Key First";
    zx_crypto::hmacSha256(sliceFromParts<u8>(longKey, 131), sliceFromParts<u8>(msg6.ptr, msg6.len), tag);
    zx_crypto::hexDecode("60e431591ee0b67f0d8a26aacbf5b77f8e0bc6213728c5140546040f0ee37f54", exp);
    printf("rfc4231_c6_ct={}\n", zx_crypto::ctEqual(tag, exp));

    // A 1-bit flip or length mismatch both return false
    tagBuf[0] = (tagBuf[0] ^ 1) as u8;
    printf("ct_tampered={}\n", zx_crypto::ctEqual(tag, exp));
    printf("ct_len_diff={}\n", zx_crypto::ctEqual(sliceFromParts<u8>(tagBuf, 31), exp));

    zx_crypto::secureZero(sliceFromParts<u8>(longKey, 131));
    free(longKey); free(tagBuf); free(expBuf);
    return 0;
}
```

Expected output:

```text
rfc4231_c2=true
rfc4231_c6_ct=true
ct_tampered=false
ct_len_diff=false
```

---

## Beginner Pitfalls

| Common Mistake | Risk / Consequence | Fix |
| --- | --- | --- |
| Forgetting `str_free` on `*Hex` results | `sha256Hex` / `sha512Hex` / `hmac*Hex` leak heap strings | Call `str_free(s)` inside every `Ok(s)` branch |
| Feeding data after `finalizeInto` without `reset()` | Returns `CryptoError::AlreadyFinalized` | Call `reset()` before reusing a `Sha256` / `Sha512` instance |
| Passing whitespace, padding, or odd lengths to strict codecs | `hexDecode` / `base64Decode` / `base64UrlDecodeNoPad` return `InvalidEncoding` | Canonicalize input first; strip `=` for Base64URL and ensure canonical trailing bits |
| Comparing MAC bytes or hex tags with `==` | Early exit leaks timing information | Use `ctEqual` across equal-length raw tag slices |
| Freeing key buffers without zeroing | Sensitive key material remains in heap memory | Call `secureZero` before `free` |

---

## Basic Exercise

1. **Beginner (Streaming SHA-512)**: Rewrite Step 1 to use `Sha512`, feeding `"abcd"`, `"bcde"`, and `"f"` across three calls, and verify it matches one-shot `sha512Hex("abcdef")`.
   <details><summary>Hint</summary>Allocate `SHA512_DIGEST_SIZE` (64 bytes) for the digest and 128 bytes for the hex buffer; call `str_free` on the one-shot result.</details>

---

## Cheat Sheet

| Area | APIs | Key Notes |
| --- | --- | --- |
| **One-shot hashing** | `sha256` / `sha256Hex` / `sha512` / `sha512Hex` | `*Hex` allocates a heap `str`; always call `str_free` |
| **Streaming hashing (RAII)** | `Sha256` / `Sha512` (`update` / `updateStr` / `finalizeInto` / `reset`) | Must call `reset()` before reuse or `AlreadyFinalized` is returned |
| **Strict codecs** | `hexEncode` / `hexDecode` / `base64Encode` / `base64Decode` / `base64UrlEncodeNoPad` / `base64UrlDecodeNoPad` | Zero-allocation, caller-buffered; rejects whitespace and non-canonical padding |
| **HMAC & helpers** | `hmacSha256` / `hmacSha256Hex` / `ctEqual` / `secureZero` | Keys > block size are hashed first; verify tags with `ctEqual` |
| **Size constants** | `SHA256_DIGEST_SIZE` (`32`) / `SHA256_BLOCK_SIZE` (`64`) / `SHA512_DIGEST_SIZE` (`64`) / `SHA512_BLOCK_SIZE` (`128`) | See [Overview & API Reference](index.md) for all constants and `CryptoError` variants |

Next step: [Advanced Recipes: `PBKDF2` → `HKDF`, ChaCha20-Poly1305 AEAD & Password Envelope (`advanced.md`)](advanced.md)
