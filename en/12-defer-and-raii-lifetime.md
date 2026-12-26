# Chapter 12: `defer` and Deterministic RAII Cleanup

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 11](11-closures-and-scope-helpers.md).
- **Goals**:
  1. Master lexical-block `defer` in **LIFO** order with eager argument evaluation.
  2. Understand how `defer` interleaves with `~ClassName()` destructors.
  3. Know exactly which exits run cleanup vs skip it (`panic`, exit `101`).
  4. Avoid `E0218` violations.

> **New terms in this chapter**: [Scope](glossary.md#scope) · [LIFO](glossary.md#lifo) · [`defer`](glossary.md#defer) · [RAII](glossary.md#raii)

---

## 2. Core Model: Compile-Time LIFO Cleanup Stack `Deep Dive` { #core-model }

```text
Enter block {
    defer closeA();      // #1
    Guard g = Guard();   // #2 (~Guard)
    defer closeB();      // #3
    if err {
        return 1;        // executes #3 -> #2 -> #1
    }
}                        // executes #3 -> #2 -> #1
```

Unlike Go, Zynx's `defer` is **lexical-block scoped** and lowered at compile time with zero runtime list allocation.

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: LIFO Order and Eager Argument Evaluation

```zynx
import "std/console";

fn logStep(int id) => void {
    printf("step {}\n", id);
}

fn main() => int {
    int x = 1;
    defer logStep(x); // captures x == 1 right here
    x = 2;
    {
        defer logStep(20);
        defer logStep(30);
        printf("inside inner\n");
    } // runs: step 30 -> step 20
    printf("after inner\n");
    return 0;
} // runs: step 1
```

### Example 2: Guarding Heap Memory Across `try`

```zynx
import "std/console";
import "std/mem";
import "std/result";

fn releaseBuf(*u8 p) => void {
    free(p);
    printf("buffer released\n");
}

fn mayFail(bool fail) => Result<int, str> {
    if fail { return Result::Err("boom"); }
    return Result::Ok(42);
}

fn process(bool fail) => Result<int, str> {
    *u8 scratch = allocZeroed<u8>(64);
    defer releaseBuf(scratch);
    int v = try mayFail(fail);
    printf("got {}\n", v);
    return Result::Ok(v);
}

fn main() => int {
    match process(true) {
        Ok(v) => printf("ok={}\n", v),
        Err(e) => printf("err={}\n", e),
    }
    return 0;
}
```

Expected output:

```text
buffer released
err=boom
```

### Example 3: `goto` Exiting a Block with `defer`

```zynx
import "std/console";

fn trace(str s) => void {
    printf("{}\n", s);
}

fn main() => int {
    {
        defer trace("inner cleanup");
        trace("before goto");
        goto done;
    }
done:
    trace("at done");
    return 0;
}
```

Expected output:

```text
before goto
inner cleanup
at done
```

---

## 4. Under the Hood & Boundaries `Deep Dive` { #under-the-hood }

| Exit Path | Runs `defer` / `~Class()`? |
| --- | --- |
| Normal end of block `}` | **Yes** (LIFO) |
| `return` / `try` early `Err` | **Yes** (inner to outer LIFO) |
| `break` / `continue` / valid `goto` out of block | **Yes** (for exited blocks) |
| `std/os::panic` / `panicCode` (exit `1`) | **No** |
| Safety trap (exit `101`) | **No** |
| `std/os::exit_proc(code)` | **No** |

---

## 5. Common Errors & Debugging `Core` { #common-errors }

```text
error[E0218]: invalid defer statement
```
1. Expression is not a call (e.g., `defer x = 0;`).
2. Placed directly inside `if`, `while`, or `match` (Zynx `0.5.0` rejects these with `E0218`; hoist `defer` to the enclosing function or standalone block `{ ... }`).
3. `goto` crosses past a `defer` registration point.

---

## 6. Comparison & Exercises `Optional` { #comparison-and-exercises }

| Language | Mechanism | Scope | Arg Evaluation | Overhead |
| --- | --- | --- | --- | --- |
| **Zynx** | `defer` + `~Class()` | Lexical block | At registration | Zero |
| **Go** | `defer` | Function | At registration | Runtime list |
| **Zig** | `defer` / `errdefer` | Lexical block | At execution | Zero |
| **Rust** | `Drop` trait | Lexical block | At drop | Zero |

### Exercises
1. **Starter**: Place a `defer` inside a loop body and verify it runs on every iteration.
2. **Intermediate**: Interleave a class with `~ScopeTag()` and two `defer` calls to observe exact LIFO ordering.
3. **Challenge**: Intentionally trigger `E0218` with `goto` crossing `defer`, inspect the error, then fix it.

<details>
<summary>Hints (click to expand)</summary>

- Because `defer` is block-scoped, inside `{ ... }` of a loop it runs at the end of every iteration.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Rule | Behavior |
| --- | --- |
| Order | Lexical-block LIFO, interleaved with `~Class()` |
| Arg eval | Evaluated eagerly at the `defer` statement |
| Valid expr | Must be a call expression |
| `panic` / `101` | Does **not** run `defer` / destructors |
| Error code | `E0218` |
| Next | [Chapter 13: Classes, Interfaces, Polymorphism and new/delete](13-classes-interfaces-and-oop.md) |

---

## Supplement: Eager Evaluation, Code Size & Loop Note `Deep Dive` { #supplement-notes }

- **`defer` evaluates arguments eagerly at registration**: Writing `defer free(buf);` before `buf = realloc_bytes(buf, ...);` frees the **old** pointer on exit. Prefer RAII classes when reallocating.
- **Order on `return expr`**: `expr` is evaluated into the return slot first, then LIFO `defer`/`~Class()` run. Calling `panic`/`exit_proc` inside a `defer` aborts all remaining cleanups.
- **Code size**: Compile-time expansion avoids runtime unwind tables but duplicates cleanup sequences across multiple exits.
- **Loop exercise rule**: `defer` is rejected directly inside `if`/`while`/`match` (`E0218`); extract per-iteration cleanup into a helper function.
---

## `v0.6` Preview Update: `dropInPlace<T>` and Default Error `E0248` `Core` { #v06-preview-raii }

- Added the `dropInPlace<T>(*T)` intrinsic for recursive destruction inside containers, smart pointers, and manual allocation code.
- Value-copying or capturing a type with `~Class()` without `@allow("copy")` now emits **default error `E0248`** (upgraded from `W0205`, matching `--strict`).
