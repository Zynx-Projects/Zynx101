# Appendix C: Less Common Syntax and C-Style Freedom

[← Appendix B](appendix-b-errors-and-stdlib-matrix.md) | [Home](../index.en.md) | [Appendix D →](appendix-d-internals-and-perf.md)

Rarely used valid syntax, low-level C-style freedoms, and unsupported features at a glance.

---

## 1. C-Style Freedom Guarantees

Style is convention and optional lint—never a compile error:

| Capability | Status | Notes |
| --- | --- | --- |
| Raw `*T`, `**T`, unchecked `p[i]` | Preserved | Never forced into safe containers |
| `goto` & intra-function labels | Preserved | Blocks entry into nested blocks (`E0214`) or across `defer` (`E0218`) |
| Implicit local `x = expr;` | Default allowed | Forbidden only with `--strict` (`E0243`) |
| Bitwise, compound assign, `++`/`--` | Preserved | C-compatible |
| `--unchecked` | Preserved | Disables bounds/div-zero/`INT_MIN/-1` traps |
| `sizeof(Type)` & explicit `as` | Preserved | Pointer ↔ `int` casts allowed |
| Arbitrary naming & compact layout | Allowed | `snake_case`, single-letter, dense code all compile |

---

## 2. Compact C-Style Example (Valid & Runnable)

```zynx
import "std/console";
import "std/mem";

fn sumRaw(*int p, int n) => int {
    int i = 0;
    int s = 0;
    int v = 0;
top:
    if i >= n { goto end; }
    v = p[i];
    if (v & 1) == 0 { s += v; }
    i++;
    goto top;
end:
    return s;
}

fn main() => int {
    *int b = allocArray<int>(6);
    int k = 0;
    while k < 6 { b[k] = k + 1; k++; }
    printf("even_sum={}\n", sumRaw(b, 6)); // 12
    free(b as *u8);
    return 0;
}
```

---

## 3. Less Common Valid Syntax Details

1. `loop { ... }` and parenthesis-free C-style/range `for` (`for int i = 0; i < 3; i++ { ... }`, `for ; i < 5; { i++; }`, `for x : slice { ... }`).
2. Arbitrarily nested block comments `/* outer /* inner */ outer */` (`E0002` if unclosed).
3. Non-keyword built-in names: `i8`–`u64`, `f32`, `f64`, `extern`, `export`, `repr`, `error`, `Fn`, `let`.
4. Optional `fn` prefix on bare function pointer types: `(int, int) => int` (capturing closures still require `Fn`).
5. Numeric underscores, bases & char literals: `1_000_000`, `0xDEAD_BEEF`, `0b1010_0101`, `0o755`, direct `-9223372036854775808`, and single-byte ASCII char `'a'` (default `u8`, integer-context inference) are all valid since `0.5.0`.
6. `printf` escaping: `{{`, `}}`, and `%%` produce literal `{`, `}`, and `%`.
7. Top-level `val` constants and mutable globals (constant initializers only).
8. Legacy compatibility APIs (`option_*`, `OptionInt`/`ResultInt`/`ResultStr`, `IntList`/`StrIntMap`).
9. Disambiguation parentheses around struct literals inside `if`/`while`/`match` conditions.

---

## 4. Explicitly Unsupported Features

- No `T?`, `?.`, `?:` (use `Option<T>` + `isSome`/`unwrapOr`/`!!`)
- No `async`/`await` (use `std/thread` / `std/async::Executor`)
- No `@operator` overloading
- No Unicode `'\u{...}'` char literals, raw strings, or triple-quoted strings
- No nested patterns, range patterns `1..10`, or `|` OR-patterns
- No chained assignment `a = b = c;`
- No trait bounds on generics (pass function pointers instead)

---

[← Appendix B](appendix-b-errors-and-stdlib-matrix.md) | [Home](../index.en.md) | [Appendix D: 0.5.0 Compiler Internals and Performance Case Study →](appendix-d-internals-and-perf.md)

> **Opt-in gates & safety note**: Default mode keeps C-style freedom, while opt-in checks (`zynxc build --strict` -> `E0243`, `zxfmt --check`) fail on purpose when enabled. Unchecked raw pointer indexing `*T[i]` and `--unchecked` disable bounds/div-zero traps (except `!!`, which always traps with exit `101`).
