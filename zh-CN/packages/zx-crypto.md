# `zx-crypto`（`0.1.0`）实战教程

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.6.0`（正式版）** · 形态：单文件 `.zp` · 隐式 `std/` 依赖：`std/entropy`、`std/mem`、`std/result`、`std/sync` · Tier 1（Windows x64 / Linux x64 静态 ELF64 / macOS ARM64）

> **安全声明**：`zx-crypto` `0.1.0` 为纯 Zynx、零外部依赖的参考实现，**尚未经过独立第三方密码学安全审计**。`ctEqual` 与 `secureZero` 表达常量时间比较与敏感内存清零意图；当前 Zynx 无激进死存储消除优化器，未来更强优化后端将需要显式编译器屏障或 volatile 写入原语。

## 前置条件与两种导入方式

- 已安装 `Zynx >= 0.6.0` 工具链（含 `zynxc` 与 `std/`）。
- 已获取 `zx-crypto-0.1.0.zp`（或本地包目录中的 `zx-crypto.zp`）。

**方式一：通过 `zxpkg import` 引入项目**（推荐用于业务工程，校验 SHA-256）：

```text
zxpkg import zx-crypto-0.1.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
```

**方式二：通过 `zynxc -L <包目录>` 直接构建**（推荐用于本地实验与教学验证）：

```text
zynxc build main.zx --std-dir <std目录> -L <包含 zx-crypto.zp 的目录> -o app.exe
```

代码中使用 `import "zx-crypto" as zx_crypto;` 引入。以下每个代码块都带有 `// requires-pkg: zx-crypto`，可直接由编译与运行脚本验证。从 `v0.5.0` 迁出的映射关系见 [从 `v0.5.0` 迁移至 `v0.6.0`](../reference/v05-to-v06-migration.md)。

---

## 第 1 步：一次性与流式 SHA-256 / SHA-512 哈希

短字符串可以直接调用 `sha256Hex` / `sha512Hex`，但它们返回的 `str` 是堆上分配的，用完必须 `str_free`。对于分块到达的数据（如文件或网络流），使用带 RAII 析构函数的 `Sha256` / `Sha512`：

- `finalizeInto` 会清零内部状态并置位完成标志；
- 在未调用 `reset()` 前再次 `update*` 或 `finalizeInto*`，会返回 `CryptoError::AlreadyFinalized`；
- 调用 `reset()` 可安全复用同一实例。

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

    // 流式哈希：分片投喂 + AlreadyFinalized 防护 + reset 复用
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

预计输出：

```text
sha256_ok=true
sha512_len=128
stream_match=true
already_finalized=true
reset_match=true
```

---

## 第 2 步：严格 Hex / Base64 / Base64URL 编解码

密码学边界最常见的解析漏洞来自宽松解码器。`zx-crypto` 的六个编解码函数全部采用**零分配、调用方提供缓冲、严格校验**策略：

- `hexDecode` 接受大小写 `0-9a-fA-F`，但拒绝奇数长度、任何空白字符及非法字符。
- `base64Decode`（RFC 4648 标准填充 `=`）拒绝空白、非末尾 `=` 以及非规范填充位（例如 `"Zh=="` 的低 4 位非零、`"Zm9="` 的低 2 位非零）。
- `base64UrlDecodeNoPad` 使用 `-` / `_` 且**禁止** `=` 填充，同时拒绝 `len % 4 == 1` 与非规范尾位。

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

    // 1. Hex 严格解码
    match zx_crypto::hexDecode("0a0Bff", out) {
        Ok(n) => { printf("hex_len={} b0={} b2={}\n", n, outRaw[0] as int, outRaw[2] as int); },
        Err(e) => { return 1; },
    }
    printf("hex_odd_rejected={}\n", isErr(zx_crypto::hexDecode("0a0", out)));
    printf("hex_ws_rejected={}\n", isErr(zx_crypto::hexDecode("0a 0b", out)));

    // 2. 标准 Base64 与非规范填充位拒绝
    str foobar = "foobar";
    match zx_crypto::base64Encode(sliceFromParts<u8>(foobar.ptr, 6), enc) {
        Ok(n) => { printf("b64={}\n", str_from_parts(encRaw, n)); },
        Err(e) => { return 2; },
    }
    printf("b64_bad_pad2_rejected={}\n", isErr(zx_crypto::base64Decode("Zh==", out)));
    printf("b64_bad_pad1_rejected={}\n", isErr(zx_crypto::base64Decode("Zm9=", out)));

    // 3. URL 安全无填充 Base64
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

预计输出：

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

## 第 3 步：HMAC-SHA256 与常量时间校验

验证消息认证码（MAC）时**绝不能**用 `==` 提前短路退出，而应使用 `ctEqual` 对两个等长字节切片做异或累积比较。另外，当密钥长度超过哈希块大小（`SHA256_BLOCK_SIZE = 64` 或 `SHA512_BLOCK_SIZE = 128`）时，RFC 2104 / RFC 4231 规定先对密钥哈希再填充 `ipad`/`opad`，`zx-crypto` 已自动处理。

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

    // RFC 4231 Case 6（密钥 131 字节 > SHA256_BLOCK_SIZE = 64）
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

    // 翻转 1 比特与长度不匹配都返回 false
    tagBuf[0] = (tagBuf[0] ^ 1) as u8;
    printf("ct_tampered={}\n", zx_crypto::ctEqual(tag, exp));
    printf("ct_len_diff={}\n", zx_crypto::ctEqual(sliceFromParts<u8>(tagBuf, 31), exp));

    zx_crypto::secureZero(sliceFromParts<u8>(longKey, 131));
    free(longKey); free(tagBuf); free(expBuf);
    return 0;
}
```

预计输出：

```text
rfc4231_c2=true
rfc4231_c6_ct=true
ct_tampered=false
ct_len_diff=false
```

---

## 第 4 步：KDF 密钥派生链（`PBKDF2` → `HKDF` 域分离）

口令熵较低，不能直接用作对称加密密钥。推荐组合方式为：

1. 用 **`pbkdf2HmacSha256`**（RFC 8018）加盐、多轮拉伸得到主密钥 `masterKey`；
2. 用 **`hkdfSha256`**（RFC 5869）通过不同 `info` 标签（如 `"enc"` 与 `"mac"`）派生互不相关的子密钥，杜绝跨用途密钥复用；
3. 注意 `hkdfSha256Expand` 上限为 `255 * 32 = 8160` 字节，超限返回 `CryptoError::InvalidInput`。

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

    // 1. 口令拉伸（RFC 8018 向量：4096 轮）
    zx_crypto::pbkdf2HmacSha256(sliceFromParts<u8>(pw.ptr, pw.len), sliceFromParts<u8>(salt.ptr, salt.len), 4096, mk);
    *u8 expBuf = allocZeroed<u8>(32);
    []u8 expMk = sliceFromParts<u8>(expBuf, 32);
    zx_crypto::hexDecode("c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a", expMk);
    printf("pbkdf2_4096={}\n", zx_crypto::ctEqual(mk, expMk));

    // 2. HKDF 域分离派生独立加密密钥与 MAC 密钥
    []u8 empty = sliceFromParts<u8>(null, 0);
    str infoEnc = "enc";
    str infoMac = "mac";
    zx_crypto::hkdfSha256(empty, mk, sliceFromParts<u8>(infoEnc.ptr, infoEnc.len), encKey);
    zx_crypto::hkdfSha256(empty, mk, sliceFromParts<u8>(infoMac.ptr, infoMac.len), macKey);
    printf("subkeys_distinct={}\n", !zx_crypto::ctEqual(encKey, macKey));

    // 3. 超过 8160 字节（255 * 32）的 Expand 请求将被拒绝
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

预计输出：

```text
pbkdf2_4096=true
subkeys_distinct=true
hkdf_overflow_rejected=true
```

---

## 第 5 步：RFC 8439 ChaCha20-Poly1305 AEAD 密封与解封

AEAD 同时提供机密性与完整性保护（含附加认证数据 AAD，如协议版本或记录 ID）。优先使用 `chacha20Poly1305SealRandomNonce`，由 OS CSPRNG 自动生成 12 字节 Nonce。

解封认证失败（`CryptoError::AuthFailed`）时有两种重要语义：
- **非重叠输出缓冲**：`outPlaintext` 保持完全不被改写（不会吐出未认证明文）。
- **原地解密（`outPlaintext` 与 `ciphertext` 重叠）**：失败时会立即调用 `secureZeroRaw` 将缓冲清零。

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

    // 1. 随机 Nonce 密封 + 正常解封
    zx_crypto::chacha20Poly1305SealRandomNonce(key, aad, pt, ct, nonce, tag);
    bool openOk = match zx_crypto::chacha20Poly1305Open(key, nonce, aad, ct, tag, out) {
        Ok(n) => zx_crypto::ctEqual(out, pt),
        Err(e) => false,
    };
    printf("open_ok={}\n", openOk);

    // 2. 篡改 Tag：非重叠输出缓冲保持原样（0xAA）
    int i = 0;
    while i < ptStr.len { outBuf[i] = 0xAA; i += 1; }
    tagBuf[0] = (tagBuf[0] ^ 1) as u8;
    bool nonOverlapSafe = match zx_crypto::chacha20Poly1305Open(key, nonce, aad, ct, tag, out) {
        Ok(n) => false,
        Err(e) => match e { AuthFailed => outBuf[0] == 0xAA, _ => false },
    };
    printf("non_overlap_untouched={}\n", nonOverlapSafe);

    // 3. 篡改 Tag：原地解封失败时输出缓冲被自动清零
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

预计输出：

```text
open_ok=true
non_overlap_untouched=true
inplace_zeroed=true
```

---

## 综合实战：口令信封加密（完整可运行）

将前五步串联为一个完整的端到端信封格式：`salt(16) || nonce(12) || tag(16) || mac(32) || ct(N)`，外层用 `base64UrlEncodeNoPad` 编码为 URL 安全字符串；解封时反向解码、重派生子密钥、先 `ctEqual` 校验信封 MAC、再 AEAD 解封，最后对所有密钥与敏感缓冲执行 `secureZero`。

> 演示中 `iterations = 1000` 便于快速执行；生产环境应结合目标硬件延迟预算显著提高迭代次数。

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

    // 密封端：随机盐 -> PBKDF2 -> HKDF("enc"/"mac") -> AEAD -> HMAC -> Base64URL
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

    // 解封端：Base64URL 解码 -> 重派生 -> ctEqual 验 MAC -> AEAD Open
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

预计输出：

```text
b64_ok=true mac_ok=true roundtrip_ok=true
```

---

## 安全边界与常见错误

| 常见错误 | 风险 / 后果 | 正确做法 |
| --- | --- | --- |
| 复用 `(key, nonce)` | 破坏 ChaCha20 机密性并暴露 Poly1305 一次性密钥 | 优先使用 `chacha20Poly1305SealRandomNonce`，或在单写者下使用严格递增计数器 |
| 用 `std/rand::Rng` 生成密钥或盐 | 伪随机序列可预测 | 使用 `randomBytes` / `std/entropy`（OS CSPRNG），详见 [04 随机数与密码学任务配方](../guides/04-crypto-and-random-recipes.md) |
| 用 `==` 比较 MAC / Tag | 提前退出带来时序侧信道风险 | 使用 `ctEqual`；并知悉其与 `secureZero` 当前表达意图，未来优化后端需显式屏障 |
| 忽略 `MAX_CHACHA20_BYTES` | `274877906816` 字节上限防 32 位计数器回绕 | 大文件请分帧加密，每帧独立 Nonce 与带帧号的 AAD |
| 忘记 `str_free` | `sha256Hex` / `sha512Hex` / `hmac*Hex` / `randomHex` 泄漏堆内存 | 在 `Ok(s)` 分支使用完立即 `str_free(s)` |
| 误解 `secureZero` 保障范围 | 未来激进死存储消除后端可能删去纯写入循环 | 密钥生命周期结束后始终调用，并关注后续版本编译器屏障原语 |

<details>
<summary>内部实现与标准映射（RFC / FIPS 与常量）</summary>

| 组件 | 对齐标准 | 实现要点 |
| --- | --- | --- |
| `Sha256` / `Sha512` | FIPS 180-4 | 线程安全惰性初始化常量表；SHA-512 维护 128 位位计数与 64 位逻辑右移 |
| `hmacSha256` / `hmacSha512` | RFC 2104 / RFC 4231 | 密钥超块长时先哈希，结束前清零 `kblk`/`ipad`/`opad`/`innerDig` |
| `hkdfSha256` | RFC 5869 | 空盐自动替换为 32 字节全零盐；`Expand` 上限 `255 * 32 = 8160` 字节 |
| `pbkdf2HmacSha256` | RFC 8018 §5.2 | 每块结束清零中间缓冲 `sblk`/`uBuf`/`tBuf`/`nextBuf` |
| `ChaCha20-Poly1305` | RFC 8439 | Radix-26 Poly1305 实现（无需 128 位乘法，单次乘积 `< 2^58`） |

公开常量：`SHA256_DIGEST_SIZE` (`32`)、`SHA256_BLOCK_SIZE` (`64`)、`SHA512_DIGEST_SIZE` (`64`)、`SHA512_BLOCK_SIZE` (`128`)、`CHACHA20_KEY_SIZE` (`32`)、`CHACHA20_NONCE_SIZE` (`12`)、`CHACHA20_BLOCK_SIZE` (`64`)、`POLY1305_TAG_SIZE` (`16`)、`MAX_CHACHA20_BYTES` (`274877906816`)。

</details>

---

## 分级练习

1. **入门（流式 SHA-512）**：将第 1 步改写为使用 `Sha512`，分三片喂入 `"abcd"`、`"bcde"`、`"f"`，验证与一次性 `sha512Hex("abcdef")` 一致。
   <details><summary>提示</summary>缓冲区需分配 `SHA512_DIGEST_SIZE`（64 字节）与 `128` 字节 Hex 输出，并在 `Ok` 分支 `str_free` 一次性字符串。</details>
2. **进阶（AAD 绑定校验）**：在第 5 步中保持密文与 Tag 不变，仅修改 `aad` 的一个字节后调用 `chacha20Poly1305Open`，断言返回 `CryptoError::AuthFailed`。
   <details><summary>提示</summary>Poly1305 标签覆盖 `AAD || pad16 || CT || pad16 || len(AAD) || len(CT)`，任一比特变化都会认证失败。</details>
3. **挑战（分帧文件加密协议）**：在综合实战基础上增加 4 字节小端帧序号 `frameIdx`，将 `"env:v1:" + frameIdx` 作为 AAD 并对每帧使用独立 `chacha20Poly1305SealRandomNonce`，验证重排两帧后无法通过解封。
   <details><summary>提示</summary>AAD 绑定帧序号可以阻止攻击者调换或丢弃密文帧；可同时将总帧数写入末帧 AAD 以防截断。</details>

---

## 完整 API 速查

**`CryptoError`（10 个变体）**：`InvalidInput`、`InvalidKeyLength`、`InvalidNonceLength`、`InvalidEncoding`、`BufferTooSmall`、`AlreadyFinalized`、`AuthFailed`、`RngUnavailable`、`RngFailed`、`OutOfMemory`。

| 分类 | 函数 / 类 |
| --- | --- |
| **安全辅助** | `ctEqual`、`ctEqualRaw`、`secureZero`、`secureZeroRaw` |
| **严格编解码** | `hexEncode`、`hexDecode`、`base64Encode`、`base64Decode`、`base64UrlEncodeNoPad`、`base64UrlDecodeNoPad` |
| **OS CSPRNG** | `rngBackendName`、`randomBytes`、`randomBytesRaw`、`randomBytesOrPanic`、`randomU64`、`randomHex` |
| **哈希** | `Sha256`、`Sha512`（`update`/`updateRaw`/`updateStr`/`finalizeInto`/`finalizeIntoRaw`/`reset`）、`sha256`/`sha256Raw`/`sha256Hex`、`sha512`/`sha512Raw`/`sha512Hex` |
| **MAC / KDF** | `hmacSha256`/`hmacSha256Raw`/`hmacSha256Hex`、`hmacSha512`/`hmacSha512Raw`/`hmacSha512Hex`、`hkdfSha256Extract`/`hkdfSha256ExtractRaw`、`hkdfSha256Expand`/`hkdfSha256ExpandRaw`、`hkdfSha256`、`pbkdf2HmacSha256`/`pbkdf2HmacSha256Raw` |
| **AEAD** | `chacha20BlockRaw`、`chacha20Xor`/`chacha20XorRaw`、`poly1305Raw`、`chacha20Poly1305Seal`/`chacha20Poly1305SealRaw`、`chacha20Poly1305SealRandomNonce`、`chacha20Poly1305Open`/`chacha20Poly1305OpenRaw` |

下一步：[zx-matrix（0.2.0）实战教程](zx-matrix.md)
