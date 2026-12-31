# `zx-core`（`0.1.0`）：基础教程

> **前置条件**：已安装或通过 `-L` 提供 `zx-core.zp`（见 [简介与 API 总览](index.md)）。本页全部示例均带 `// requires-pkg: zx-core` 并可自动验证。

## 1. 无符号 32/64 位位运算与比较

Zynx 的 `int` 是有符号 64 位整数，直接写 `>>` 会执行算术右移（高位补符号位）。`zx-core` 的 `lshr64`、`u32r`、`rotr32`/`rotl64` 与 `ult64` 可直接表达协议与密码学所需的无符号语义：

```zynx
// requires-pkg: zx-core
import "std/io/console";
import "zx-core" as zx_core;

fn main() => int {
    printf("lshr64(-1, 63)={}\n", zx_core::lshr64(-1, 63));
    printf("u32r(-1, 16)={}\n", zx_core::u32r(-1, 16));
    printf("rotr32={}\n", zx_core::rotr32(0x12345678, 8));
    printf("ult64(1, -1)={}\n", zx_core::ult64(1, -1));
    printf("carry={}\n", zx_core::uadd64Carry(-1, 1));
    return 0;
}
```

## 2. 端序编解码、ASCII 忽略大小写比较与 Hex

```zynx
// requires-pkg: zx-core
import "std/io/console";
import "std/core/mem";
import "zx-core" as zx_core;

fn main() => int {
    *u8 buf = allocZeroed<u8>(8);
    if buf == null { return 1; }
    defer free(buf);

    zx_core::writeU32Be(buf, 0xDEADBEEF);
    int v = zx_core::readU32Be(buf);
    printf("be_match={} eq_hdr={} hex_f={}\n",
        v == 0xDEADBEEF,
        zx_core::asciiEqIgnoreCase("Content-Length", "content-length"),
        zx_core::hexNibbleValue('f'));
    zx_core::ctZeroRaw(buf, 8);
    printf("zeroed={}\n", zx_core::readU64Le(buf));
    return 0;
}
```

下一步：[进阶实战：零分配格式化与溢出安全 `ByteBuf`](advanced.md)
