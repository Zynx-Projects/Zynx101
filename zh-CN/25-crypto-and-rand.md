# 第 25 课：密码学基础（`std/crypto`）与随机数（`std/rand`）

## 1. 学习目标与前置知识 `必学` { #goals }

- **前置知识**：[第 6 课](06-option-result-and-try.md)（`Result<T, E>`）、[第 10 课](10-slices-strings-and-utf8.md)（切片与 `str` 所有权）、[第 12 课](12-defer-and-raii-lifetime.md)（`defer`/RAII）、[第 14 课](14-memory-alloc-and-arena.md)（`allocZeroed` / `free`）。
- **本课目标**：
  1. 分清两档随机源：非密码学高速 PRNG（`Rng` / `SplitMix64`）与直通 OS 熵池的设备真随机源（`deviceRandom*` / `std/crypto` CSPRNG）。
  2. 掌握 `std/crypto`（`v0.3.0` 新增 Tier 1）的核心接口：SHA-256/512、HMAC、HKDF、PBKDF2、严格 Hex/Base64/Base64URL，以及 RFC 8439 ChaCha20-Poly1305 AEAD。
  3. 掌握 `std/rand`（`v0.3.0` 新增）的确定性播种、`jump()` 并行流、无偏区间采样、`shuffleSlice`、`choose` 与 `rngFromDevice`。
  4. 避开安全与内存常见陷阱：nonce 重用、忽略 CSPRNG 错误、混淆 FNV-1a 与密码学哈希、忘记 `str_free` 释放 `*Hex` 返回值。

> **拆包完成说明（`v0.6` 预览）**
>
> - **长期保留在 `std/`**：`std/entropy`（承载 OS 硬件熵源与内存清零原语）与 `std/rand`（非密码学 PRNG + `rngFromDevice()` / `deviceRandom*`）。
> - **已迁出至官方包**：原 `std/crypto.zx` 已从 `std/` 删除并迁为官方独立包 [`zx-crypto` `0.1.0`](packages/zx-crypto.md)（`import "zx-crypto" as zx_crypto;`）。下方保留的原 `std/crypto` 代码块均标为 `// no-compile`，供对比理解接口与安全边界。
>
> **安全声明**：`std/crypto` 为纯 Zynx 实现的 Tier 1 基础模块（零第三方依赖），**尚未经独立安全审计**。它覆盖随机数、哈希、HMAC、KDF 与 ChaCha20-Poly1305 AEAD；暂不含 X25519/Ed25519、AES-256-GCM 或 BLAKE2b/3。

---

## 2. 核心架构：两档随机源与三层 API `必学` { #architecture }

```text
                       用户代码
              ┌───────────┴───────────┐
              ▼                       ▼
     非密码学随机（可复现）     密码学安全 / 设备真随机
     std/rand::SplitMix64      std/rand::deviceRandom*
     std/rand::Rng (Xoshiro)   std/crypto::random*
              │                       │
              │       ┌───────────────┼───────────────┐
              │       ▼               ▼               ▼
              │  Windows x64     Linux x64       macOS ARM64
              │  bcrypt.dll      SYS_getrandom   libSystem
              │  BCryptGenRandom (ENOSYS/EPERM   arc4random_buf
              │                  -> /dev/urandom)
              ▼
   模拟 / 游戏 / 测试 / 洗牌     密钥 / 令牌 / nonce / 盐 / 播种
   (严禁用于安全场景！)          (失败返回 Err，绝不回退弱 PRNG！)
```

### `std/crypto` 的三层接口设计

| 层级 | 典型签名 | 适用场景 | 内存所有权 |
| --- | --- | --- | --- |
| **主推切片层**（零分配） | `sha256([]u8 data, []u8 out32)`、`chacha20Poly1305Open(...)` | 绝大多数应用代码（自带长度，防裸指针传错） | 调用方提供输出缓冲 |
| **底层指针层**（`*Raw`） | `sha256Raw(*u8 data, int len, *u8 out32)` | `std` 内部与 C FFI 胶水 | 调用方保证长度与对齐 |
| **便捷字符串层**（`*Hex`） | `sha256Hex(str s) => Result<str, CryptoError>`、`randomHex(int n)` | CLI / 日志 / 快速脚本 | **堆拥有 `str`，`Ok(s)` 后必须 `str_free(s)`** |

### 我该选哪个模块/算法？

| 场景 | 推荐选择 | 切勿误用 |
| --- | --- | --- |
| 游戏掉落、蒙特卡洛模拟、随机测试 | `std/rand::rngFromSeed(seed)` 或 `rngFromDevice()` | — |
| 生成密钥、会话令牌、盐、nonce | `std/crypto::randomBytes` / `deviceRandomBytes` | 禁止 `Rng` / `SplitMix64` |
| 校验文件/消息摘要 | `std/crypto::Sha256` / `sha256Hex` | 禁止使用非密码学哈希（如旧版 `<=0.4.0` `zxpkg` FNV-1a；`0.5.0` 起 `zxpkg` 已改为 SHA-256） |
| 带密钥的消息认证 | `std/crypto::hmacSha256` + `ctEqual` | 禁止直接 `sha256(key + msg)` |
| 从主密钥派生多把子密钥 | `std/crypto::hkdfSha256` | — |
| 从用户口令派生密钥 | `std/crypto::pbkdf2HmacSha256`（足够高迭代数） | 禁止直接对口令做单次 SHA-256 |
| 对称加密 + 防篡改认证（AEAD） | `std/crypto::chacha20Poly1305SealRandomNonce` / `Open` | 禁止复用 `(key, nonce)` |

---

## 3. 渐进式实战（4 个可编译示例） `必学` { #hands-on }

### 示例 1：SHA-256 一次性、流式 RAII 与 HMAC-SHA256

演示 `sha256Hex` 的 `str_free` 释放、`Sha256` 流式更新、完成后防误用守卫（`AlreadyFinalized`）以及 `reset()` 复用。

```zynx
// no-compile (migrated to zx-crypto package; see packages/zx-crypto.md)
import "std/console";
import "std/crypto";
import "std/mem";

fn main() => int {
    // 1. 便捷 *Hex 接口（返回堆拥有 str，用完必须 str_free）
    match sha256Hex("abc") {
        Ok(hex) => {
            printf("sha256(abc) = {}\n", hex);
            str_free(hex);
        },
        Err(e) => { return 1; },
    }

    // 2. 流式 RAII 哈希（离开作用域自动清零状态与缓冲）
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

    // 再次 finalize 会被守卫拒绝，返回 AlreadyFinalized
    match h.finalizeInto(dig) {
        Ok(n) => { return 3; },
        Err(e) => {
            match e {
                AlreadyFinalized => { println("double finalize rejected: AlreadyFinalized"); },
                _ => { return 4; },
            }
        },
    }

    // reset() 后可安全复用
    h.reset();
    h.updateStr("abc");
    match h.finalizeInto(dig) {
        Ok(n) => {},
        Err(e) => { return 5; },
    }

    // 3. HMAC-SHA256（RFC 4231 Case 2）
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

预计输出：

```text
sha256(abc) = ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
double finalize rejected: AlreadyFinalized
hmac = 5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843
```

---

### 示例 2：HKDF 密钥派生、PBKDF2 与严格 Hex / Base64URL 编码

演示使用 `pbkdf2HmacSha256`、`hkdfSha256` 派生密钥，再用零分配 `hexEncode` 和无填充 `base64UrlEncodeNoPad` 编码，并验证非法编码被严格拒绝。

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

    // 1. PBKDF2-HMAC-SHA256（演示用 4096 次；生产口令应选更高迭代数）
    match pbkdf2HmacSha256(sliceFromParts<u8>(pw.ptr, pw.len), sliceFromParts<u8>(salt.ptr, salt.len), 4096, dk) {
        Ok(n) => {},
        Err(e) => { return 1; },
    }
    match hexEncode(dk, enc) {
        Ok(n) => { printf("pbkdf2(4096) = {}\n", str_from_parts(encRaw, n)); },
        Err(e) => { return 2; },
    }

    // 2. HKDF-SHA256 从主密钥派生子密钥（最大输出 8160 字节）
    match hkdfSha256(sliceFromParts<u8>(salt.ptr, salt.len), dk, sliceFromParts<u8>(info.ptr, info.len), okm) {
        Ok(n) => {},
        Err(e) => { return 3; },
    }
    match base64UrlEncodeNoPad(okm, enc) {
        Ok(n) => { printf("hkdf b64url = {}\n", str_from_parts(encRaw, n)); },
        Err(e) => { return 4; },
    }

    // 3. 严格解码：拒绝含空白、奇数长度与非规范填充位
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

预计输出：

```text
pbkdf2(4096) = c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a
hkdf b64url = PYLMZDjqLwZt4XZ_0TBG_Jd_W8mJwPKSc2HztQ1o_hs
hex whitespace rejected
base64 non-canonical pad rejected
```

---

### 示例 3：ChaCha20-Poly1305 随机 Nonce 加密与篡改拒收

优先使用 `chacha20Poly1305SealRandomNonce`，由库内部直接调用 OS CSPRNG 生成 12 字节随机 nonce，避免调用方手拼 nonce 导致重用。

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

    // 1. 用 OS CSPRNG 生成 32 字节密钥（必须检查 Result，不得忽略！）
    match randomBytes(key) {
        Ok(n) => {},
        Err(e) => { return 1; },
    }
    defer secureZero(key);

    // 2. 自动生成随机 nonce 并加密+认证
    match chacha20Poly1305SealRandomNonce(key, aad, pt, ct, nonce, tag) {
        Ok(n) => {},
        Err(e) => { return 2; },
    }

    // 3. 先验 MAC 再解密
    match chacha20Poly1305Open(key, nonce, aad, ct, tag, out) {
        Ok(n) => {
            if !ctEqual(out, pt) { return 3; }
            printf("aead open OK: {}\n", str_from_parts(outRaw, n));
        },
        Err(e) => { return 4; },
    }

    // 4. 篡改 tag 后必须返回 AuthFailed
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

预计输出：

```text
aead open OK: Hello, AEAD!
tamper rejected: AuthFailed
```

---

### 示例 4：`std/rand` 确定性 PRNG、`jump()`、洗牌与设备真随机源

演示同一套 `std/rand` 中的两种用法：固定种子可复现模拟（跨三端逐位一致），以及通过 `deviceRandom*` / `rngFromDevice()` 获取本机硬件熵源。

```zynx
import "std/console";
import "std/mem";
import "std/option";
import "std/rand";

fn main() => int {
    // 1. 固定种子 Xoshiro256**（非密码学，适合游戏/测试/可复现实验）
    Rng r = rngFromSeed(42);
    printf("x[0] = {}\n", r.nextU64());
    r.jump(); // 快进 2^128 步，用于给并行任务切分不重叠随机流
    printf("after jump = {}\n", r.nextU64());

    // 2. Fisher-Yates 洗牌与随机抽取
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

    // 3. 设备真随机源（直通 OS 熵池，绝不回退弱 PRNG）
    printf("entropy backend = {}\n", deviceEntropySource());
    match deviceRandomIntRange(1, 7) {
        Ok(die) => { printf("device die (1..6) = {}\n", die); },
        Err(e) => { return 2; },
    }

    // 4. 用设备熵为高速非密码学 Rng 播种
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

预计输出（前 3 行确定不变；`device die` 与 `seeded float` 每次运行随机）：

```text
x[0] = 1546998764402558742
after jump = -5032668395946387709
chosen = 1
entropy backend = windows:bcrypt-BCryptGenRandom   (Linux: linux:getrandom / linux:dev-urandom; macOS: macos:libSystem-arc4random_buf)
device die (1..6) = <1..6>
seeded float in [0,1) = <0.0000..0.9999>
```

---

## 4. 常见错误、安全边界与跨语言对照 `深入` { #pitfalls }

### 常见误区与安全边界

| 误区 / 边界 | 真实行为与要求 |
| --- | --- |
| **用 `Rng`/`SplitMix64` 生成密钥或令牌** | `Xoshiro256**` 可从少量输出恢复状态；安全用途必须用 `std/crypto::random*` 或 `std/rand::deviceRandom*`。 |
| **忽略 `randomBytes` 的 `Result`** | 返回 `Err` 时缓冲未被填充，继续使用极度危险；不想处理 `Result` 时改用会直接 `panic` 的 `randomBytesOrPanic`。 |
| **原地 `chacha20Poly1305Open` 失败后的缓冲** | **非重叠**输出失败时原缓冲保持不变；**原地**（`ciphertext == outPlaintext`）认证失败时，缓冲会被清零以防残留未认证明文。 |
| **ChaCha20 计数器溢出** | 明文长度超过 `MAX_CHACHA20_BYTES`（`(2^32 - 2) * 64`）或计数器回绕时返回 `Err(InvalidInput)`。 |
| **`ctEqual` 与 `secureZero` 的优化器边界** | 两者均为“实现意图”：当前 `zynxc` 无死存储消除优化器，未来引入激进优化时需配合编译器屏障/volatile 写入。 |
| **`Sha256` / `Sha512` 构造 OOM 与复用** | 构造函数内部分配失败会直接 `panic`；`~Sha256()` 会清零状态标量与缓冲；`finalizeInto` 后必须先 `reset()` 才能再次 `update*`。 |
| **忘记释放 `*Hex` 字符串** | `sha256Hex`、`sha512Hex`、`hmacSha256Hex`、`hmacSha512Hex`、`randomHex` 在 `Ok(s)` 时返回堆拥有 `str`，必须 `str_free(s)`。 |
| **`std/rand` 已知边界** | 暂不直接发射 `RDRAND`/`RDSEED`/`RNDR` 内联指令（统一经 OS 熵池）；`rngFromState(0,0,0,0)` 会返回 `Err`；暂不含正态分布（`std/math` 尚未提供 `ln`/`cos`）。 |

### 与 Rust / Go 的对照

| 维度 | Zynx `0.5.0` | Rust | Go |
| --- | --- | --- | --- |
| 密码学模块 | 纯 Zynx `std/crypto`（`0.4.0` 标 deprecated v0.6，OS 熵源拆至 `std/entropy`，计划 v0.7 迁出） | 外置 crate（`ring` / `RustCrypto`） | 标准库 `crypto/*` |
| 非密码学随机 | 内置 `std/rand`（`Xoshiro256**`） | 外置 `rand` crate | 标准库 `math/rand/v2` |
| 设备真随机源 | `randomBytes` / `deviceRandomBytes` | `getrandom` / `OsRng` | `crypto/rand.Read` |
| 输出缓冲风格 | 零分配调用方缓冲（`[]u8` 主推） | 切片/泛型数组 | `[]byte` 切片 |
| 审计状态 | **尚未经独立安全审计** | 生态成熟（部分已审计） | 广泛生产审计 |

---

## 5. 练习与下一步 `选学` { #exercises }

1. **入门**：调用 `sha512Hex("abc")` 并断言返回字符串长度为 `128`，随后 `str_free`。
2. **进阶**：用 `pbkdf2HmacSha256` 生成主密钥，再用 `hkdfSha256` 搭配不同 `info`（`"enc"` 与 `"mac"`）派生两把互不相同的 32 字节子密钥，并打印它们的 Base64URL。
3. **挑战**：结合 `std/fs` 与流式 `Sha256` 编写文件 SHA-256 校验小工具，用 `ctEqual` 比对期望摘要（思考：为什么旧版 `<=0.4.0` `zxpkg` 的 FNV-1a 不能替代 SHA-256？）。
