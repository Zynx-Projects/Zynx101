# 02 Variables, Primitives & Literals

> **In one sentence**: Learn Zynx's five core primitive types, `val` vs implicit declarations, `--strict` `E0243`, all literal forms, and the 43 keywords. · **Time**: 8 min · **Prereq**: [01 Console I/O & Unified printf](01-console-and-printf.md)

## 1. Run It First

```zynx
import "std/io/console";

fn main() => int {
    val int limit = 1_000;
    val mask = 0b1010_0101;
    val perm = 0o755;
    val min_i64 = -9223372036854775808;
    u8 ch = 'a';
    float ratio = 1.5e-2;
    bool ready = true;
    str label = "ok";

    printf("limit={limit} mask={mask} perm={perm}\n");
    printf("min={min_i64} ch={ch} ratio={ratio%.3} ready={ready} label={label}\n");
    return 0;
}
```

Expected output:

```text
limit=1000 mask=165 perm=493
min=-9223372036854775808 ch=97 ratio=0.015 ready=true label=ok
```

**Try it**: add `u64 top = 9223372036854775808;` and print it with `printf("%u\n", top)`.

## 2. Variable Declarations & Literals

### 2.1 Three Forms & `val` Immutability

| Form | Mutability | Type | Notes |
| --- | --- | --- | --- |
| `val int x = 1;` / `val x = 1;` | Immutable | Explicit / inferred | Preferred default |
| `int x = 1;` | Mutable | Explicit | Allows reassignment and `++` / `--` |
| `x = 1;` | Mutable | Inferred (implicit decl) | Declares if absent; rejected with `E0243` under `--strict` |

```zynx
import "std/io/console";

fn main() => int {
    val base = 10;
    count = 1;       // implicit declaration (allowed without --strict)
    count += base;   // count exists, so this reassigns
    printf("count={count}\n");
    return 0;
}
```

Expected output:

```text
count=11
```

### 2.2 Core Primitive Types

| Type | Size | Meaning |
| --- | ---: | --- |
| `int` | 8B | Signed 64-bit two's-complement integer (alias of `i64`) |
| `u8` | 1B | Unsigned 8-bit byte (default type for char literals) |
| `float` | 8B | IEEE-754 double-precision float (alias of `f64`) |
| `bool` | 1B | `true` / `false` |
| `str` | 16B | UTF-8 byte slice `{ *u8 ptr, int len }` |

> Two additional built-in types round out the core: `void` (0B, no value) and `any` (24B dynamic tagged box, see [08 Enums, match & any](08-enums-match-and-any.md)).

### 2.3 All Literal Forms

```zynx
import "std/io/console";

fn main() => int {
    val bin = 0b1111_0000;
    val oct = 0o644;
    val hex = 0xDEAD_BEEF;
    val neg_min = -9223372036854775808;
    u64 hi = 9223372036854775808; // bare 2^63 is valid only for u64
    u8 nl = '\n';
    u8 hex_ch = '\x41';
    str utf8 = "你好\x21";

    printf("bin={bin} oct={oct} hex=%#x\n", hex);
    printf("min={neg_min} hi=%u nl={nl} ch=%c utf8={utf8} bytes={}\n", hi, hex_ch, utf8.len);
    return 0;
}
```

Expected output:

```text
bin=240 oct=420 hex=0xdeadbeef
min=-9223372036854775808 hi=9223372036854775808 nl=10 ch=A utf8=你好! bytes=7
```

- Integers support decimal, `0b`/`0B`, `0o`/`0O`, `0x`/`0X`, and `_` separators. `-9223372036854775808` is folded directly by the parser as `INT_MIN` (including inside `match` patterns).
- Character literals (`'a'`, `'\n'`, `'\x41'`) are **single-byte** values defaulting to `u8`. Empty `''`, multi-char `'ab'`, and Unicode `'\u{...}'` are disallowed.
- Strings support `\\`, `\"`, `\'`, `\n`, `\r`, `\t`, `\0`, `\xNN`, and Unicode escapes **`\uXXXX`** / **`\u{H...}`** (surrogates and out-of-range code points fail with `E0004`).
- Rust-style multiline raw strings **`r"..."`** and **`r#"..."#`** (up to 255 `#` delimiters) preserve backslashes and newlines verbatim:

```zynx
import "std/io/console";

fn main() => int {
    str raw = r#"path = C:\zynx\std, quote = "ok""#;
    str uni = "\u{1F600} \u0041";
    printf("{raw}\n{uni}\n");
    return 0;
}
```

## 3. Common Compiler Errors

### 3.1 Implicit Declaration Under `--strict` (`E0243`)

```zynx
// expect-error: E0243
// flags: --strict
import "std/io/console";

fn main() => int {
    val count = 1;
    conut = 2; // typo triggers E0243 with suggestion for 'count'
    return count;
}
```

Typical output:

```text
error[E0243]: implicit variable declaration 'conut' is forbidden under --strict; did you mean 'count'?
```

**Fix**: fix the typo to `count = 2;` (removing `val` if reassignment is intended), or declare new variables with an explicit type or `val`.

### 3.2 Bare Positive `9223372036854775808` Overflows Signed `int` (`E0005`)

```zynx
// expect-error: E0005
import "std/io/console";

fn main() => int {
    val x = 9223372036854775808;
    println("unreachable");
    return 0;
}
```

**Fix**: write `-9223372036854775808` for signed `INT_MIN`, or annotate `u64 x = 9223372036854775808;` for unsigned `2^63`.

## 4. Deeper: All 43 Keywords & Language Comparison

<details>
<summary>Deeper: Complete list of 43 reserved keywords and C / Rust / Go comparison</summary>

- **Core (28)**: `import` `fn` `struct` `enum` `match` `defer` `return` `if` `else` `loop` `while` `for` `goto` `break` `continue` `val` `true` `false` `null` `as` `sizeof` `int` `u8` `float` `bool` `str` `void` `any`
- **OOP / Link / Errors (15)**: `class` `interface` `pub` `private` `protected` `virtual` `override` `static` `this` `super` `new` `delete` `is` `link` `try`
- `i8`/`i16`/`i32`/`i64`/`u16`/`u32`/`u64`/`f32`/`f64`, `where`, `async`/`await`, and `Fn` are **not** reserved keywords; they are resolved contextually in sema/parser.

| Feature | Zynx | C | Rust | Go |
| --- | --- | --- | --- | --- |
| Immutable binding | `val x = 1;` | `const int x = 1;` | `let x = 1;` | None (only `const`) |
| Implicit decl | Allowed by default; `E0243` in `--strict` | Disallowed | Disallowed | `x := 1` |
| `INT_MIN` literal | `-9223372036854775808` | Usually `INT64_MIN` | `-9223372036854775808i64` | `-9223372036854775808` |
| Char literal | Single-byte `'a'` (`u8`) | `int` | 4B Unicode `char` | 4B `rune` |

</details>

## 5. Exercises

1. **Basic**: Write `42` in `0b`, `0o`, and `0x` and assert equality via `printf`.
   <details><summary>Hint</summary>`0b10_1010`, `0o52`, `0x2A`.</details>
2. **Intermediate**: Compile with `--strict`: declare a mutable `u8 c = 'A';`, add `32`, and print it as `'a'`.
   <details><summary>Hint</summary>Use `u8 c = 'A'; c += 32;` and `%c` in `printf`.</details>
3. **Debug**: Reassign a `val` variable and observe error `E0204`.
   <details><summary>Hint</summary>`val` forbids reassignment as well as `++`/`--`.</details>

## 6. Cheat Sheet & Next Step

| Concept | Syntax |
| --- | --- |
| Immutable / mutable | `val x = 1;` / `int x = 1;` |
| Strict mode | `zynxc build --strict file.zx -o out` (`E0243` on implicit decl) |
| Radix literals | `0b1010`, `0o755`, `0xFF`, `1_000_000` |
| Extreme values | `-9223372036854775808` (`int`), `u64 x = 9223372036854775808;` |

- Next step → [03 Fixed-Width Types, Casts & Precedence](03-fixed-width-and-casts.md)
