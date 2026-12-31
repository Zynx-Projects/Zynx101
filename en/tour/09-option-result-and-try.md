# 09 Option<T>, Result<T, E>, try & !!

> **In one sentence**: Handle recoverable errors with generic `Option<T>`, `Result<T, E>`, `try` expressions/blocks, and `fn main() => Result<int, E>`, plus `!!` and `--strict` `W0204`. · **Time**: 10 min · **Prereq**: [08 Enums, Exhaustive match & any](08-enums-match-and-any.md)

## 1. Run It First

```zynx
import "std/io/console";
import "std/core/option";
import "std/core/result";

fn safe_div(int a, int b) => Result<int, str> {
    if b == 0 {
        return Result::Err("division by zero");
    }
    return Result::Ok(a / b);
}

fn compute(int a, int b) => Result<int, str> {
    val q = try safe_div(a, b);
    return Result::Ok(q + 1);
}

fn main() => Result<int, str> {
    val opt = Option<int>::Some(9);
    val ov = unwrapOr(opt, 0);
    val ans = try compute(20, 4);
    printf("opt={ov} ans={ans}\n");
    return Result::Ok(0);
}
```

Expected output:

```text
opt=9 ans=6
```

**Try it**: change `compute(20, 4)` to `compute(20, 0)` and watch `main` print the error to `stderr` and exit with code **`1`**.

## 2. `Option`, `Result`, `try` Blocks & `!!`

### 2.1 `Option<T>` and `Result<T, E>` (with `IoError`)

`std/core/option` provides `isSome`, `isNone`, and `unwrapOr` (plus `option_is_some` / `option_is_none` / `option_unwrap_or`). `std/core/result` defines `Result<T, E>`, `IoError` (`NotFound` / `PermissionDenied` / `Other(str)`), `fs_read_file`, and `fs_write_file`.

```zynx
import "std/io/console";
import "std/core/option";
import "std/core/result";

fn describe_io(Result<str, IoError> r) => str {
    return match r {
        Ok(text) => text,
        Err(err) => match err {
            NotFound => "missing",
            PermissionDenied => "denied",
            Other(msg) => msg,
        },
    };
}

fn main() => int {
    Option<int> none_val = Option::None;
    printf("has={} fallback={} io={}\n", isSome(none_val), unwrapOr(none_val, -1), describe_io(Result<str, IoError>::Err(IoError::NotFound)));
    return 0;
}
```

Expected output:

```text
has=false fallback=-1 io=missing
```

### 2.2 `try { ... }` Block Expressions

`try { ... }` captures multiple `try` operations into one local expression: on `Err(e)` it runs only the `defer`s/destructors registered inside the block and evaluates to `Err(e)`; on success it evaluates to `Ok(tail)`.

```zynx
import "std/io/console";
import "std/core/result";

fn parse_pos(int x) => Result<int, str> {
    if x <= 0 { return Result::Err("must be positive"); }
    return Result::Ok(x);
}

fn main() => int {
    Result<int, str> sum = try {
        val a = try parse_pos(3);
        val b = try parse_pos(7);
        a + b
    };
    printf("ok={} val={}\n", result_is_ok(sum), result_unwrap_or(sum, -1));
    return 0;
}
```

Expected output:

```text
ok=true val=10
```

### 2.3 Postfix `!!` & `--strict` `W0204` / `@allow("unwrap")`

`expr!!` unwraps `Option<T>`, `*T`, or `[]T`, trapping with exit code **`101`** on `None`/`null`. Under `--strict`, `!!` emits warning **`W0204`** unless the enclosing top-level function carries `@allow("unwrap")`.

```zynx
// flags: --strict
import "std/io/console";
import "std/core/option";

@allow("unwrap")
fn must_get(Option<int> o) => int => o!!;

fn main() => int {
    printf("val={}\n", must_get(Option<int>::Some(42)));
    return 0;
}
```

Expected output:

```text
val=42
```

## 3. Common Compiler Errors (`E0240`–`E0242`)

### 3.1 `try` Outside a `Result`-Returning Function (`E0240`)

```zynx
// expect-error: E0240
import "std/core/result";

fn fail() => Result<int, str> => Result::Err("boom");

fn main() => int {
    val x = try fail();
    return x;
}
```

**Fix**: change `main` to `fn main() => Result<int, str>`, or wrap the call in a `try { ... }` block.

### 3.2 Non-`Result` Operand (`E0241`) & Error Type Mismatch (`E0242`)

```zynx
// expect-error: E0241
import "std/core/result";

fn main() => Result<int, str> {
    val x = try 42;
    return Result::Ok(x);
}
```

**Fix**: apply `try` only to `Result<T, E>`. If the error type `E` differs from the enclosing function or `try` block, `E0242` is emitted (convert via `match`):

```zynx
// expect-error: E0242
import "std/core/result";

fn int_err() => Result<int, int> => Result::Err(404);

fn main() => Result<int, str> {
    val x = try int_err();
    return Result::Ok(x);
}
```

## 4. Deeper: Propagation & Comparison

<details>
<summary>Deeper: Cleanup semantics and C / Rust / Go comparison</summary>

- `try` returns normally on `Err(e)`, running LIFO `defer`s and RAII destructors with zero unwinding tables.
- `!!`, bounds failures, and div-by-zero are immediate safety traps (print to `stderr`, exit `101`, **skip** `defer`/destructors).
- Returning `Err(e)` from `fn main() => Result<int, E>` prints an error summary to `stderr` and exits `1`.

| Feature | Zynx | C | Rust | Go |
| --- | --- | --- | --- | --- |
| Optional | `Option<T>` | `NULL` / sentinel | `Option<T>` | Pointer / `(T, bool)` |
| Propagation | Prefix `try expr` / `try { ... }` | `if (err) return err;` | Postfix `expr?` | `if err != nil { return err }` |
| Unwrap trap | Postfix `expr!!` (`W0204` in `--strict`) | Dereference (UB) | `.unwrap()` | Type assertion panic |
| Trap exit | `Result` returns; traps exit `101` | Custom | panic `101` | panic `2` |

</details>

## 5. Exercises

1. **Basic**: Write `safe_index([]int xs, int i) => Option<int>` returning `Option::None` when out of bounds.
   <details><summary>Hint</summary>`if i < 0 || i >= xs.len { return Option::None; }`.</details>
2. **Intermediate**: Call `safe_div` twice inside `try { ... }` with the second dividing by `0`, asserting `result_is_err` is `true`.
   <details><summary>Hint</summary>Leave `a + b` as the trailing expression with no semicolon.</details>
3. **Debug**: Remove `@allow("unwrap")` above, build with `zynxc build --strict`, and verify `warning[W0204]` still produces exit code `0`.
   <details><summary>Hint</summary>Warnings do not fail compilation.</details>

## 6. Cheat Sheet & Next Step

| Form | Meaning |
| --- | --- |
| `Option::Some(v)` / `Option::None` | Optional value (`isSome`/`unwrapOr`) |
| `Result::Ok(v)` / `Result::Err(e)` | Fallible result (incl. `IoError`) |
| `try expr` / `try { ... }` | Short-circuit propagation (`E0240`/`E0241`/`E0242`) |
| `expr!!` + `@allow("unwrap")` | Unwrap trap (`W0204` in `--strict`) |
| `fn main() => Result<int, E>` | `Ok(code)` exits `code`; `Err` logs and exits `1` |

- Next step → [10 Generics, Monomorphization & where Bounds](10-generics-and-where.md)
