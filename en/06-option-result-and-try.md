# Chapter 6: `Option<T>`, `Result<T, E>`, `try` and `!!`

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 5](05-enums-match-and-any.md).
- **Goals**:
  1. Distinguish missing values (`Option<T>`), recoverable errors (`Result<T, E>`), and unrecoverable traps (exit code `101` / `1`).
  2. Master all three compile-time `try` rules (`E0240`, `E0241`, `E0242`) and LIFO `defer`/RAII cleanup.
  3. Use postfix `!!` safely with `Option<T>`, `*T`, and `[]T`.
  4. Understand `fn main() => Result<int, E>` exit semantics.

> **New terms in this chapter**: [`Option` / `Result`](glossary.md#option-result) · [`try` & `!!`](glossary.md#try-unwrap)

---

## 2. Core Model: No Exceptions, Explicit Control Flow `Core` { #core-model }

Zynx has no `throw` / `try-catch` stack unwinding. Failures fall cleanly into two paths:

```mermaid
flowchart TD
    A["Operation may fail"] --> B{"Recoverable?"}
    B -- "Yes: value may be absent" --> C["Option#lt;T#gt; (Some / None)"]
    B -- "Yes: carries error reason" --> D["Result#lt;T, E#gt; (Ok / Err) + try"]
    B -- "No: violated contract/bug" --> E["!! trap (101) or std/os::panic (1)"]
    D --> F["On Err: runs defer/dtors LIFO, then returns"]
    E --> G["Prints to stderr & exits immediately (no defer/dtors)"]
```

Every point that can exit early is visibly marked with `try` or `!!`.

> Zynx `0.5.0` intentionally omits `T?` nullable sugar in favor of `Option<T>` paired with `isSome`/`isNone`/`unwrapOr` and postfix `!!`.
>
> - `0.4.0` added `try { ... }` block expressions (short-circuiting only block-local `defer`/dtors).
> - `0.5.0` emits `W0204` for bare `!!` under `--strict` (exemptible via function-level `@allow("unwrap")`).
> - Runtime traps print `panic: <reason> at <rel-file>:<line>` (exit `101`, hex addresses with `ZYNX_BACKTRACE=1`/`full`).

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: `Option<T>` and `std/option` Helpers

```zynx
import "std/console";
import "std/option";

fn findPositive(int a, int b) => Option<int> {
    if a > 0 { return Option::Some(a); }
    if b > 0 { return Option::Some(b); }
    return Option::None;
}

fn main() => int {
    Option<int> x = findPositive(-3, 7);
    Option<int> y = findPositive(-3, -1);
    printf("x_some={} x_val={} y_none={} y_or={}\n",
           isSome(x), unwrapOr(x, 0), isNone(y), unwrapOr(y, -99));
    // Unwrap when known to be Some; traps with exit code 101 if None
    int mustX = x!!;
    printf("mustX={}\n", mustX);
    return 0;
}
```

Expected output:

```text
x_some=true x_val=7 y_none=true y_or=-99
mustX=7
```

### Example 2: `Result<T, E>`, `try`, and `main() => Result<int, E>`

```zynx
import "std/console";
import "std/result";

enum MathErr {
    DivByZero,
    NegativeInput,
}

fn safeDiv(int a, int b) => Result<int, MathErr> {
    if b == 0 {
        return Result::Err(MathErr::DivByZero);
    }
    return Result::Ok(a / b);
}

fn computeRatio(int a, int b) => Result<int, MathErr> {
    if a < 0 {
        return Result::Err(MathErr::NegativeInput);
    }
    int q = try safeDiv(a, b);
    return Result::Ok(q * 10);
}

fn main() => Result<int, MathErr> {
    int r = try computeRatio(12, 3);
    printf("ratio={}\n", r);
    match computeRatio(12, 0) {
        Ok(v) => printf("unexpected={}\n", v),
        Err(e) => {
            match e {
                DivByZero => printf("caught DivByZero\n"),
                NegativeInput => printf("caught NegativeInput\n"),
            }
        },
    }
    return Result::Ok(0);
}
```

Expected output:

```text
ratio=40
caught DivByZero
```

### Example 3: Postfix `!!` on `*T`, `[]T`, and `Option<T>`

```zynx
import "std/console";
import "std/option";

fn checkPtr(*int p) => int {
    *int safeP = p!!;
    return *safeP;
}

fn main() => int {
    int n = 42;
    printf("ptr={}\n", checkPtr(&n));
    Option<str> msg = Option::Some("ready");
    printf("msg={}\n", msg!!);
    return 0;
}
```

Expected output:

```text
ptr=42
msg=ready
```

### Example 4: `try { ... }` Block Expressions & `@allow("unwrap")` (`0.4.0` / `0.5.0`)

`try { ... }` scopes early `Err` short-circuits to a single `Result<T, E>` expression whose tail value wraps into `Ok`. Under `--strict`, annotate a function with `@allow("unwrap")` (function-level only) when inside a checked boundary:

```zynx
import "std/console";
import "std/option";
import "std/result";

fn parsePositive(int x) => Result<int, str> {
    if x <= 0 { return Result::Err("non-positive"); }
    return Result::Ok(x);
}

@allow("unwrap")
fn readRequired(Option<int> opt) => int {
    return opt!!;
}

fn main() => int {
    Result<int, str> r = try {
        int a = try parsePositive(10);
        int b = try parsePositive(5);
        a + b
    };
    Option<int> okOpt = Option::Some(42);
    match r {
        Ok(v) => printf("sum={} req={}\n", v, readRequired(okOpt)),
        Err(e) => printf("err={}\n", e),
    }
    return 0;
}
```

Expected output:

```text
sum=15 req=42
```

---

## 4. Under the Hood & Boundaries `Deep Dive` { #under-the-hood }

- **`try` lowering**: Evaluates operand, extracts `Ok(v)`, or runs registered `defer`s and destructors in LIFO order before returning `Result::Err(e)`.
- **`main() => Result<int, E>`**: `Ok(code)` exits with `code`; `Err(_)` prints an error to stderr and exits with `1`.
- **`--strict` & `!!` (`0.5.0+`)**: Under `--strict`, bare `!!` warns `W0204`; annotate the enclosing function with `@allow("unwrap")` (function-level only) when inside a checked boundary. Runtime traps exit `101` with `panic: <reason> at <rel-file>:<line>` (relative path, no host dir embedded).
- **`std/result::IoError`**:
  ```zynx
  // no-compile: built-in std/result definition shown for reference
  pub enum IoError {
      NotFound,
      PermissionDenied,
      Other(str),
  }
  ```
  Legacy `OptionInt`/`ResultInt`/`ResultStr` remain for compatibility only.

---

## 5. Common Errors & Debugging `Core` { #common-errors }

```text
error[E0240]: `try` used outside a function returning Result<_, E>
```
- Change the enclosing function's return type to `Result<_, E>` or handle with `match`/`unwrapOr`.

```text
error[E0241]: `try` operand is not a Result<T, E>
```
- `try` currently accepts two-variant `Result<T, E>` only (not `Option<T>`).

```text
error[E0242]: error type mismatch in `try`
```
- Match and convert the inner error type explicitly before returning.

---

## 6. Comparison & Exercises `Optional` { #comparison-and-exercises }

| Language | Absent Value | Recoverable Error | Propagation | Assert Unwrap |
| --- | --- | --- | --- | --- |
| **Zynx** | `Option<T>` | `Result<T, E>` | Prefix `try expr` | Postfix `expr!!` (`101`) |
| **Rust** | `Option<T>` | `Result<T, E>` | Postfix `expr?` | `.unwrap()` (panic) |
| **Kotlin** | `T?` | Exceptions / `Result<T>` | `?.` / `?:` | `expr!!` (NPE) |
| **C** | `NULL` / sentinel | Return code / `errno` | Manual `if (rc < 0)` | None (UB/crash) |

### Exercises
1. **Starter**: Write `parseDigit(u8 ch) => Option<int>` for ASCII `'0'..'9'` (`48..57`).
2. **Intermediate**: Compose `parseTwoDigits(str s) => Result<int, str>` using `try`.
3. **Challenge**: Write `fn main() => Result<int, IoError>` handling `IoError::NotFound` from `std/result::fs_read_file`.

<details>
<summary>Hints (click to expand)</summary>

- Convert `Option<int>` to `Result<int, str>` in a helper so `try` can propagate it.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Action | Syntax |
| --- | --- |
| Construct `Option` | `Option::Some(v)` / `Option::None` |
| `std/option` helpers | `isSome(opt)` / `isNone(opt)` / `unwrapOr(opt, def)` |
| Construct `Result` | `Result::Ok(v)` / `Result::Err(e)` |
| Propagate | `val x = try mayFail();` |
| Assert unwrap | `opt!!` / `ptr!!` / `slice!!` (exit `101` on failure) |
| Error codes | `E0240`, `E0241`, `E0242` |
| Next | [Chapter 7: Functions, Overloads, Variadics, Default/Named Args and Destructuring](07-functions-overloads-and-ergonomics.md) |

---

## Layout & `--unchecked` Boundaries `Deep Dive` { #supplement-notes }

- **Measured layout (no niche optimization)**: `sizeof(Option<u8>) == 8`, `sizeof(Option<int>) == 16`, `sizeof(Result<int, str>) == 24`.
- **`!!` ignores `--unchecked`**: Postfix `!!` always traps (exit `101`) on `None`/`null` even under `--unchecked`. On slices `[]T`, `!!` only checks `ptr != null` (not `len > 0`).
- **Exercise 3 note**: `fs_read_file` lives in `std/result` (covered in Chapter 19); always write full generic arguments like `Result<int, IoError>` in signatures.
---

## `v0.6` Preview Note { #v06-preview }

- Preview error codes now extend through **`E0248`–`E0250`** (`W0204` + `@allow("unwrap")` remain for `--strict` unwrap auditing; see [Appendix B](appendix-b-errors-and-stdlib-matrix.md)).
