# `zx-core` (`0.1.0`): Advanced Practice

> **Prerequisites**: Complete the [Basics Tutorial](basics.md) first.

## 1. Allocation-Free `MIN_I64` Formatting & Overflow-Safe `ByteBuf`

`formatIntInto` formats every 64-bit integer (including `-9223372036854775808`) with zero heap allocation. `ByteBuf` checks `len + extra + 1 <= MAX_I64` before growing, and `takeOwnedPtr` strictly returns `null` when empty so callers never accidentally call `free("")` on a static string literal:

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

## 2. Pitfalls & Safe Overlap Checks

- `rangesOverlap(a, aLen, b, bLen)` uses `ult64` unsigned subtraction to stay safe near the top of the address space; adjacent half-open ranges do not overlap.
- `takeOwnedStr()` returns the static literal `""` when empty — always check `s.len > 0` before calling `str_free(s)` (or use `takeOwnedPtr`).

Next: [`zx-bigint` (`0.1.0`) Overview & API Reference](../zx-bigint/index.md)
