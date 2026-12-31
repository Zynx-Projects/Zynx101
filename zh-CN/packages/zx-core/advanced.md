# `zx-core`（`0.1.0`）：进阶实战

> **前置条件**：已阅读 [基础教程](basics.md)。

## 1. 零分配格式化 `MIN_I64` 与溢出安全 `ByteBuf`

`formatIntInto` 在栈/预分配缓冲中安全格式化任意 64 位整数（含 `-9223372036854775808`），`ByteBuf` 在扩容时校验 `len + extra + 1 <= MAX_I64` 防止回绕，且空缓冲调用 `takeOwnedPtr` 严格返回 `null`（规避误对静态字面量 `""` 调用 `free` 崩溃）：

```zynx
// requires-pkg: zx-core
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "zx-core" as zx_core;

fn main() => int {
    zx_core::ByteBuf buf = zx_core::ByteBuf();
    match buf.pushStr("min=") { Ok(_) => {}, Err(_) => { return 1; } }
    match buf.pushInt(zx_core::MIN_I64) { Ok(_) => {}, Err(_) => { return 1; } }
    match buf.pushByte(';') { Ok(_) => {}, Err(_) => { return 1; } }

    // Overflow guard on reserve
    match buf.reserve(zx_core::MAX_I64) {
        Ok(_) => { return 1; },
        Err(_) => { println("reserve overflow rejected"); },
    }

    int outLen = 0;
    *u8 raw = buf.takeOwnedPtr(&outLen);
    if raw == null { return 1; }
    defer free(raw);
    println(str_from_parts(raw, outLen));
    return 0;
}
```

## 2. 常见陷阱与防重叠加固

- `rangesOverlap(a, aLen, b, bLen)` 使用 `ult64` 计算无符号距离，避免在高地址空间产生有符号减法溢出；半开区间 `[a, a+4)` 与 `[a+4, a+8)` 不算重叠。
- `takeOwnedStr()` 返回空串时为静态字面量 `""`，调用 `str_free` 前务必检查 `len > 0`（或优先使用 `takeOwnedPtr`）。

下一步：[`zx-bigint`（`0.1.0`）简介与 API 总览](../zx-bigint/index.md)
