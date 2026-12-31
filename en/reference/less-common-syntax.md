# Less Common Syntax & C-Style Freedom (Zynx `v0.6.0`)

> Valid features that rarely appear in beginner lessons, parser ambiguity guards, and the exact list of constructs **not yet supported** in `v0.6.0`.

## 1. C-Style Freedom Boundary

Zynx keeps C's low-level control-flow feel inside well-defined guardrails:

- **`goto`**: Forward and backward jumps within a function are supported. Undeclared labels or jumping into a nested block/loop emit `E0214`; crossing a `defer` registration emits `E0218`; jumping out of a block with `defer` runs its `defer` handlers in LIFO order.
- **`loop` / paren-free `for` / `while`**: Parentheses around `if`/`while`/`for` headers are optional. Unparenthesized `for` headers forbid bare struct literals to avoid ambiguity with `{`.
- **`++` / `--`**: Both prefix and postfix forms work on mutable lvalues (`val` emits `E0204`, non-lvalue emits `E0205`).
- **Compound assignments**: `+=`, `-=`, `*=`, `/=`, `%=`, `&=`, `|=`, `^=`, `<<=`, `>>=` are statement-level and yield no value.
- **Raw pointer indexing**: `*T` indexing `p[i]` is unchecked (pure C semantics), whereas `[]T` and `str` check bounds by default (exit `101`).

### Runnable Example (`goto`, `loop`, `for`, `++`)

```zynx
import "std/io/console";

fn main() => int {
    int sum = 0;
    for int i = 0; i < 6; i++ {
        if i == 3 {
            continue;
        }
        sum += i;
    }

    int tries = 0;
    loop {
        tries++;
        if tries == 2 {
            goto done;
        }
    }

done:
    printf("sum={} tries={}\n", sum, tries);
    return 0;
}
```

## 2. Easy-to-Miss Lexical Details

- **Nested block comments**: `/* outer /* inner */ still outer */` nests to arbitrary depth; unterminated comments emit `E0002`.
- **Non-keyword identifiers**: `let`, `where`, `async`, `await`, `i32`, `u64`, `f32`, `extern`, `export`, `repr`, `error`, `allow`, `dep`, `bind`, `asm`, and `Fn` are not in the 43 reserved keywords (`where`/`async`/`.await` only activate in their syntactic positions).
- **Separators & `INT_MIN`**: `1_000_000`, `0b1010_0101`, `0o755`, and `0xDEAD_BEEF` are valid; `-9223372036854775808` folds directly in the parser, while bare positive `9223372036854775808` is only accepted when typed as `u64`.
- **`printf` escapes**: `{{` / `}}` escape braces and `%%` escapes percent; mixing `{name}` and `{}` without `%` specifiers warns `W0201`; `{%.2}` / `{score%.2}` are shorthand for `.2f`.

## 3. Ambiguity Guards

| Construct | Rule & Tip |
| --- | --- |
| `if (Node { value: 1, next: null } != null) { ... }` | In `if`/`while`/`match` headers, bare `IDENT {` starts a block; wrap struct literals in parentheses |
| `Option<Option<int>>` | Closing `>>` splits automatically into two `>` tokens inside type/type-arg lists |
| `try ({ ... })` | `try { ... }` is a short-circuiting try-block expression; parenthesize to apply unary `try` to a plain block |
| `(a)` vs `(a, b)` | Single `(a)` is grouping; tuples require 2+ elements (no empty tuple `()`) |
| `fn f() => (int, bool) => (1, true);` | Without a trailing `{` or second `=>`, parser backtracks to a tuple return type; prefer block bodies for complex signatures |
| `alias::Type` vs `std::Type` | Qualify cross-module types with `alias::Type`; `std` is a directory prefix (`std::Type` emits `E0200`) |

## 4. Explicitly Unsupported in `v0.6.0`

> **Note**: `v0.6.0` **does** support contextual `async fn` / `.await` (see [20 Concurrency & `async`](../tour/20-concurrency-and-async.md)) and generic `where T: Bound` constraints (see [10 Generics & `where`](../tour/10-generics-and-where.md)). The items below remain unsupported:

- **Nullability sugar**: No `T?`, safe navigation `?.`, or Elvis `?:` (use `Option<T>`, `match`, or `unwrapOr`).
- **Operator overloading**: No `@operator` customization.
- **Extra string/char literals**: No raw strings (`r"..."`) and no Unicode char escapes `'\u{...}'` (strings support `\xNN` only).
- **Rich match patterns**: No nested patterns, range patterns (`1..=5`), or `|` OR-patterns.
- **Assignment chaining / expression assignment**: No `a = b = c;` or `if (x = f())` (assignment is a statement).
- **`async`/`await` limits**: No generic `async fn`, no `async fn main`, no `.await` inside `for` loops or nested value expressions, no `defer` inside conditional/loop branches of an `async fn`, no borrow-across-await checker, and no partial `~Class()` drop tracking on cancellation (`E0250` on unsupported forms).
- **Borrow checker / exceptions / cycle collector**: No Rust-style borrow checker, no exceptions/unwinding, and no cycle detection in `Rc<T>`/`Arc<T>`.
- **Generic & variadic limits**: No `virtual`/`override` generic methods (`E0231`), no generic/variadic `@extern`/`@export("c")` (`E0216`/`E0225`), and no `_` wildcard in multi-assign destructuring.
- **Unicode identifiers**: Identifiers are ASCII `[A-Za-z_][A-Za-z0-9_]*` only.
