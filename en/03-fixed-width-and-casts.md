# Chapter 3: Fixed-Width Numeric Types, Casts and Bitwise Ops

[← Previous](02-values-types-and-expressions.md) | [Home](../README.en.md) | [Next →](04-control-flow-and-expressions.md)

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 2](02-values-types-and-expressions.md).
- **Goals**:
  1. Use all built-in fixed-width numeric types (`i8`–`u64`, `f32`/`f64`) with static literal range checking.
  2. Apply explicit `as` casts correctly and understand sign vs zero extension.
  3. Master bitwise operators (`&`, `|`, `^`, `~`, `<<`, `>>`), bit flags, and network byte order encoding.

> **New terms in this chapter**: [Fixed-width type](glossary.md#fixed-width)

---

## 2. Core Model: Exact Widths for Real-World Layouts `Deep Dive` { #core-model }

Protocol headers, file formats, hardware registers, and C ABI structs need exact widths—not just 64-bit `int`.

| Type | Bytes | Meaning | Range / Notes |
| --- | ---: | --- | --- |
| `i8` | 1 | Signed 8-bit | `-128 ..= 127` |
| `u8` | 1 | Unsigned 8-bit (keyword) | `0 ..= 255` |
| `i16` | 2 | Signed 16-bit | `-32768 ..= 32767` |
| `u16` | 2 | Unsigned 16-bit | `0 ..= 65535` |
| `i32` | 4 | Signed 32-bit | `-2147483648 ..= 2147483647` |
| `u32` | 4 | Unsigned 32-bit | `0 ..= 4294967295` |
| `i64` / `int` | 8 | Signed 64-bit (`i64` aliases `int`) | `-2^63 ..= 2^63 - 1` |
| `u64` | 8 | Unsigned 64-bit | 64-bit storage; literal max `i64::MAX` |
| `f32` | 4 | IEEE-754 single precision | ~7 decimal digits |
| `f64` / `float` | 8 | IEEE-754 double precision (`f64` aliases `float`) | ~15–17 decimal digits |

> Design note: `i8`, `i16`, `i32`, `i64`, `u16`, `u32`, `u64`, `f32`, and `f64` are **not** lexer keywords; they are resolved in `sema` so existing variable names remain valid.

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: Fixed-Width Types and `sizeof`

```zynx
import "std/console";

fn main() => int {
    i8 temp = -12;
    i16 delta = -1234;
    u16 port = 8080;
    i32 offset = -100000;
    u32 ipv4 = 3000000000;
    u64 big = 4000000000;
    f32 x = 1.5;
    f32 y = 2.25;
    f32 z = x + y;

    printf("sizes: i8={} i16={} u16={} i32={} u32={} u64={} f32={}\n",
        sizeof(i8), sizeof(i16), sizeof(u16), sizeof(i32), sizeof(u32), sizeof(u64), sizeof(f32));
    printf("vals: {} {} {} {} {} {} {}\n",
        temp as int, delta as int, port as int, offset as int, ipv4 as int, big as int, z as float);
    return 0;
}
```

Expected output:

```text
sizes: i8=1 i16=2 u16=2 i32=4 u32=4 u64=8 f32=4
vals: -12 -1234 8080 -100000 3000000000 4000000000 3.75
```

### Example 2: Bit Flags and Big-Endian Port Encoding

```zynx
import "std/console";

val int FLAG_READ  = 1 << 0; // 0x01
val int FLAG_WRITE = 1 << 1; // 0x02
val int FLAG_EXEC  = 1 << 2; // 0x04

fn main() => int {
    int perms = FLAG_READ | FLAG_WRITE;
    bool canRead = (perms & FLAG_READ) != 0;
    bool canExec = (perms & FLAG_EXEC) != 0;
    perms = perms | FLAG_EXEC;
    perms = perms & (~FLAG_WRITE);
    perms ^= FLAG_READ;

    int port = 8080;
    u8 hi = ((port >> 8) & 0xFF) as u8;
    u8 lo = (port & 0xFF) as u8;
    int decoded = ((hi as int) << 8) | (lo as int);

    printf("canRead={} canExec={} perms={} hi={} lo={} decoded={}\n",
        canRead, canExec, perms, hi, lo, decoded);
    return 0;
}
```

Expected output:

```text
canRead=true canExec=false perms=4 hi=31 lo=144 decoded=8080
```

---

## 4. Under the Hood `Deep Dive` { #under-the-hood }

- **Sign vs zero extension**: Registers are 64-bit. Loading `i8`/`i16`/`i32` sign-extends (`movsx`/`movsxd`); loading `u8`/`u16`/`u32` zero-extends (`movzx`), keeping `3000000000 as u32` positive when widened to `int`.
- **`f32` arithmetic**: Stored as 4 bytes in memory, promoted for arithmetic (`cvtss2sd`/`fcvt`), and narrowed back on store.
- **Right shift `>>`**: Logical (zero-fill) for `u8`, arithmetic (sign-fill) for signed `int`.
- **Compound bitwise assignments**: `&=`, `|=`, `^=`, `<<=`, `>>=` are all supported.

---

## 5. Common Errors & Debugging `Core` { #common-errors }

```text
error[E0202]: integer literal out of range for i8
```
- Triggered by `i8 a = 200;` or `i8 a = -129;`. Widen the type or cast explicitly (`200 as i8`).

```text
error[E0202]: bitwise operator requires integer operands
```
- Bitwise operators reject `float` and `bool`.

---

## 6. Comparison `Optional` { #comparison }

| Language | Implicit narrowing | Fixed-width names | `&` vs `==` precedence |
| --- | --- | --- | --- |
| **Zynx** | Explicit `as` | `i8`–`u64` / `f32` / `f64` | `==` tighter than `&` |
| **C** | Allowed (promotions) | `int32_t` (`<stdint.h>`) | `==` tighter than `&` |
| **Rust** | Forbidden (`as` / `TryFrom`) | `i8`–`u128` / `f32` / `f64` | **`&` tighter than `==` (opposite of Zynx/C!)** |

---

## 7. Performance & Safety Notes `Deep Dive` { #safety-and-pitfalls }

- Reserve `i32`/`u16`/`f32` for compact storage (headers, large arrays, FFI). Use 64-bit `int` for loop counters and indices to hit register promotion directly.
- Always parenthesize `(perms & FLAG) != 0`.

---

## 8. Tiered Exercises `Optional` { #exercises }

1. **Starter**: Extract all 4 bytes of `u32 color = 0x11223344;` with shifts and `& 0xFF`.
2. **Intermediate**: Write `packRgb(u8 r, u8 g, u8 b) => u32` and `unpackRed(u32 c) => u8`.
3. **Challenge**: Implement `isPowerOfTwo(int n) => bool` using `(n & (n - 1)) == 0` (guard `n <= 0`!).

<details>
<summary>Hints (click to expand)</summary>

- `packRgb`: `(((r as int) << 16) | ((g as int) << 8) | (b as int)) as u32`.
- `isPowerOfTwo`: `n > 0 && ((n & (n - 1)) == 0)`.

</details>

---

## 9. Cheat Sheet `Core` { #cheat-sheet }

| Category | Syntax |
| --- | --- |
| Fixed-width ints | `i8` `u8` `i16` `u16` `i32` `u32` `i64`/`int` `u64` |
| Floats | `f32` (4B) / `f64`/`float` (8B) |
| Bitwise | `&` `|` `^` `~` `<<` `>>` + compound forms |
| Cast & size | `expr as Type`, `sizeof(Type)` |
| Next | [Chapter 4: Control Flow, Expression Blocks and goto Rules](04-control-flow-and-expressions.md) |

---

[← Previous](02-values-types-and-expressions.md) | [Home](../README.en.md) | [Next: Control Flow, Expression Blocks and goto Rules →](04-control-flow-and-expressions.md)

## Precision, `u64` Range, and `E0202` Notes `Deep Dive` { #supplement-notes }

- **`f32` intermediate precision**: `f32` values are stored as 4 bytes in memory, widened to `f64` (`cvtss2sd` / `fcvt`) for arithmetic, and narrowed back to `f32` on store.
- **Large `u64` values**: Decimal integer literals top out at `i64::MAX`. Construct larger `u64` bit patterns using `0x...` hex or arithmetic/shifts; `u64 as int` reinterprets the 64-bit pattern in two's complement.
- **Literal range checking vs variable conversion**: Literals are range-checked against the target fixed-width type (`E0202` on overflow), whereas typed variables require explicit `as`. Note `E0202` is a broad multi-purpose semantic error code; read the message text. See Chapter 2 for shift-range rules.
