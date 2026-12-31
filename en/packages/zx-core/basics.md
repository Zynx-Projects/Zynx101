# `zx-core` (`0.1.0`): Basics Tutorial

> **Prerequisites**: `zx-core.zp` installed or passed via `-L` (see [Overview & API Reference](index.md)). Every example below carries `// requires-pkg: zx-core`.

## 1. Unsigned 32/64-Bit Shifts, Rotates & Comparisons

Zynx `int` is signed 64-bit, so `>>` performs an arithmetic shift. Use `zx-core` helpers (`lshr64`, `u32r`, `rotr32`, `ult64`, `uadd64Carry`) when implementing wire protocols or hashes:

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

## 2. Endianness Codecs, Case-Insensitive ASCII & Hex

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

Next: [Advanced: Allocation-Free Formatting & `ByteBuf`](advanced.md)
