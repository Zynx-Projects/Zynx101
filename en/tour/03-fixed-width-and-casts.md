# 03 Fixed-Width Types, Casts & Precedence

> **In one sentence**: Master all nine fixed-width numeric types, explicit `as` casts, bitwise operators, and traps inside the 13 precedence levels. · **Time**: 7 min · **Prereq**: [02 Variables, Primitives & Literals](02-variables-and-primitives.md)

## 1. Run It First

```zynx
import "std/io/console";

fn main() => int {
    i8 temp = -12;
    i16 port_off = 512;
    i32 code = 200;
    i64 big = 1_000_000;
    u16 port = 8080;
    u32 flags = 0x0F;
    u64 max_u = 9223372036854775808;
    f32 gain = 1.5;
    f64 precise = gain as f64;

    val shift_add = (1 << 2) + 1;
    val is_even = (code & 1) == 0;
    printf("temp={temp} off={port_off} big={big} port={port} flags={flags} max_u=%u\n", max_u);
    printf("gain={gain%.1} precise={precise%.1} shift_add={shift_add} even={is_even}\n");
    return 0;
}
```

Expected output:

```text
temp=-12 off=512 big=1000000 port=8080 flags=15 max_u=9223372036854775808
gain=1.5 precise=1.5 shift_add=5 even=true
```

**Try it**: remove the parentheses in `(1 << 2) + 1` and observe why the result becomes `8` instead of `5`.

## 2. Fixed-Width Types, Casts & Bitwise Ops

### 2.1 Fixed-Width Numeric Types (Non-Keyword Built-ins)

| Type | Bytes | Range / Semantics | Alias |
| --- | ---: | --- | --- |
| `i8` / `i16` / `i32` / `i64` | 1 / 2 / 4 / 8 | Signed two's-complement | `i64` = `int` |
| `u8` / `u16` / `u32` / `u64` | 1 / 2 / 4 / 8 | Unsigned integer | `u8` is a keyword |
| `f32` / `f64` | 4 / 8 | IEEE-754 single / double | `f64` = `float` |

```zynx
import "std/io/console";

fn main() => int {
    printf("i8={} i16={} i32={} i64={}\n", sizeof(i8), sizeof(i16), sizeof(i32), sizeof(i64));
    printf("u16={} u32={} u64={} f32={} f64={}\n", sizeof(u16), sizeof(u32), sizeof(u64), sizeof(f32), sizeof(f64));
    return 0;
}
```

Expected output:

```text
i8=1 i16=2 i32=4 i64=8
u16=2 u32=4 u64=8 f32=4 f64=8
```

### 2.2 Explicit `as` Casts & Bitwise Operations

Zynx forbids implicit numeric mixing; convert explicitly with `expr as Type`. Unary operators (level 12) bind tighter than `as` (level 11), so `-x as int` parses as `(-x) as int`.

```zynx
import "std/io/console";

fn main() => int {
    int a = 7;
    int b = 2;
    float exact = (a as float) / (b as float);
    int trunc = exact as int;

    val bits = 0b1010;
    val combined = (bits | 0b0101) ^ 0b0011;
    val masked = (~0) & 0xFF;
    printf("exact={exact%.1} trunc={trunc} combined={combined} masked={masked}\n");
    return 0;
}
```

Expected output:

```text
exact=3.5 trunc=3 combined=12 masked=255
```

### 2.3 Two Classic Precedence Traps

Addition/subtraction (level 9) binds tighter than shifts (level 8), and equality (level 6) binds tighter than bitwise `&`/`^`/`|` (levels 5/4/3):

```zynx
import "std/io/console";

fn main() => int {
    val a = 6;
    val trap_shift = 1 << 2 + 1;   // parses as 1 << (2 + 1) = 8
    val want_shift = (1 << 2) + 1; // 5
    val want_even = (a & 1) == 0;  // true (omitting parens fails with E0202!)
    printf("trap_shift={trap_shift} want_shift={want_shift} want_even={want_even}\n");
    return 0;
}
```

Expected output:

```text
trap_shift=8 want_shift=5 want_even=true
```

## 3. Common Compiler Errors

### 3.1 Out-of-Range Fixed-Width Literal (`E0202`)

```zynx
// expect-error: E0202
fn main() => int {
    i8 bad = 200;
    return bad as int;
}
```

**Fix**: `i8` holds `-128..127`; use `u8 ok = 200;` or widen to `i16 ok = 200;`.

### 3.2 Missing Parentheses in `a & 1 == 0` (`E0202`)

```zynx
// expect-error: E0202
fn main() => int {
    int a = 6;
    if a & 1 == 0 {
        return 0;
    }
    return 1;
}
```

Because `==` (6) binds tighter than `&` (5), this parses as `a & (1 == 0)` (`int & bool`) and fails with `E0202`.

**Fix**: always parenthesize as `if (a & 1) == 0 { ... }`.

## 4. Deeper: Full 13-Level Table & Comparison

<details>
<summary>Deeper: 13-level operator precedence table and C / Rust / Go comparison</summary>

| Level | Category | Operators | Assoc |
| ---: | --- | --- | --- |
| 13 | Postfix | `()` `[]` `.` `++` `--` `!!` `::` | Left |
| 12 | Prefix / ctor | `-` `!` `~` `*` `&` `++` `--` `try` `sizeof()` `new` | Right |
| 11 | Cast / check | `as` `is` | Left |
| 10 | Mul / div / rem | `*` `/` `%` | Left |
| 9 | Add / sub | `+` `-` | Left |
| 8 | Shift | `<<` `>>` | Left |
| 7 | Relational | `<` `<=` `>` `>=` | Left |
| 6 | Equality | `==` `!=` | Left |
| 5 / 4 / 3 | Bitwise | `&` / `^` / `\|` | Left |
| 2 / 1 | Logical | `&&` / `\|\|` | Left |

| Expression | Zynx / C | Rust / Go |
| --- | --- | --- |
| `1 << 2 + 1` | `8` (`+` before `<<`) | Rust `8`; Go `5` (`<<` matches `*`) |
| `a & 1 == 0` | `a & (1 == 0)` (`E0202` in Zynx) | Rust error; Go `(a & 1) == 0` |
| Wrapping | `+`/`-`/`*` wrap; `/ 0` and `INT_MIN / -1` trap (`101`) | Rust debug panic; Go wraps |

</details>

## 5. Exercises

1. **Basic**: Extract the high and low bytes of `u16 x = 0x1234;` and print `0x12` and `0x34`.
   <details><summary>Hint</summary>High byte: `((x as int) >> 8) & 0xFF`; low byte: `(x as int) & 0xFF`.</details>
2. **Intermediate**: Cast `f32` to `f64` and then `2.9` to `int` to verify truncation toward zero.
   <details><summary>Hint</summary>`2.9 as int` yields `2`.</details>
3. **Debug**: Explain why `if x & mask != 0` fails and fix it.
   <details><summary>Hint</summary>Write `if (x & mask) != 0`.</details>

## 6. Cheat Sheet & Next Step

| Operation | Idiom |
| --- | --- |
| Explicit cast | `x as float`, `p as int`, `f as u8` |
| Safe bit test | `(flags & mask) != 0`, `(n & 1) == 0` |
| Shift with arithmetic | `(1 << n) + 1` |
| Div-by-zero / `INT_MIN / -1` | Runtime trap (exit code `101`) |

- Next step → [04 Control Flow, Expression Blocks & goto](04-control-flow.md)
