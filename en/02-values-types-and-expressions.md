# Chapter 2: Values, Primitive Types, Literals and Expressions

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 1](01-first-program.md).
- **Goals**:
  1. Know Zynx's core primitive types and exact byte sizes on 64-bit targets.
  2. Memorize literal syntax and limits (hex, `_`, `\xNN`, no `0b`/`0o`, no direct `-2^63` literal).
  3. Distinguish mutable declarations, immutable `val`, implicit declarations, and `--strict` (`E0243`).
  4. Predict operator precedence (13 levels) and wrapping vs trapping arithmetic.

> **New terms in this chapter**: [Scope](glossary.md#scope) · [Type inference](glossary.md#type-inference) · [Boxed `any`](glossary.md#any)

---

## 2. Core Model: Raw Values in Memory `Core` { #core-model }

All default targets (`windows-x64`, `linux-x64`, `macos-arm64`) are **64-bit**:

```text
int   (8B): [ b0 b1 b2 b3 b4 b5 b6 b7 ]   64-bit signed two's complement
float (8B): [ b0 b1 b2 b3 b4 b5 b6 b7 ]   IEEE-754 double precision
u8    (1B): [ b0 ]                        0..255 unsigned byte
bool  (1B): [ 00 or 01 ]                  boolean truth value
str  (16B): [ ptr: *u8 (8B) | len: int (8B) ]   UTF-8 byte slice view
any  (24B): [ tag (8B) | payload (16B) ]  (covered in Chapter 5)        tagged runtime box
```

- `int` `+`, `-`, `*`, and shifts wrap in two's complement (no overflow trap).
- `u8` arithmetic wraps modulo `256`.
- `/` and `%` perform **runtime safety checks by default**: divide-by-zero or `INT_MIN / -1` traps to stderr with exit code **`101`** (disabled by `--unchecked`).

---

## 3. Variable Declarations: `int x`, `val`, and Implicit Locals `Core` { #declarations }

```zynx
import "std/console";

fn main() => int {
    int qty = 3;                 // explicit type, mutable
    val int unitPrice = 12;      // explicit type, immutable
    val tax = 2;                 // inferred type, immutable
    int subtotal = qty * unitPrice;  // preferred explicit decl; omitting type fails under --strict (E0243)  // implicit local (allowed by default; E0243 under --strict)

    qty = qty + 1;               // OK: mutable
    subtotal += tax;             // compound assignment

    printf("qty={} subtotal={}\n", qty, subtotal);
    return 0;
}
```

Expected output:

```text
qty=4 subtotal=38
```

> Key distinction: `val` forbids reassignment (`E0204`). For `x = expr;`, `sema` checks the lexical scope chain first: if `x` exists, it assigns; otherwise in default mode it introduces a new local.

Use `zynxc build --strict ...` in engineering projects to catch typos like `conut = 2;` with `E0243` and automatic `did you mean 'count'?` hints (edit distance ≤ 2).

---

## 4. Literals and the 43 Reserved Keywords `Core` { #literals-and-keywords }

| Kind | Examples | Rules & Limits |
| --- | --- | --- |
| Integer | `42`, `1_000_000`, `0xFF_00`, `0b1010`, `0o755` | Decimal, `0x`/`0X`, `0b`/`0B`, `0o`/`0O`; `_` separators allowed; `0.5.0+` allows direct `-9223372036854775808` (bare `9223372036854775808` requires `u64`) |
| Char | `'a'`, `'\n'`, `'\x41'` | `0.5.0+` single-byte ASCII/escape literal (default `u8`, infers into expected integer types; empty, multi-byte, and Unicode `'\u{...}'` rejected with `E0004`) |
| Float | `1.5`, `1e9`, `1.5e-3` | Digits required after `.`; must be finite |
| String | `"hello\n"`, `"\x41"` | Double-quoted UTF-8; `\\` `\"` `\'` `\n` `\r` `\t` `\0` `\xNN`; no raw newlines |
| Bool / Null | `true`, `false`, `null` | Keywords; no raw strings |

> Since `0.5.0`, `int minInt = -9223372036854775808;` works directly (`INT_MIN`). Bare positive `9223372036854775808` is allowed only in a `u64` context (otherwise `E0005`).

### Example: `0b`, `0o`, Single-Byte Chars, and `INT_MIN` (`0.5.0`)

```zynx
import "std/console";

fn main() => int {
    int mask = 0b1010_0101;
    int mode = 0o755;
    u8 ch = 'A';
    int code = 'Z';
    int minInt = -9223372036854775808;
    printf("mask={} mode={} ch={} code={} minInt={}\n", mask, mode, ch, code, minInt);
    return 0;
}
```

Expected output:

```text
mask=165 mode=493 ch=65 code=90 minInt=-9223372036854775808
```

### All 43 Keywords
- **Core (28)**: `import` `fn` `struct` `enum` `match` `defer` `return` `if` `else` `loop` `while` `for` `goto` `break` `continue` `val` `true` `false` `null` `as` `sizeof` `int` `u8` `float` `bool` `str` `void` `any`
- **OOP / Link / `try` (15)**: `class` `interface` `pub` `private` `protected` `virtual` `override` `static` `this` `super` `new` `delete` `is` `link` `try`

`extern`, `export`, `repr`, `error`, `Fn`, and fixed-width names (`i8`–`u64`, `f32`, `f64`) are **not** reserved keywords.

---

## 5. Operator Precedence in Action `Core` { #precedence }

Zynx has 13 precedence levels (full table in [Appendix A](appendix-a-grammar-and-cli.md)). Key traps:
1. Unary operators bind tighter than `as`: `-x as int` parses as `(-x) as int`.
2. Assignment is a statement, not an expression (`a = b = c;` is illegal).
3. `&&` and `||` short-circuit and bind looser than `==`/`<` and bitwise `&`/`|`.

```zynx
import "std/console";

fn main() => int {
    int a = 6;
    int b = 3;
    int p1 = a + b * 2;        // 12
    int p2 = (a + b) * 2;      // 18
    int bits = 1 | 2 & 3;      // 3 (`&` binds tighter than `|`)
    bool sc = (b != 0) && (a / b == 2);
    u8 wrap = (255 as u8) + (2 as u8);  // wraps mod 256 -> 1
    str hex = "\x41\x42\x43";  // "ABC"

    printf("p1={} p2={} bits={} sc={} wrap={} hex={}\n", p1, p2, bits, sc, wrap, hex);
    return 0;
}
```

Expected output:

```text
p1=12 p2=18 bits=3 sc=true wrap=1 hex=ABC
```

---

## 6. Under the Hood `Deep Dive` { #under-the-hood }

- **Lexing**: The shared lexer emits tokens while preserving comment trivia losslessly for `zxfmt` and `zxdoc`. `\xNN` decodes to Unicode scalar `U+00NN` encoded as UTF-8.
- **Sema**: Every AST expression records its inferred type in the arena. Without `--unchecked`, division and remainder emit explicit checks for zero and `INT_MIN / -1`.
- **Statement-only assignment**: Eliminates C's classic `if (x = 1)` bug and simplifies evaluation ordering.

---

## 7. Common Errors & Debugging `Core` { #common-errors }

```text
error[E0204]: cannot assign to immutable binding 'tax'
```
- Remove `val` or introduce a new variable.

```text
error[E0243]: implicit variable declaration 'conut' is forbidden in --strict mode (did you mean 'count'?)
```
- Fix the typo or add an explicit type.

```text
error[E0005]: invalid integer literal
```
- Caused by `0b1010`, `0o755`, or overflowing `i64::MAX`.

```text
panic: division by zero
```
- Exits with code `101` without running `defer` or destructors.

---

## 8. Tiered Exercises `Optional` { #exercises }

1. **Starter**: Build a small receipt calculator mixing `val` and mutable variables.
2. **Intermediate**: Demonstrate `u8` wraparound and guard division against both `0` and `INT_MIN / -1`.
3. **Challenge**: Write a mixed `&`, `==`, `&&` expression, predict the result by hand, verify with `zynxc run`, and compile with `--strict`.

<details>
<summary>Hints (click to expand)</summary>

- Write `INT_MIN` directly as `int minInt = -9223372036854775808;` (`0.5.0+`).
- `==` binds tighter than `&`, so always write `(a & 1) == 0`.

</details>

---

## 9. Cheat Sheet `Core` { #cheat-sheet }

| Topic | Rule |
| --- | --- |
| Default primitives | `int` (8B signed), `u8` (1B unsigned), `float` (8B IEEE-754) |
| Declarations | `int x = 1;` / `val x = 1;` / `val int x = 1;` / implicit `x = 1;` |
| Integer literals | Decimal, `0x`, `0b`, `0o`, `_` allowed (`0.5.0+`) |
| Arithmetic trap | Divide/modulo by zero or `INT_MIN / -1` → exit `101` |
| Next | [Chapter 3: Fixed-Width Numeric Types, Casts and Bitwise Ops](03-fixed-width-and-casts.md) |

---

## Additional Semantic Notes (Nested Implicit Decls, `++`/`--`, Shifts, Float Specials) `Deep Dive` { #supplement-notes }

- **Implicit declarations in nested blocks**: Writing `x = 1;` searches enclosing scopes first—**if `x` already exists in an outer scope it mutates it; only when absent does it declare a new local in the inner block**. Prefer explicit types and `--strict` (`E0243`).
- **Prefix/postfix `++` and `--`**: Require a mutable lvalue (`E0204` on `val`, `E0205` on non-lvalue). They appear in `std/` internals; prefer `i += 1;` in app code.
- **Shift amounts**: Shifting a 64-bit integer by `< 0` or `>= 64` is unchecked at runtime (hardware-defined). Keep shift counts in `0..63`.
- **Float overflow / `NaN` / `inf`**: Non-finite literals such as `1e999` are rejected; runtime float overflow or div-by-zero yields IEEE-754 `inf`/`NaN` (`NaN != NaN` is `true`).
