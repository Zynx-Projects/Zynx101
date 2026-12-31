# `zx-bigint` (`0.1.0`): Basics Tutorial

> **Prerequisites**: `zx-bigint.zp` installed or passed via `-L` (see [Overview & API Reference](index.md)).

## 1. Beyond 64-Bit Limits & Euclidean Modulo

`BigInt` defines `~BigInt()`, so it is Move-Only — pass it as `*BigInt`. Operations write into pre-allocated output operands and return `Result<int, BigIntError>`:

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

    // Euclidean mod always yields a non-negative remainder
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

Next: [Advanced: `MontCtx`, `xgcdInto` & BPSW Primality](advanced.md)
