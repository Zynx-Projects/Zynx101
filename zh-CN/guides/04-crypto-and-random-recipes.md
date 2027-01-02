# 04 随机数与密码学任务配方

分清模拟随机（`std/math/rand::Rng`）与设备真随机（`std/math/entropy`），直接复制已验证的洗牌、采样、并发分流与清零配方；需要哈希/AEAD 时平滑切换到官方包 `zx-crypto`。

**预计耗时**：8 分钟 · **前置**：[21 网络与熵源](../tour/21-networking-and-entropy.md)

## 1. 先选对工具：三层随机与密码学能力

| 需求 | 推荐模块 | 是否密码学安全 |
| --- | --- | :---: |
| 游戏、模拟、压测、可复现单测 | `std/math/rand`（`Rng` / `SplitMix64`） | **否**（确定性 PRNG） |
| 密钥、盐、Nonce、会话令牌、随机种子 | `std/math/entropy` 或 `std/math/rand::deviceRandom*` | **是**（OS 硬件种子熵池） |
| SHA-256/384/512、BLAKE2b、Argon2、AES-GCM、ChaCha20-Poly1305、X25519/Ed25519/P-256/P-384、Hex/Base64 | 官方包 `zx-crypto`（`0.2.0`） | **参考实现（未经独立第三方审计）** |

`std/math/entropy` 在三端直连操作系统熵池（Windows `BCryptGenRandom`、Linux `SYS_getrandom(318)` 并在 `ENOSYS`/`EPERM` 时回退 `/dev/urandom`、macOS `arc4random_buf`），**绝不回退到弱用户态 PRNG**。

## 2. 配方一：确定性 `Rng`、并行 `jump()`、洗牌与采样

```zynx
import "std/io/console";
import "std/core/mem";
import "std/core/option";
import "std/math/rand";
import "std/core/result";

fn main() => int {
    // 1. 固定种子，三端输出完全一致
    Rng base = rngFromSeed(42);
    int roll = match base.nextIntRange(1, 7) {
        Ok(v) => v,
        Err(e) => 0,
    };
    float f = base.nextFloat();

    // 2. 用官方 Xoshiro256** jump() 派生互不重叠的流（步进 2^128）
    Rng worker = base;
    worker.jump();
    int wVal = worker.nextU64();

    // 3. 无偏 Fisher-Yates 洗牌与随机抽取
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

> `Rng` 是纯 32 字节内联状态、无析构函数，因此 `Rng worker = base;` 按值拷贝非常安全，紧接着调用 `worker.jump()` 即可获得独立不重叠的随机流。

## 3. 配方二：设备真随机、`rngFromDevice` 与敏感缓冲清零

```zynx
import "std/io/console";
import "std/math/entropy";
import "std/core/mem";
import "std/math/rand";
import "std/core/result";

fn main() => int {
    // 打印当前宿主活跃熵源后端
    printf("backend={}\n", deviceEntropySource());

    // 1. 直接从 OS 熵池抽取无偏整数 [1000, 10000)
    int code = match deviceRandomIntRange(1000, 10000) {
        Ok(v) => v,
        Err(e) => {
            eprintln("entropy failed");
            return 1;
        },
    };
    printf("otp_sample={}\n", code);

    // 2. 用 256 位 OS 熵初始化非加密 Rng（模拟/压测专用）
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

    // 3. 申请 32 字节随机密钥缓冲，用完后显式清零再释放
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

## 4. 安全避坑清单

| 陷阱 | 后果 | 正确做法 |
| --- | --- | --- |
| 用 `Rng` / `SplitMix64` / `randU64()` 生成密钥、Token、Nonce 或盐 | 状态可预测，直接破坏保密性 | 改用 `std/math/entropy::entropyBytes`、`std/math/rand::deviceRandomBytes` 或 `zx-crypto::randomBytes` |
| 在同一密钥下重复使用 ChaCha20-Poly1305 的 12 字节 `nonce` | 导致流密码异或泄露明文与伪造风险 | 优先使用 `chacha20Poly1305SealRandomNonce`，或保证单调递增计数器永不回绕 |
| 忘记对 `*Hex` 返回值调用 `str_free` | `sha256Hex` / `sha512Hex` / `hmacSha256Hex` / `hmacSha512Hex` / `randomHex` 返回堆所有权 `str`，遗漏会泄漏 | `match` 的 `Ok(h)` 分支消费完立刻 `str_free(h)` |
| 忽略 `entropyBytes` / `deviceRandom*` 的 `Result` | 继续使用全零或未初始化缓冲 | 必须检查 `Result::Ok` / `Err`，失败立即中止 |
| 用普通 `==` 比较 MAC 或认证标签 | 可能存在早退时序差异 | 使用 `zx-crypto::ctEqual`（仍须留意下方的优化器说明） |
| 误以为 `zeroSensitiveRaw` / `ctEqual` 自带硬件屏障 | 目前 Zynx 无激进死存储消除，但未来更强优化后端需要显式 volatile/barrier 原语 | 按官方安全声明审慎评估生产密码学部署 |

## 5. 配方三：使用官方包 `zx-crypto`（`0.2.0`）

`v0.7.x` 的密码学原语由独立官方包 `zx-crypto`（`0.2.0`，依赖 `zx-core` `0.1.0`；`0.2.0` 新增 SHA-384、AES-128/256-GCM、X25519、Ed25519、P-256/P-384）提供。安装、校验与完整 API 见 [zx-crypto（0.2.0）](../packages/zx-crypto/index.md)。

```zynx
// no-compile: 需要通过 `zxpkg install` 或 `zynxc -L` 引入官方包 zx-core (0.1.0) 与 zx-crypto (0.2.0)
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "zx-crypto" as zx_crypto;

fn main() => int {
    // 1. SHA-256 十六进制摘要（返回堆所有权 str，必须 str_free）
    match zx_crypto::sha256Hex("abc") {
        Ok(digest) => {
            printf("sha256(abc)={}\n", digest);
            str_free(digest);
        },
        Err(e) => { return 1; },
    }

    // 2. 生成 16 字节密码学安全随机 hex 令牌（32 个字符）
    match zx_crypto::randomHex(16) {
        Ok(token) => {
            printf("token={}\n", token);
            str_free(token);
        },
        Err(e) => { return 1; },
    }

    // 3. ChaCha20-Poly1305 随机 Nonce 密封与解封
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

## 下一站

- 浏览 `zx-crypto` 全部 API 与安全声明 → [zx-crypto（0.2.0）](../packages/zx-crypto/index.md)
- 查看官方包仓库全览 → [官方包总览](../packages/index.md)
