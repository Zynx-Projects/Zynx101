# 12 `defer`, RAII & Located `panic`

> **In one sentence**: Clean up resources deterministically by interleaving lexical `defer` with `~Class()` in LIFO order, and understand why located `panic` (exit `101`) never unwinds the stack. · **Time**: 9 min · **Prereq**: [11 Closures `Fn` & `std/core/scope`](11-closures-and-scope.md)

## 1. Interleaving `defer` and RAII

In Zynx, `defer` is **lexical-block scoped** (not function-scoped like Go) and shares a single LIFO cleanup stack with `~Class()` destructors:

```zynx
import "std/io/console";

class Guard {
    str name;
    pub Guard(str n) {
        this.name = n;
        printf("enter {}\n", this.name);
    }
    ~Guard() {
        printf("drop {}\n", this.name);
    }
}

fn main() => int {
    Guard a = Guard("A");
    defer println("defer 1");
    {
        Guard b = Guard("B");
        defer println("defer 2");
    }
    println("middle");
    return 0;
}
```

Output:

```text
enter A
enter B
defer 2
drop B
middle
defer 1
drop A
```

**Try it**: move `defer println("defer 1");` above `Guard a = Guard("A");` and re-run to verify that `drop A` now fires before `defer 1`.

## 2. Core Rules

### 2.1 `try` Early Returns Run `defer`

A failing `try` takes the ordinary `return` path, so every active `defer` and `~Class()` runs in LIFO order:

```zynx
import "std/io/console";
import "std/core/result";

fn failStep() => Result<int, str> {
    return Result::Err("boom");
}

fn work() => Result<int, str> {
    defer println("cleanup work");
    int v = try failStep();
    return Result::Ok(v + 1);
}

fn main() => int {
    match work() {
        Ok(n) => printf("{}\n", n),
        Err(e) => printf("err: {}\n", e),
    }
    return 0;
}
```

Output:

```text
cleanup work
err: boom
```

### 2.2 Leaving Blocks via `continue` / `break` / `goto`

`return`, `break`, `continue`, and `goto` jumping **out** of a block execute all exited `defer` statements and destructors in LIFO order (note: `defer` is disallowed directly inside `if`/`while`/`match` bodies and reports `E0218`):

```zynx
import "std/io/console";

fn main() => int {
    {
        defer println("leave block");
        println("inside");
        goto done;
    }
done:
    println("after");
    return 0;
}
```

Output:

```text
inside
leave block
after
```

### 2.3 Located `panic` and `ZYNX_BACKTRACE` (No Unwinding!)

Compiler-inserted runtime safety traps (bounds check, division by zero, `INT_MIN / -1`, `!!` on `null`/`None`) print a **normalized relative path** and immediately exit with status **`101`**:

```zynx
// expect-exit: 101
import "std/io/console";

fn main() => int {
    defer println("WILL NOT RUN");
    []int arr = [1, 2, 3];
    int i = 5;
    int x = arr[i];
    return x;
}
```

Sample stderr (never leaks the build machine's absolute path):

```text
panic: index out of bounds at block.zx:8
```

- Set `ZYNX_BACKTRACE=1` (or `full`) to print up to 32 hex return addresses walked via x64 `RBP` / ARM64 `X29` (`  #0: 0x...`); symbolize them with `zxdb`.
- `std/sys/os::panic(msg)` prints `panic: <msg>` and exits **`1`**; `std/sys/os::panicCode("EU001", msg)` prints `error[EU001]: <msg>` and exits **`1`**.
- **Critical boundary**: neither traps nor `std/sys/os::panic` unwind the stack — **no `defer` or `~Class()` runs**. Use `Result<T, E>` + `try` for recoverable errors.

## 3. Common Compiler Errors

### 3.1 `goto` Crossing a `defer` (`E0218`)

```zynx
// expect-error: E0218
import "std/io/console";

fn main() => int {
    goto target;
    defer println("skipped");
target:
    return 0;
}
```

**Fix**: register the `defer` before the `goto`, or replace `goto` with structured `if`/`else`.

### 3.2 `defer` Requires a Call Expression (`E0218`)

```zynx
// expect-error: E0218
fn main() => int {
    int x = 1;
    defer x;
    return 0;
}
```

**Fix**: defer a function or method call (e.g. `defer cleanup(&x);` or `defer println("done");`).

## 4. Going Deeper

<details>
<summary>Under the hood: Comparison with Go / C++ / Rust and exit-code table</summary>

```mermaid
flowchart LR
    A["Enter scope { ... }"] --> B["Construct Guard a"]
    B --> C["Register defer 1"]
    C --> D["Normal / return / try exit"]
    D --> E["Run defer 1"]
    E --> F["Run ~Guard(&a)"]
    B -.->|"panic / trap (101 or 1)"| G["Immediate exit, no defer/dtor"]
```

| Feature | Zynx | Go | C++ / Rust |
| --- | --- | --- | --- |
| `defer` scope | Lexical block | Function | Destructors only (no built-in `defer`) |
| Interleaving | Single LIFO stack | No destructors | Reverse declaration order |
| `panic` / trap | No unwind, exit `101`/`1` | Unwinds (recoverable) | C++ unwinds / Rust unwind or abort |

| Exit path | stderr format | Exit code | Runs `defer`/`~Class()`? |
| --- | --- | :---: | :---: |
| `return` / failing `try` | None | Return value | **Yes** |
| Bounds / div0 / `INT_MIN/-1` / `!!` | `panic: <reason> at <rel-file>:<line>` | `101` | **No** |
| `std/sys/os::panic(msg)` | `panic: <msg>` | `1` | **No** |
| `std/sys/os::panicCode(code, msg)` | `error[<code>]: <msg>` | `1` | **No** |

</details>

## 5. Exercises

1. **Basic**: write a function with two `Guard` objects and two `defer` statements; predict the exact output before running it.
   <details><summary>Hint</summary>Last registered runs first on the shared LIFO stack.</details>
2. **Intermediate**: add `Guard g = Guard("W");` inside `work()` in §2.1 and confirm both `Guard` and `defer` run in LIFO order when `try failStep()` returns early.
   <details><summary>Hint</summary>Every active scope inside the function unwinds cleanly on `try` return.</details>
3. **Challenge**: trigger `Option::None!!`, run with `ZYNX_BACKTRACE=1`, and inspect stderr plus exit code `101`.
   <details><summary>Hint</summary>Import `std/core/option`, write `Option<int> x = Option::None; int y = x!!;`, and run with `ZYNX_BACKTRACE=1` set in the environment.</details>

## 6. Cheat Sheet & Next Step

| Construct | Behavior |
| --- | --- |
| `defer f(...);` | Runs on lexical block exit, LIFO interleaved with `~Class()` |
| `try` early return | Normal return path; runs all active `defer`/`~Class()` |
| `goto` over `defer` | Compile-time error `E0218` |
| `panic: <reason> at <rel>:<line>` | Exit `101`; `ZYNX_BACKTRACE=1|full` prints hex frames; **no unwinding** |

- **Next**: [13 Classes, Interfaces, Polymorphism & `E0248` Move-Only](13-classes-and-interfaces.md)
