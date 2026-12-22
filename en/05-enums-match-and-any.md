# Chapter 5: Enums, Exhaustive `match` and Boxed `any`

[← Previous](04-control-flow-and-expressions.md) | [Home](../README.en.md) | [Next →](06-option-result-and-try.md)

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 4](04-control-flow-and-expressions.md).
- **Goals**:
  1. Model mutually exclusive states with payload-bearing `enum` sum types.
  2. Master all 4 `match` patterns and compiler-enforced exhaustiveness (`E0213`).
  3. Understand the 24-byte `any` runtime box, supported boxed types, and runtime type matching.

> **New terms in this chapter**: [`enum` / Sum type](glossary.md#enum) · [Exhaustive `match`](glossary.md#match) · [Boxed `any`](glossary.md#any)

---

## 2. Core Model: Sum Types and Tagged Unions `Deep Dive` { #core-model }

In C, representing "nil, integer, or string" requires a manual `struct { int kind; int n; char* s; }`, inviting mismatched reads. Zynx binds the tag and at most one payload together and checks every `match` exhaustively:

```text
enum Value { Nil, Int(int), Str(str) }

Memory layout (aligned to largest variant):
[ tag (discriminator) | payload (largest variant 16B str; Int uses first 8B) ]

any box (fixed 24 bytes):
[ tag (8B: type ID) | payload (16B: int/u8/float/bool/str) ]
```

- **Construction** always requires the enum prefix: `Value::Int(42)`, `Value::Nil`.
- **`match` patterns** omit the enum prefix: write `Int(n)`, `Nil`.

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: Payload `enum` and Exhaustive `match`

```zynx
import "std/console";

enum Token {
    Eof,
    Num(int),
    Word(str),
    Flag(bool),
}

fn describe(Token tok) => str {
    return match tok {
        Eof => "end of input",
        Num(n) => {
            if n == 0 { "zero" } else { "number" }
        },
        Word(w) => w,
        Flag(b) => if b { "true-flag" } else { "false-flag" },
    };
}

fn main() => int {
    printf("{}\n", describe(Token::Eof));
    printf("{}\n", describe(Token::Num(0)));
    printf("{}\n", describe(Token::Word("zynx")));
    printf("{}\n", describe(Token::Flag(true)));
    return 0;
}
```

Expected output:

```text
end of input
zero
zynx
true-flag
```

### Example 2: Literal Matching, Wildcard `_`, and `any` Unboxing

`any` automatically boxes 5 primitive types (`int`, `u8`, `float`, `bool`, `str`), which power `std/console::printf(str, ...any)`:

```zynx
import "std/console";

fn formatAny(any v) => str {
    return match v {
        int n => if n > 0 { "pos-int" } else { "nonpos-int" },
        u8 b => "byte",
        float f => "float",
        bool flag => if flag { "yes" } else { "no" },
        str s => s,
    };
}

fn classifyCode(int code) => str {
    return match code {
        0 => "ok",
        1 => "err",
        101 => "runtime-trap",
        _ => "other",
    };
}

fn main() => int {
    any a1 = 42;
    any a2 = "hello";
    any a3 = 7 as u8;
    any a4 = 3.14;
    any a5 = true;
    printf("{} {} {} {} {}\n", formatAny(a1), formatAny(a2), formatAny(a3), formatAny(a4), formatAny(a5));
    printf("{}\n", classifyCode(101));
    return 0;
}
```

Expected output:

```text
pos-int hello byte float yes
runtime-trap
```

> Exhaustiveness rules:
> - `enum`: cover every variant, or include `_`.
> - `any`: cover all 5 types (`int`, `u8`, `float`, `bool`, `str`), or include `_`.
> - Literals (int/float/str/bool): must include `_`.

---

## 4. Under the Hood & Limits `Deep Dive` { #under-the-hood }

- **4 pattern kinds**:
  1. `_` wildcard
  2. `Type ident` (runtime unboxing for `any`)
  3. `IDENT` or `IDENT(binding)` (enum variant or catch-all binding)
  4. Literal (`INT`, `FLOAT`, `STRING`, `true`, `false`, `null`)
- **Not supported**: nested patterns (`Some(Ok(x))`), range patterns (`1..10`), or `|` OR-patterns.
- **One payload max per variant**: wrap multiple fields in a `struct` first.
- Empty enums and infinite by-value recursion trigger `E0212`.

---

## 5. Common Errors & Debugging `Core` { #common-errors }

```text
error[E0213]: non-exhaustive match expression
```
- Avoid lazy `_ =>` arms on enums so newly added variants become compile-time reminders.

```text
error[E0211]: invalid enum constructor
```
- Ensure `EnumName::` prefix is present and payload arity matches.

---

## 6. Comparison & Exercises `Optional` { #comparison-and-exercises }

| Language | Sum Type | Exhaustiveness | `any` Unboxing |
| --- | --- | --- | --- |
| **Zynx** | `enum` (single payload) | Compile-time `E0213` | Built-in 5-type `match` |
| **C** | Manual `struct + union` | None | Untyped `void*` |
| **Rust** | `enum` (nested/multi-field) | Compile-time | `Box<dyn Any>` downcast |

### Exercises
1. **Starter**: Define `enum Expr { Num(int), Neg(int), AddZero(int) }` and evaluate it with `match`.
2. **Intermediate**: Write `printAnyTag(any v)` printing the type tag and value.
3. **Challenge**: Define `struct RectSize { float w; float h; }` and `enum Shape { Circle(float), Rect(RectSize) }`, then compute area.

<details>
<summary>Hints (click to expand)</summary>

- `Rect(r) => r.w * r.h`; `Circle(rad) => 3.141592653589793 * rad * rad` (`std/math::PI` arrives in Chapter 17).

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Action | Syntax |
| --- | --- |
| Construct | `Enum::Variant` / `Enum::Variant(val)` |
| Match | `match x { Variant(v) => expr, _ => fallback }` |
| `any` types | `int`, `u8`, `float`, `bool`, `str` |
| Error codes | `E0211` (ctor), `E0212` (empty/recursive), `E0213` (non-exhaustive) |
| Next | [Chapter 6: Option<T>, Result<T, E>, try and !!](06-option-result-and-try.md) |

---

[← Previous](04-control-flow-and-expressions.md) | [Home](../README.en.md) | [Next: Option<T>, Result<T, E>, try and !! →](06-option-result-and-try.md)

## Enum Layout & `match` Pattern Traps `Deep Dive` { #supplement-notes }

- **Exact `enum` layout**: 32-bit `tag` at offset `0`, payload at `align_up(4, payload_align)`. Measured sizes (no niche optimization): unit enum `4B`, `Option<u8>` `8B`, `Option<int>` `16B`, `Result<int, str>` `24B`.
- **Bare `IDENT` typo trap**: If a pattern `IDENT` does not match a known variant (or the scrutinee is not an enum), it silently binds the whole value instead of erroring. Double-check variant spelling!
- **Unsupported `match` features**: No guards, no nested/range/`|` patterns; float matching uses IEEE-754 equality (do not rely on matching `NaN`).
