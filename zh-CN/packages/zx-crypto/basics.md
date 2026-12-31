# `zx-crypto` 基础教程：哈希、严格编解码与 HMAC

返回 [简介与 API 总览](index.md) · 下一步：[进阶实战](advanced.md)

## 前置条件

- 已安装 `Zynx >= 0.6.0` 工具链，并已通过 `zxpkg import` 或 `zynxc -L` 配置 `zx-crypto` `0.1.0`（完整命令与安全声明见 [简介与 API 总览](index.md)）。
- 源码中使用 `import "zx-crypto" as zx_crypto;` 引入；本页所有代码示例均带有 `// requires-pkg: zx-crypto`，可直接由编译与运行脚本验证。

---

## 第 1 步：一次性与流式 SHA-256 / SHA-512 哈希

短字符串可以直接调用 `sha256Hex` / `sha512Hex`，但它们返回的 `str` 是堆上分配的，用完必须 `str_free`。对于分块到达的数据（如文件或网络流），使用带 RAII 析构函数的 `Sha256` / `Sha512`：

- `finalizeInto` 会清零内部状态并置位完成标志；
- 在未调用 `reset()` 前再次 `update*` 或 `finalizeInto*`，会返回 `CryptoError::AlreadyFinalized`；
- 调用 `reset()` 可安全复用同一实例。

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

## 入门常见陷阱

| 常见错误 | 风险 / 后果 | 正确做法 |
| --- | --- | --- |
| 忘记对 `*Hex` 返回值调用 `str_free` | `sha256Hex` / `sha512Hex` / `hmac*Hex` 泄漏堆内存 | 在 `Ok(s)` 分支使用完立即 `str_free(s)` |
| `finalizeInto` 后未 `reset()` 就继续喂数据 | 返回 `CryptoError::AlreadyFinalized` | 复用 `Sha256` / `Sha512` 实例前先调用 `reset()` |
| 向严格解码器传入空白、填充或奇数长度 | `hexDecode` / `base64Decode` / `base64UrlDecodeNoPad` 返回 `InvalidEncoding` | 预先规范化输入；Base64URL 场景移除 `=` 并校验非规范尾位 |
| 用 `==` 比较 MAC 字节或十六进制标签 | 提前退出带来时序侧信道风险 | 改用 `ctEqual` 比较等长原始摘要切片 |
| 密钥缓冲区释放前未清零 | 敏感密钥材料残留在堆内存中 | 在 `free` 前调用 `secureZero` |

---

## 基础练习

1. **入门（流式 SHA-512）**：将第 1 步改写为使用 `Sha512`，分三片喂入 `"abcd"`、`"bcde"`、`"f"`，验证与一次性 `sha512Hex("abcdef")` 一致。
   <details><summary>提示</summary>缓冲区需分配 `SHA512_DIGEST_SIZE`（64 字节）与 `128` 字节 Hex 输出，并在 `Ok` 分支 `str_free` 一次性字符串。</details>

---

## 本页 API 速查表

| 分类 | API | 关键要点 |
| --- | --- | --- |
| **一次性哈希** | `sha256` / `sha256Hex` / `sha512` / `sha512Hex` | `*Hex` 返回堆分配 `str`，用完必须 `str_free` |
| **流式哈希（RAII）** | `Sha256` / `Sha512`（`update` / `updateStr` / `finalizeInto` / `reset`） | 完成后必须 `reset()` 才能复用；否则返回 `AlreadyFinalized` |
| **严格编解码** | `hexEncode` / `hexDecode` / `base64Encode` / `base64Decode` / `base64UrlEncodeNoPad` / `base64UrlDecodeNoPad` | 零分配、调用方缓冲，拒绝空白与非规范填充位 |
| **HMAC 与辅助** | `hmacSha256` / `hmacSha256Hex` / `ctEqual` / `secureZero` | 超块长密钥自动先哈希；校验标签用 `ctEqual` |
| **常用长度常量** | `SHA256_DIGEST_SIZE` (`32`) / `SHA256_BLOCK_SIZE` (`64`) / `SHA512_DIGEST_SIZE` (`64`) / `SHA512_BLOCK_SIZE` (`128`) | 完整常量与 `CryptoError` 变体见 [简介与 API 总览](index.md) |

下一步：[进阶实战：`PBKDF2` → `HKDF`、ChaCha20-Poly1305 AEAD 与口令信封加密（`advanced.md`）](advanced.md)
