# `zx-bigint`（`0.1.0`）：基础教程

> **前置条件**：已安装或通过 `-L` 提供 `zx-bigint.zp`（见 [简介与 API 总览](index.md)）。

## 1. 跨越 64 位极值与欧几里得取模

`BigInt` 属于带 `~BigInt()` 的 Move-Only 类型，跨函数统一传 `*BigInt` 指针；所有输出函数使用 `Result<int, BigIntError>` 并原地写入目标缓冲区：

```zynx
// requires-pkg: zx-bigint
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "zx-bigint" as bi;

fn main() => int {
    bi::BigInt a = bi::BigInt();
    bi::BigInt b = bi::BigInt();
    bi::BigInt diff = bi::BigInt();
    bi::BigInt rem = bi::BigInt();

    match a.setInt(bi::BI_MIN_I64) { Ok(_) => {}, Err(_) => { return 1; } }
    match b.setInt(bi::BI_MAX_I64) { Ok(_) => {}, Err(_) => { return 1; } }
    match bi::subInto(&b, &a, &diff) { Ok(_) => {}, Err(_) => { return 1; } }

    match bi::toHex(&diff) {
        Ok(h) => {
            printf("MAX-MIN=0x{}\n", h);
            if h.len > 0 { str_free(h); }
        },
        Err(_) => { return 1; },
    }

    // Euclidean mod always produces a non-negative remainder
    match a.setInt(-5) { Ok(_) => {}, Err(_) => { return 1; } }
    match b.setInt(3) { Ok(_) => {}, Err(_) => { return 1; } }
    match bi::modEuclidInto(&a, &b, &rem) { Ok(_) => {}, Err(_) => { return 1; } }
    match rem.toIntChecked() {
        Ok(v) => { printf("modEuclid(-5, 3)={}\n", v); },
        Err(_) => { return 1; },
    }
    return 0;
}
```

下一步：[进阶实战：`MontCtx` 模幂、`xgcdInto` 与 BPSW 素性测试](advanced.md)
