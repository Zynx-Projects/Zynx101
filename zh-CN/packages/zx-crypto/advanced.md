# `zx-crypto` 进阶实战：KDF、AEAD 与口令信封加密

前置阅读：[基础教程](basics.md) · 返回 [简介与 API 总览](index.md)

## 前置条件

- 已完成 [基础教程](basics.md)（熟悉流式哈希、严格编解码、HMAC 与 `ctEqual` / `secureZero`）。
- 本页所有代码示例均带有 `// requires-pkg: zx-crypto`，在 `Zynx >= 0.6.0` 下可直接编译运行。完整常量、`CryptoError` 与标准映射见 [简介与 API 总览](index.md)。

---

## 第 4 步：KDF 密钥派生链（`PBKDF2` → `HKDF` 域分离）

口令熵较低，不能直接用作对称加密密钥。推荐组合方式为：

1. 用 **`pbkdf2HmacSha256`**（RFC 8018）加盐、多轮拉伸得到主密钥 `masterKey`；
2. 用 **`hkdfSha256`**（RFC 5869）通过不同 `info` 标签（如 `"enc"` 与 `"mac"`）派生互不相关的子密钥，杜绝跨用途密钥复用；
3. 注意 `hkdfSha256Expand` 上限为 `255 * 32 = 8160` 字节，超限返回 `CryptoError::InvalidInput`。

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
| 用 `std/math/rand::Rng` 生成密钥或盐 | 伪随机序列可预测 | 使用 `randomBytes` / `std/math/entropy`（OS CSPRNG），详见 [04 随机数与密码学任务配方](../../guides/04-crypto-and-random-recipes.md) |
| 用 `==` 比较 MAC / Tag | 提前退出带来时序侧信道风险 | 使用 `ctEqual`；并知悉其与 `secureZero` 当前表达意图，未来优化后端需显式屏障 |
| 忽略 `MAX_CHACHA20_BYTES` | `274877906816` 字节上限防 32 位计数器回绕 | 大文件请分帧加密，每帧独立 Nonce 与带帧号的 AAD |
| 忘记 `str_free` | `sha256Hex` / `sha512Hex` / `hmac*Hex` / `randomHex` 泄漏堆内存 | 在 `Ok(s)` 分支使用完立即 `str_free(s)` |
| 误解 `secureZero` 保障范围 | 未来激进死存储消除后端可能删去纯写入循环 | 密钥生命周期结束后始终调用，并关注后续版本编译器屏障原语 |

---

## 分级练习

1. **进阶（AAD 绑定校验）**：在第 5 步中保持密文与 Tag 不变，仅修改 `aad` 的一个字节后调用 `chacha20Poly1305Open`，断言返回 `CryptoError::AuthFailed`。
   <details><summary>提示</summary>Poly1305 标签覆盖 `AAD || pad16 || CT || pad16 || len(AAD) || len(CT)`，任一比特变化都会认证失败。</details>
2. **挑战（分帧文件加密协议）**：在综合实战基础上增加 4 字节小端帧序号 `frameIdx`，将 `"env:v1:" + frameIdx` 作为 AAD 并对每帧使用独立 `chacha20Poly1305SealRandomNonce`，验证重排两帧后无法通过解封。
   <details><summary>提示</summary>AAD 绑定帧序号可以阻止攻击者调换或丢弃密文帧；可同时将总帧数写入末帧 AAD 以防截断。</details>

---

下一步：[zx-matrix（0.2.1）简介与 API 总览](../zx-matrix/index.md)
