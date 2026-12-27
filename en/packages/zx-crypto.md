# `zx-crypto` (`0.1.0`) Hands-On Tutorial

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.6.0` (stable)** · Layout: single-file `.zp` · Implicit `std/` deps: `std/entropy`, `std/mem`, `std/result`, `std/sync` · Tier 1 (Windows x64 / Linux x64 static ELF64 / macOS ARM64)

> **Security notice**: `zx-crypto` `0.1.0` is a pure-Zynx, zero-dependency reference implementation and has **NOT undergone an independent third-party cryptographic security audit**. `ctEqual` and `secureZero` express constant-time comparison and zeroization intent; Zynx currently has no aggressive dead-store-elimination optimizer, and future optimizing backends will require explicit compiler barriers or volatile store intrinsics.

## Prerequisites and Two Import Paths

- `Zynx >= 0.6.0` toolchain installed (`zynxc` and `std/`).
- `zx-crypto-0.1.0.zp` (or local `zx-crypto.zp` inside your package directory).

**Option 1: `zxpkg import`** (recommended for applications; verifies SHA-256):

```text
zxpkg import zx-crypto-0.1.0.zp --dir my_app --sha256 <64-hex-sha256>
```

**Option 2: `zynxc -L <pkg-dir>`** (recommended for local experiments and testing):

```text
zynxc build main.zx --std-dir <std-dir> -L <dir-containing-zx-crypto.zp> -o app.exe
```

Import the package as `import "zx-crypto" as zx_crypto;`. Every Zynx code block below carries `// requires-pkg: zx-crypto` so automated docs verification compiles and runs it. For migration notes from `v0.5.0`, see [Migrating from `v0.5.0` to `v0.6.0`](../reference/v05-to-v06-migration.md).

---

## Step 1: One-Shot and Streaming SHA-256 / SHA-512

Short strings can use `sha256Hex` / `sha512Hex`, but the returned `str` is heap-owned and must be released with `str_free`. For chunked streams (files, sockets), use the RAII `Sha256` / `Sha512` classes:

- `finalizeInto` wipes internal state and sets the finalized flag;
- calling `update*` or `finalizeInto*` again without `reset()` returns `CryptoError::AlreadyFinalized`;
- calling `reset()` safely reuses the same hasher instance.

```zynx
// requires-pkg: zx-crypto
import "std/console";
import "std/mem";
import "std/result";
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
import "std/console";
import "std/mem";
import "std/result";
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
import "std/console";
import "std/mem";
import "std/result";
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

## Step 4: KDF Chain (`PBKDF2` → `HKDF` Domain Separation)

Low-entropy passwords should never be used directly as AEAD keys. Chain two standard KDFs:

1. Stretch the password with **`pbkdf2HmacSha256`** (RFC 8018) and a unique salt to produce `masterKey`;
2. Expand independent subkeys via **`hkdfSha256`** (RFC 5869) using distinct `info` labels (`"enc"` vs `"mac"`) to enforce domain separation;
3. Note that `hkdfSha256Expand` caps output at `255 * 32 = 8160` bytes and returns `CryptoError::InvalidInput` beyond that limit.

```zynx
// requires-pkg: zx-crypto
import "std/console";
import "std/mem";
import "std/result";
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
import "std/console";
import "std/mem";
import "std/result";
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
import "std/console";
import "std/mem";
import "std/result";
import "zx-crypto" as zx_crypto;

fn main() => int {
    str password = "correct horse battery staple";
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
    []u8 pw = sliceFromParts<u8>(password.ptr, password.len);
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
| Generating keys or salts with `std/rand::Rng` | Predictable PRNG output | Use `randomBytes` / `std/entropy` (OS CSPRNG); see [04 Randomness & Cryptography Recipes](../guides/04-crypto-and-random-recipes.md) |
| Comparing MACs / tags with `==` | Early exit leaks timing information | Use `ctEqual`; note both `ctEqual` and `secureZero` express intent until future optimizing backends add explicit barriers |
| Ignoring `MAX_CHACHA20_BYTES` | `274877906816`-byte limit guards against 32-bit block counter wrap | Chunk large payloads into frames with distinct nonces and frame-indexed AAD |
| Forgetting `str_free` | `sha256Hex` / `sha512Hex` / `hmac*Hex` / `randomHex` leak heap strings | Call `str_free(s)` inside every `Ok(s)` branch |
| Assuming `secureZero` survives dead-store elimination forever | Future optimizing backends could drop plain zeroing writes | Keep calling it at key teardown and watch for compiler-barrier intrinsics in future releases |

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

## Graded Exercises

1. **Beginner (Streaming SHA-512)**: Rewrite Step 1 to use `Sha512`, feeding `"abcd"`, `"bcde"`, and `"f"` across three calls, and verify it matches one-shot `sha512Hex("abcdef")`.
   <details><summary>Hint</summary>Allocate `SHA512_DIGEST_SIZE` (64 bytes) for the digest and 128 bytes for the hex buffer; call `str_free` on the one-shot result.</details>
2. **Intermediate (AAD Binding)**: In Step 5, keep ciphertext and tag intact, flip one byte of `aad`, call `chacha20Poly1305Open`, and assert `CryptoError::AuthFailed`.
   <details><summary>Hint</summary>The Poly1305 tag authenticates `AAD || pad16 || CT || pad16 || len(AAD) || len(CT)`, so any single-bit AAD change fails verification.</details>
3. **Challenge (Framed Stream Encryption)**: Extend the capstone to include a 4-byte little-endian `frameIdx`, bind `"env:v1:" + frameIdx` into AAD, seal each frame with `chacha20Poly1305SealRandomNonce`, and verify swapping two frames fails authentication.
   <details><summary>Hint</summary>Binding the frame index into AAD prevents reordering or dropping frames; include a final-frame marker to block truncation attacks.</details>

---

## Full API Cheat Sheet

**`CryptoError` (10 variants)**: `InvalidInput`, `InvalidKeyLength`, `InvalidNonceLength`, `InvalidEncoding`, `BufferTooSmall`, `AlreadyFinalized`, `AuthFailed`, `RngUnavailable`, `RngFailed`, `OutOfMemory`.

| Area | Functions / Classes |
| --- | --- |
| **Security helpers** | `ctEqual`, `ctEqualRaw`, `secureZero`, `secureZeroRaw` |
| **Strict codecs** | `hexEncode`, `hexDecode`, `base64Encode`, `base64Decode`, `base64UrlEncodeNoPad`, `base64UrlDecodeNoPad` |
| **OS CSPRNG** | `rngBackendName`, `randomBytes`, `randomBytesRaw`, `randomBytesOrPanic`, `randomU64`, `randomHex` |
| **Hashing** | `Sha256`, `Sha512` (`update`/`updateRaw`/`updateStr`/`finalizeInto`/`finalizeIntoRaw`/`reset`), `sha256`/`sha256Raw`/`sha256Hex`, `sha512`/`sha512Raw`/`sha512Hex` |
| **MAC / KDF** | `hmacSha256`/`hmacSha256Raw`/`hmacSha256Hex`, `hmacSha512`/`hmacSha512Raw`/`hmacSha512Hex`, `hkdfSha256Extract`/`hkdfSha256ExtractRaw`, `hkdfSha256Expand`/`hkdfSha256ExpandRaw`, `hkdfSha256`, `pbkdf2HmacSha256`/`pbkdf2HmacSha256Raw` |
| **AEAD** | `chacha20BlockRaw`, `chacha20Xor`/`chacha20XorRaw`, `poly1305Raw`, `chacha20Poly1305Seal`/`chacha20Poly1305SealRaw`, `chacha20Poly1305SealRandomNonce`, `chacha20Poly1305Open`/`chacha20Poly1305OpenRaw` |

Next step: [`zx-matrix` (0.2.0) Hands-On Tutorial](zx-matrix.md)
