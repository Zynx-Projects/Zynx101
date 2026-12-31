# 03 Error Handling Strategy & `--strict`

> **In one sentence**: Choose cleanly among `Option<T>`, `Result<T, E>`, `try`, `try {}`, `!!`, `panicCode("EUXXX", ...)`, and compiler `E0xxx` diagnostics—and adopt `--strict` plus disciplined `@allow("unwrap")`. · **Time**: 10 min · **Prereq**: [09 `Option`/`Result` & `try`](../tour/09-option-result-and-try.md), [12 `defer`, RAII & Located `panic`](../tour/12-defer-and-raii.md)

## 1. Decision Tree

```mermaid
flowchart TD
    A["Something is missing or failed?"] --> B{"Detectable at compile time?"}
    B -->|Compiler rule| E0["Compiler diagnostic E0xxx (E0001..E0416)"]
    B -->|Library/project rule| EU_CT["@error('EUXXX', 'msg') (compile-time error)"]
    B -->|No, runtime| C{"Can the caller reasonably recover?"}
    C -->|Yes, simply absent| OPT["Option<T> (Some / None)"]
    C -->|Yes, with error reason| RES["Result<T, E> (Ok / Err)"]
    RES --> D{"Propagate or handle locally?"}
    D -->|Propagate up| TRY["try expr"]
    D -->|Group locally| TRYBLK["try { ... } + match"]
    C -->|No, invariant broken| P{"Expose a user diagnostic code?"}
    P -->|Yes| PC["panicCode('EUXXX', 'msg') (exit 1)"]
    P -->|No| BANG["!! (warns W0204, exit 101) or panic (exit 1)"]
```

| Mechanism | Best For | Exit Code | Notes |
| --- | --- | :---: | --- |
| `Option<T>` | Missing lookup, empty queue | — | Absence without extra error payload |
| `Result<T, E>` | I/O, parsing, dlopen, networking | — | Carries typed failure reason |
| `try expr` | Early propagation from `Result`/`Option` fns | — | Keeps happy path flat; composes with `defer`/RAII |
| `try { ... }` | Scoped block catching multiple `try` ops | — | Bounds error-handling region |
| `!!` | Tests or proven-non-null invariants | **`101`** (trap) | Warns **`W0204`**; skips `defer`/destructors |
| `panicCode("EUXXX", msg)` | Hard failure with user-defined error code | **`1`** | Prints `error[EUXXX]: msg` to `stderr`; skips `defer`/destructors |
| `panic(msg)` | Unrecoverable internal error | **`1`** | Prints `panic: msg` to `stderr`; skips `defer`/destructors |
| Compiler `E0xxx` | Lex/parse/sema/backend errors | **`1`** (compile) | Frozen numbering (`E0001`–`E0416`) |

> Exit-code rule: **runtime safety traps** (bounds, div-by-zero, `INT_MIN / -1`, null/None `!!`) exit **`101`** (set `ZYNX_BACKTRACE=1` for hex frame trace); library **`panic` / `panicCode`** exit **`1`**.

---

## 2. Runnable Example (`Result` + `try` + `match`)

```zynx
import "std/io/console";
import "std/text/string";

fn parsePositive(str s) => Result<int, str> {
    int v = try parseInt(s);
    if v <= 0 {
        return Result::Err("must be positive");
    }
    return Result::Ok(v);
}

fn main() => int {
    match parsePositive("42") {
        Ok(n) => { printf("ok={}\n", n); },
        Err(e) => { printf("err={}\n", e); },
    }
    match parsePositive("-3") {
        Ok(n) => { printf("ok={}\n", n); },
        Err(e) => { printf("err={}\n", e); },
    }
    return 0;
}
```

Expected output:

```text
ok=42
err=must be positive
```

User-defined hard failure code (only at unrecoverable boundaries):

```zynx
// compile-only
import "std/sys/os";

fn main() => int {
    panicCode("EU0A3", "missing required config header");
    return 0;
}
```

---

## 3. `--strict` & `@allow("unwrap")` Policy

### 3.1 Enable `--strict` in CI and Applications

Outside `--strict`, Zynx allows C-style implicit variable declarations (so a typo can silently create a new variable). With `--strict`, the compiler rejects them with **`E0243`** and suggests close matches:

```zynx
// flags: --strict
// expect-error: E0243
fn main() => int {
    count = 10; // --strict forbids implicit declarations; use `int count = 10;` or `val count = 10;`
    return count;
}
```

### 3.2 `@allow("unwrap")` Policy

Postfix `!!` emits **`W0204`** by default:

- **Libraries (`std/` and published `.zp` packages)**: avoid `!!` and blanket `@allow("unwrap")`; return `Result<T, E>` or `Option<T>`.
- **Tests, scripts, and validated boundaries**: place `@allow("unwrap")` only on the smallest enclosing function, accompanied by a brief precondition comment.

```zynx
import "std/io/console";
import "std/core/option";

@allow("unwrap")
fn mustFirst([]int xs) => int {
    // Only call when caller has verified xs is non-empty
    Option<int> first = if xs.len > 0 { Option::Some(xs[0]) } else { Option::None };
    return first!!;
}

fn main() => int {
    int v = 99;
    []int xs = [];
    int out = if xs.len > 0 { mustFirst(xs) } else { v };
    printf("out={}\n", out);
    return 0;
}
```

Expected output:

```text
out=99
```

## Next Step

- Define safe boundaries across `std/`, FFI, syscalls, and `@asm` → [04 C ABI, Syscalls & `@asm` Safety Boundaries](04-interop-and-unsafe.md)
