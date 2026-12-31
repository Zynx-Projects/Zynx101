# `zx-crypto` Advanced Recipes: KDF, AEAD & Password Envelope

Prerequisite: [Basics Tutorial](basics.md) · Back to [Overview & API Reference](index.md)

## Prerequisites

- Completed [Basics Tutorial](basics.md) (streaming hashes, strict codecs, HMAC, `ctEqual` / `secureZero`).
- Every Zynx code block below carries `// requires-pkg: zx-crypto` and runs directly on `Zynx >= 0.6.0`. See [Overview & API Reference](index.md) for all constants, `CryptoError` variants, and RFC/FIPS mapping.

---

## Step 4: KDF Chain (`PBKDF2` → `HKDF` Domain Separation)

Low-entropy passwords should never be used directly as AEAD keys. Chain two standard KDFs:

1. Stretch the password with **`pbkdf2HmacSha256`** (RFC 8018) and a unique salt to produce `masterKey`;
2. Expand independent subkeys via **`hkdfSha256`** (RFC 5869) using distinct `info` labels (`"enc"` vs `"mac"`) to enforce domain separation;
3. Note that `hkdfSha256Expand` caps output at `255 * 32 = 8160` bytes and returns `CryptoError::InvalidInput` beyond that limit.

```zynx
// requires-pkg: zx-crypto
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "zx-crypto" as zx_crypto;

fn main() => int {
    str pw = "password";
    str salt = "salt";
    *u8 mkBuf = allocZeroed<u8>(32);
    *u8 encBuf = allocZeroed<u8>(32);
    *u8 macBuf = allocZeroed<u8>(32);
    []u8 mk = sliceFromParts<u8>(mkBuf, 32);
    []u8 encKey = sliceFromParts<u8>(encBuf, 32);
    []u8 macKey = sliceFromParts<u8>(macBuf, 32);

    // 1. Password stretching (RFC 8018 test vector: 4096 iterations)
    zx_crypto::pbkdf2HmacSha256(sliceFromParts<u8>(pw.ptr, pw.len), sliceFromParts<u8>(salt.ptr, salt.len), 4096, mk);
    *u8 expBuf = allocZeroed<u8>(32);
    []u8 expMk = sliceFromParts<u8>(expBuf, 32);
    zx_crypto::hexDecode("c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a", expMk);
    printf("pbkdf2_4096={}\n", zx_crypto::ctEqual(mk, expMk));

    // 2. Domain-separated HKDF subkeys
    []u8 empty = sliceFromParts<u8>(null, 0);
    str infoEnc = "enc";
    str infoMac = "mac";
    zx_crypto::hkdfSha256(empty, mk, sliceFromParts<u8>(infoEnc.ptr, infoEnc.len), encKey);
    zx_crypto::hkdfSha256(empty, mk, sliceFromParts<u8>(infoMac.ptr, infoMac.len), macKey);
    printf("subkeys_distinct={}\n", !zx_crypto::ctEqual(encKey, macKey));

    // 3. Expand > 8160 bytes (255 * 32) is rejected
    *u8 bigBuf = alloc(8161);
    bool overflowErr = match zx_crypto::hkdfSha256Expand(mk, empty, sliceFromParts<u8>(bigBuf, 8161)) {
        Ok(n) => false,
        Err(e) => match e { InvalidInput => true, _ => false },
    };
    printf("hkdf_overflow_rejected={}\n", overflowErr);
    free(bigBuf);

    zx_crypto::secureZero(mk);
    zx_crypto::secureZero(encKey);
    zx_crypto::secureZero(macKey);
    free(mkBuf); free(encBuf); free(macBuf); free(expBuf);
    return 0;
}
```

Expected output:

```text
pbkdf2_4096=true
subkeys_distinct=true
hkdf_overflow_rejected=true
```

---

## Step 5: RFC 8439 ChaCha20-Poly1305 AEAD Seal & Open

AEAD protects both confidentiality and integrity, including associated authenticated data (AAD, such as a version or record ID). Prefer `chacha20Poly1305SealRandomNonce`, which draws a fresh 12-byte nonce from the OS CSPRNG.

On `CryptoError::AuthFailed`, output behavior depends on aliasing:
- **Non-overlapping output**: `outPlaintext` is left untouched (no unauthenticated plaintext is ever written).
- **In-place decryption (`outPlaintext` aliases `ciphertext`)**: the buffer is immediately wiped via `secureZeroRaw`.

```zynx
// requires-pkg: zx-crypto
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "zx-crypto" as zx_crypto;

fn main() => int {
    *u8 keyBuf = allocZeroed<u8>(zx_crypto::CHACHA20_KEY_SIZE);
    *u8 nonceBuf = allocZeroed<u8>(zx_crypto::CHACHA20_NONCE_SIZE);
    *u8 tagBuf = allocZeroed<u8>(zx_crypto::POLY1305_TAG_SIZE);
    []u8 key = sliceFromParts<u8>(keyBuf, 32);
    []u8 nonce = sliceFromParts<u8>(nonceBuf, 12);
    []u8 tag = sliceFromParts<u8>(tagBuf, 16);

    match zx_crypto::randomBytes(key) {
        Ok(n) => {},
        Err(e) => { return 1; },
    }
    str aadStr = "doc-id:42";
    str ptStr = "hello authenticated encryption";
    []u8 aad = sliceFromParts<u8>(aadStr.ptr, aadStr.len);
    []u8 pt = sliceFromParts<u8>(ptStr.ptr, ptStr.len);
    *u8 ctBuf = allocZeroed<u8>(ptStr.len);
    *u8 outBuf = allocZeroed<u8>(ptStr.len);
    []u8 ct = sliceFromParts<u8>(ctBuf, ptStr.len);
    []u8 out = sliceFromParts<u8>(outBuf, ptStr.len);

    // 1. Seal with random nonce and open
    zx_crypto::chacha20Poly1305SealRandomNonce(key, aad, pt, ct, nonce, tag);
    bool openOk = match zx_crypto::chacha20Poly1305Open(key, nonce, aad, ct, tag, out) {
        Ok(n) => zx_crypto::ctEqual(out, pt),
        Err(e) => false,
    };
    printf("open_ok={}\n", openOk);

    // 2. Tampered tag: non-overlapping outBuf stays untouched (0xAA)
    int i = 0;
    while i < ptStr.len { outBuf[i] = 0xAA; i += 1; }
    tagBuf[0] = (tagBuf[0] ^ 1) as u8;
    bool nonOverlapSafe = match zx_crypto::chacha20Poly1305Open(key, nonce, aad, ct, tag, out) {
        Ok(n) => false,
        Err(e) => match e { AuthFailed => outBuf[0] == 0xAA, _ => false },
    };
    printf("non_overlap_untouched={}\n", nonOverlapSafe);

    // 3. Tampered tag: in-place Open zeroizes the output buffer
    bool inplaceZeroed = match zx_crypto::chacha20Poly1305Open(key, nonce, aad, ct, tag, ct) {
        Ok(n) => false,
        Err(e) => match e { AuthFailed => ctBuf[0] == 0 && ctBuf[ptStr.len - 1] == 0, _ => false },
    };
    printf("inplace_zeroed={}\n", inplaceZeroed);

    zx_crypto::secureZero(key);
    zx_crypto::secureZero(out);
    free(keyBuf); free(nonceBuf); free(tagBuf); free(ctBuf); free(outBuf);
    return 0;
}
```

Expected output:

```text
open_ok=true
non_overlap_untouched=true
inplace_zeroed=true
```

---

## Capstone Mini-Project: Password Envelope Encryption

This runnable end-to-end envelope packs `salt(16) || nonce(12) || tag(16) || mac(32) || ct(N)`, encodes it with `base64UrlEncodeNoPad`, then reverses the pipeline: strict decode, re-derive keys, verify the envelope MAC with `ctEqual`, AEAD open, and wipe every key and plaintext buffer via `secureZero`.

> The demo uses `iterations = 1000` so tests finish quickly; raise the iteration count substantially in production based on your hardware latency budget.

```zynx
// requires-pkg: zx-crypto
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "zx-crypto" as zx_crypto;

fn main() => int {
    str passphrase = "example-demo-passphrase";
    str aadStr = "env:v1:invoice";
    str secret = "total=4200 USD";
    int ptLen = secret.len;
    int saltLen = 16;
    int headerLen = saltLen + 12 + 16 + 32;
    int envLen = headerLen + ptLen;

    *u8 envRaw = allocZeroed<u8>(envLen);
    *u8 mkRaw = allocZeroed<u8>(32);
    *u8 encRaw = allocZeroed<u8>(32);
    *u8 macRaw = allocZeroed<u8>(32);
    []u8 salt = sliceFromParts<u8>(&envRaw[0], 16);
    []u8 nonce = sliceFromParts<u8>(&envRaw[16], 12);
    []u8 tag = sliceFromParts<u8>(&envRaw[28], 16);
    []u8 mac = sliceFromParts<u8>(&envRaw[44], 32);
    []u8 ct = sliceFromParts<u8>(&envRaw[headerLen], ptLen);
    []u8 pw = sliceFromParts<u8>(passphrase.ptr, passphrase.len);
    []u8 aad = sliceFromParts<u8>(aadStr.ptr, aadStr.len);
    []u8 pt = sliceFromParts<u8>(secret.ptr, ptLen);
    []u8 mk = sliceFromParts<u8>(mkRaw, 32);
    []u8 encKey = sliceFromParts<u8>(encRaw, 32);
    []u8 macKey = sliceFromParts<u8>(macRaw, 32);

    // Seal: random salt -> PBKDF2 -> HKDF("enc"/"mac") -> AEAD -> HMAC -> Base64URL
    zx_crypto::randomBytes(salt);
    zx_crypto::pbkdf2HmacSha256(pw, salt, 1000, mk);
    str infoEnc = "envelope:v1:enc";
    str infoMac = "envelope:v1:mac";
    zx_crypto::hkdfSha256(salt, mk, sliceFromParts<u8>(infoEnc.ptr, infoEnc.len), encKey);
    zx_crypto::hkdfSha256(salt, mk, sliceFromParts<u8>(infoMac.ptr, infoMac.len), macKey);
    zx_crypto::chacha20Poly1305SealRandomNonce(encKey, aad, pt, ct, nonce, tag);
    zx_crypto::hmacSha256(macKey, ct, mac);

    *u8 b64Raw = allocZeroed<u8>(((envLen + 2) / 3) * 4);
    []u8 b64Buf = sliceFromParts<u8>(b64Raw, ((envLen + 2) / 3) * 4);
    int b64Len = match zx_crypto::base64UrlEncodeNoPad(sliceFromParts<u8>(envRaw, envLen), b64Buf) {
        Ok(n) => n,
        Err(e) => { return 1; },
    };
    zx_crypto::secureZero(mk); zx_crypto::secureZero(encKey); zx_crypto::secureZero(macKey);

    // Open: Base64URL decode -> re-derive -> ctEqual MAC check -> AEAD Open
    *u8 decRaw = allocZeroed<u8>(envLen + 4);
    []u8 decBuf = sliceFromParts<u8>(decRaw, envLen + 4);
    int decLen = match zx_crypto::base64UrlDecodeNoPad(str_from_parts(b64Raw, b64Len), decBuf) {
        Ok(n) => n,
        Err(e) => { return 2; },
    };
    []u8 dSalt = sliceFromParts<u8>(&decRaw[0], 16);
    []u8 dNonce = sliceFromParts<u8>(&decRaw[16], 12);
    []u8 dTag = sliceFromParts<u8>(&decRaw[28], 16);
    []u8 dMac = sliceFromParts<u8>(&decRaw[44], 32);
    []u8 dCt = sliceFromParts<u8>(&decRaw[headerLen], decLen - headerLen);
    *u8 calcMacRaw = allocZeroed<u8>(32);
    *u8 outPtRaw = allocZeroed<u8>(decLen - headerLen);
    []u8 calcMac = sliceFromParts<u8>(calcMacRaw, 32);
    []u8 outPt = sliceFromParts<u8>(outPtRaw, decLen - headerLen);

    zx_crypto::pbkdf2HmacSha256(pw, dSalt, 1000, mk);
    zx_crypto::hkdfSha256(dSalt, mk, sliceFromParts<u8>(infoEnc.ptr, infoEnc.len), encKey);
    zx_crypto::hkdfSha256(dSalt, mk, sliceFromParts<u8>(infoMac.ptr, infoMac.len), macKey);
    zx_crypto::hmacSha256(macKey, dCt, calcMac);
    bool macOk = zx_crypto::ctEqual(calcMac, dMac);
    bool ptOk = macOk && match zx_crypto::chacha20Poly1305Open(encKey, dNonce, aad, dCt, dTag, outPt) {
        Ok(n) => zx_crypto::ctEqual(outPt, pt),
        Err(e) => false,
    };
    printf("b64_ok={} mac_ok={} roundtrip_ok={}\n", b64Len > 0, macOk, ptOk);

    zx_crypto::secureZero(mk); zx_crypto::secureZero(encKey); zx_crypto::secureZero(macKey);
    zx_crypto::secureZero(calcMac); zx_crypto::secureZero(outPt);
    free(envRaw); free(mkRaw); free(encRaw); free(macRaw);
    free(b64Raw); free(decRaw); free(calcMacRaw); free(outPtRaw);
    return 0;
}
```

Expected output:

```text
b64_ok=true mac_ok=true roundtrip_ok=true
```

---

## Security Boundaries and Common Mistakes

| Common Mistake | Risk / Consequence | Fix |
| --- | --- | --- |
| Reusing `(key, nonce)` | Breaks ChaCha20 confidentiality and exposes the Poly1305 one-time key | Use `chacha20Poly1305SealRandomNonce`, or a strictly monotonic counter under a single writer |
| Generating keys or salts with `std/math/rand::Rng` | Predictable PRNG output | Use `randomBytes` / `std/math/entropy` (OS CSPRNG); see [04 Randomness & Cryptography Recipes](../../guides/04-crypto-and-random-recipes.md) |
| Comparing MACs / tags with `==` | Early exit leaks timing information | Use `ctEqual`; note both `ctEqual` and `secureZero` express intent until future optimizing backends add explicit barriers |
| Ignoring `MAX_CHACHA20_BYTES` | `274877906816`-byte limit guards against 32-bit block counter wrap | Chunk large payloads into frames with distinct nonces and frame-indexed AAD |
| Forgetting `str_free` | `sha256Hex` / `sha512Hex` / `hmac*Hex` / `randomHex` leak heap strings | Call `str_free(s)` inside every `Ok(s)` branch |
| Assuming `secureZero` survives dead-store elimination forever | Future optimizing backends could drop plain zeroing writes | Keep calling it at key teardown and watch for compiler-barrier intrinsics in future releases |

---

## Graded Exercises

1. **Intermediate (AAD Binding)**: In Step 5, keep ciphertext and tag intact, flip one byte of `aad`, call `chacha20Poly1305Open`, and assert `CryptoError::AuthFailed`.
   <details><summary>Hint</summary>The Poly1305 tag authenticates `AAD || pad16 || CT || pad16 || len(AAD) || len(CT)`, so any single-bit AAD change fails verification.</details>
2. **Challenge (Framed Stream Encryption)**: Extend the capstone to include a 4-byte little-endian `frameIdx`, bind `"env:v1:" + frameIdx` into AAD, seal each frame with `chacha20Poly1305SealRandomNonce`, and verify swapping two frames fails authentication.
   <details><summary>Hint</summary>Binding the frame index into AAD prevents reordering or dropping frames; include a final-frame marker to block truncation attacks.</details>

---

Next step: [`zx-matrix` (0.2.1) Overview & API Reference](../zx-matrix/index.md)
