# 07 Slices, UTF-8 Strings & Ownership

> **In one sentence**: Distinguish `[]T` (24B), `str` (16B), and heap-owning `String`/`StringBuilder`, and master `std/text/string` APIs plus `str_free` rules. · **Time**: 10 min · **Prereq**: [06 Structs & `this` Extension Functions](06-structs-and-methods.md)

## 1. Run It First

```zynx
import "std/io/console";
import "std/core/mem";
import "std/text/string";
import "std/collections/vec";

fn main() => int {
    []int nums = [10, 20, 30];
    str msg = "a,b,c";
    Vec<str> parts = Vec<str>();
    split(msg, ",", &parts);
    str joined = join(parts.asSlice(), " | ");
    str replaced = replace(joined, "b", "B");

    String out = String("result=");
    out.append(replaced);
    println(out.view());
    printf("nums.len={} msg.bytes={}\n", nums.len, msg.len);

    str_free(joined);
    str_free(replaced);
    return 0;
}
```

Expected output:

```text
result=a | B | c
nums.len=3 msg.bytes=5
```

**Try it**: change `msg` to `"你好"` and notice `msg.len` is `6` (UTF-8 byte length, not code points `2`), while `msg[0]` yields a `u8` byte.

## 2. Slices, `std/text/string` & Ownership

### 2.1 `[]T` Slices & `str` Byte Indexing

Indexing `[]T` and `str` is bounds-checked by default; out-of-bounds access prints the location to `stderr` and exits with code **`101`**. Empty slice literals `[]` require an explicit element type.

```zynx
import "std/io/console";

fn main() => int {
    []int xs = [3, 6, 9];
    []int empty = [];
    str s = "你好";
    printf("xs[1]={} empty.len={} utf8_bytes={} b0={}\n", xs[1], empty.len, s.len, s[0]);
    return 0;
}
```

Expected output:

```text
xs[1]=6 empty.len=0 utf8_bytes=6 b0=228
```

### 2.2 RAII `String` / `StringBuilder` & Numeric Parsing / Formatting

`String` and `StringBuilder` free their heap buffers automatically via their destructors; `view()` returns a borrowed `str` valid only while the owner lives unmodified. `parseInt` / `parseFloat` return `Result`, while `formatFloat` returns a heap-owned `str` (release with `str_free`).

```zynx
import "std/io/console";
import "std/core/mem";
import "std/core/result";
import "std/text/string";

fn main() => int {
    StringBuilder sb = StringBuilder();
    sb.append("sum=");
    sb.append_int(42);

    val n = match parseInt(" -128 ") { Ok(v) => v, Err(_) => 0 };
    val f = match parseFloat("3.25") { Ok(v) => v, Err(_) => 0.0 };
    str fs = formatFloat(f, 2);
    val head = sb.view();
    printf("{head} n={n} fs={fs}\n");
    str_free(fs);
    return 0;
}
```

Expected output:

```text
sum=42 n=-128 fs=3.25
```

### 2.3 Borrowed vs Heap-Owned `str`

| Source | Ownership | Cleanup |
| --- | --- | --- |
| String literals, `arg_get`, `env_get`, `split` elements, `String.view()` | **Borrowed** | **Never** call `str_free` |
| `join`, `replace`, `strDup`, `formatFloat`, `read_line_checked` (when `true`) | **Heap-owned** | Call `str_free(s)` (or transfer via `String.adoptOwned(s)`) |
| `String`, `StringBuilder` | RAII object | Destroyed automatically on scope exit |

## 3. Common Compiler Errors

### 3.1 Empty Slice Without Type Context (`E0203`)

```zynx
// expect-error: E0203
fn main() => int {
    val xs = [];
    return 0;
}
```

**Fix**: annotate the slice type explicitly, e.g. `[]int xs = [];`.

### 3.2 Using a Moved `String` (`E0252`)

```zynx
// expect-error: E0252
import "std/text/string";

fn main() => int {
    String a = String("hi");
    String b = a; // transfers ownership to b (drop_flag prevents double-free)
    return a.len() + b.len(); // E0252: use of moved value 'a'
}
```

**Fix**: pass a borrowed view via `a.view()` or share by pointer (see [13 Classes, Interfaces & `E0248`](13-classes-and-interfaces.md)).

## 4. Deeper: 24B / 16B Memory Layout & Comparison

<details>
<summary>Deeper: ABI layout of <code>[]T</code> and <code>str</code> and C / Rust / Go comparison</summary>

```text
str (16B, align 8)                []T (24B, align 8)
┌──────────┬──────────┐           ┌──────────┬──────────┬──────────┐
│ *u8 ptr  │ int len  │           │ *T ptr   │ int len  │ int cap  │
│ offset 0 │ offset 8 │           │ offset 0 │ offset 8 │ offset 16│
└──────────┴──────────┘           └──────────┴──────────┴──────────┘
```

- `str` carries no heap-ownership flag; follow each API's ownership contract for `str_free`.
- `str[i]` returns a `u8` byte rather than a Unicode scalar; multibyte UTF-8 characters span multiple indices.

| Feature | Zynx | C | Rust | Go |
| --- | --- | --- | --- | --- |
| Slice header | 24B (ptr/len/cap) | pointer + separate len | 16B (ptr/len) | 24B (ptr/len/cap) |
| Borrowed string | `str` (16B) | `const char*` | `&str` (16B) | `string` (16B, GC) |
| Owned builder | `String` / `StringBuilder` | manual `malloc` | `String` | `strings.Builder` |
| Out-of-bounds | Safety trap (exit `101`) | UB | panic | panic |

</details>

## 5. Exercises

1. **Basic**: Concatenate `"Zynx"`, `"-"`, and `6` using `StringBuilder` and print `view()`.
   <details><summary>Hint</summary>`sb.append("Zynx"); sb.append("-"); sb.append_int(6);`.</details>
2. **Intermediate**: Split `"red:green:blue"` into `Vec<str>`, join with `", "`, and free the joined string.
   <details><summary>Hint</summary>Elements produced by `split` borrow from the source; only `join`'s return needs `str_free`.</details>
3. **Debug**: Transfer `formatFloat(3.14159, 3)` into a `String` via `adoptOwned` so no manual `str_free` is needed.
   <details><summary>Hint</summary>`String s = String(""); s.adoptOwned(formatFloat(3.14159, 3));`.</details>

## 6. Cheat Sheet & Next Step

| Operation | Call |
| --- | --- |
| Split / join | `split(s, sep, &vec)`, `join(slice, sep)` (`str_free` result) |
| Replace / duplicate | `replace(s, old, new)`, `strDup(s)` (`str_free` result) |
| Parse / format numbers | `parseInt(s)`, `parseFloat(s)`, `formatFloat(x, prec)` (`str_free` result) |
| RAII buffers | `String("...")`, `StringBuilder()` (auto-freed) |

- Next step → [08 Enums, Exhaustive match & any](08-enums-match-and-any.md)
