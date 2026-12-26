# Chapter 11: Closures, `this` Extension Functions and `std/scope`

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 10](10-slices-strings-and-utf8.md).
- **Goals**:
  1. Distinguish bare function pointers `fn(...) => R` (8B) from capturing closures `Fn(...) => R` (16B).
  2. Write zero-overhead `this` extension functions.
  3. Compose readable pipelines with `std/scope::{let, also, run}`.

> **New terms in this chapter**: [Closure `Fn`](glossary.md#closure) · [Fat pointer](glossary.md#fat-pointer)

---

## 2. Core Model: 8B Function Pointer vs 16B Closure Fat Pointer `Deep Dive` { #core-model }

```text
fn(int) => int  (8B) : [ code_ptr ]                      stateless, C-compatible
Fn(int) => int  (16B): [ code_ptr (8B) | env_ptr (8B) ]  captures outer locals
```

`Fn` is lexed as a regular identifier and recognized as a closure type only in type position. Non-capturing lambdas work in both slots; capturing closures **cannot** decay to bare `fn(...) => R` (`E0217`).

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: Lambdas, `Fn` Closures, and Bare `fn`

```zynx
import "std/console";

fn applyBare(int x, fn(int) => int f) => int => f(x);
fn applyClosure(int x, Fn(int) => int f) => int => f(x);

fn main() => int {
    int r1 = applyBare(5, (int x) => int => x * x);

    int factor = 7;
    Fn(int) => int mulBy = (int x) => int => x * factor;
    int r2 = applyClosure(6, mulBy);

    int offset = 100;
    int r3 = applyClosure(3, (int x) => int {
        return x * 10 + offset;
    });

    printf("r1={} r2={} r3={}\n", r1, r2, r3); // 25 42 130
    return 0;
}
```

Expected output:

```text
r1=25 r2=42 r3=130
```

### Example 2: `this` Extension Functions

```zynx
import "std/console";

struct Vec2 {
    float x;
    float y;
}

fn normSq(this Vec2 v) => float => v.x * v.x + v.y * v.y;

fn scale(this Vec2 v, float k) => Vec2 {
    return Vec2 { x: v.x * k, y: v.y * k };
}

fn main() => int {
    Vec2 a = Vec2 { x: 3.0, y: 4.0 };
    printf("normSq={}\n", a.normSq());        // 25
    Vec2 b = scale(a, 2.0);
    printf("scaled_normSq={}\n", b.normSq()); // 100
    return 0;
}
```

Expected output:

```text
normSq=25
scaled_normSq=100
```

`sema` statically rewrites `a.normSq()` into `normSq(a)`—zero vtable, zero runtime overhead, zero new keywords.

### Example 3: `std/scope` (`let`, `also`, `run`)

`let` is **not** a keyword—it is a plain generic function in `std/scope` (receiver-switching `apply`/`with` are intentionally deferred).

```zynx
import "std/console";
import "std/scope";

fn main() => int {
    int seed = run(() => int {
        int a = 3;
        int b = 4;
        return a * a + b * b;
    });

    int logged = also(seed, (int v) => void {
        printf("[debug] seed={}\n", v);
    });

    int doubled = let(logged, (int it) => int => it * 2);
    printf("doubled={}\n", doubled); // 50
    return 0;
}
```

Expected output:

```text
[debug] seed=25
doubled=50
```

---

## 4. Under the Hood & Boundaries `Deep Dive` { #under-the-hood }

- Capturing closures passed to bare `fn(...) => R` slots (C ABI, `HashMap`, `spawn_thread`) fail with `E0217`. Pack state into a `*Ctx` struct instead.
- **Escaping `this` capture warning (`W0202`, `0.2.3`)**: Returning a `this`-capturing closure (directly or via a local variable), storing it into a field/index/global/outer variable, or placing it in a composite literal emits `warning[W0202]` (exit code `0`) to warn against calling it after the stack receiver is destroyed.
- Extension functions must be top-level and mark only their **first** parameter with `this`; class methods take precedence on name collision.

---

## 5. Common Errors & Debugging `Core` { #common-errors }

```text
error[E0217]: capturing closure cannot convert to bare function pointer
```
- Switch the callee parameter to `Fn(...) => R`, or pass an explicit context pointer `*Ctx`.

---

## 6. Comparison & Exercises `Optional` { #comparison-and-exercises }

| Feature | Zynx `0.5.0` | Kotlin | Rust |
| --- | --- | --- | --- |
| Closures | `fn(...) => R` / `Fn(...) => R` | `(T) -> R` | `fn(T) -> R` / `Fn` traits |
| Extensions | `fn f(this T x) => R` | `fun T.f(): R` | `impl T` |
| Scope helpers | `std/scope::{let, also, run}` | `let`/`also`/`run`/`apply`/`with` | None |

### Exercises
1. **Starter**: Add `area` and `perimeter` extension functions to `struct Rect { int w; int h; }`.
2. **Intermediate**: Write `filterSum([]int xs, Fn(int) => bool pred) => int` capturing `int threshold = 10;`.
3. **Challenge**: Chain `run` → `also` → `let` to compute `(x + 5) * (x + 5)` while printing the intermediate value.

<details>
<summary>Hints (click to expand)</summary>

- Declare `pred` with capital `Fn(int) => bool` so capturing `threshold` compiles cleanly.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Action | Syntax |
| --- | --- |
| Bare fn ptr | `fn(int) => int` (8B) |
| Closure | `Fn(int) => int` (16B) |
| Extension | `fn normSq(this Vec2 v) => float => ...;` |
| Scope helpers | `let(v, f)` / `also(v, action)` / `run(block)` |
| Error code | `E0217` |
| Next | [Chapter 12: defer and Deterministic RAII Cleanup](12-defer-and-raii-lifetime.md) |

---

## Supplement: Capture Semantics & `env_ptr` Lifetime `Deep Dive` { #supplement-notes }

- **Immutable vs mutable captures**: Immutable `val` captures copy bytes into the closure env; mutable captures (`is_boxed == 1`) are boxed into a **shared heap cell** so outer and closure writes are mutually visible.
- **`env_ptr` release caveat**: Although the env header stores `{ rc=1, drop_fn=0 }`, **current codegen does not yet emit automatic `rc` increment/decrement or freeing**. Avoid creating capturing closures inside unbounded hot loops.
- **Why only `this` triggers `W0202`**: Captured locals live inside heap env/cells, whereas `this` is a raw borrowed pointer to a potentially stack-allocated receiver.
- **`std/thread::spawn_thread`**: Confirmed in `std/thread.zx` to take a bare `fn(*u8) => void` (pack state into `*Ctx`).
- **Comparison**: Rust has `Fn`/`FnMut`/`FnOnce` with `move`/borrow; Kotlin captures by reference; Zynx copies `val` bytes and boxes mutable locals.
---

## `v0.6` Preview Update: Closure Atomic RC & `drop_fn` `Deep Dive` { #v06-preview-closures }

- Preserves the **ABI v1 16B `{code_ptr, env_ptr}` layout** while adding atomic refcounting and per-lambda `drop_fn` stubs.
- Capturing a type with a `~Class()` destructor without `@allow("copy")` now emits error **`E0248`** by default on `main` preview (upgraded from `W0205`).
