# 11 Closures `Fn` (Atomic RC / `drop_fn`) & `std/core/scope`

> **In one sentence**: Distinguish 8-byte bare function pointers (`fn`) from 16-byte capturing closures (`Fn`, backed by atomic RC and per-lambda `drop_fn`), and compose scope helpers with `std/core/scope`. · **Time**: 10 min · **Prereq**: [10 Generics, Monomorphization & where Bounds](10-generics-and-where.md)

## 1. Your First Closure

In Zynx, a non-capturing lambda coerces to either a bare function pointer `fn(...) => R` or a closure `Fn(...) => R`. Once it captures a local variable, its type is `Fn(...) => R`:

```zynx
import "std/io/console";
import "std/core/scope";

fn applyTwice(int x, Fn(int) => int f) => int {
    return f(f(x));
}

fn makeAdder(int base) => Fn(int) => int {
    return (int x) => int { return x + base; };
}

fn main() => int {
    Fn(int) => int add10 = makeAdder(10);
    int res = applyTwice(5, add10);
    let<int, int>(res, (int v) => int {
        printf("{}\n", v);
        return v;
    });
    return 0;
}
```

Output:

```text
25
```

**Try it**: change `makeAdder(10)` to `makeAdder(3)`, then clone the handle (`Fn(int) => int alias = add10;`) and call `alias(1)` twice. Both handles share the same heap environment and release automatically via reference counting on scope exit.

## 2. Core Concepts

### 2.1 `fn` (8 B) vs `Fn` (16 B)

| Feature | `fn(A) => B` | `Fn(A) => B` |
| --- | --- | --- |
| Size | 8 bytes (code pointer) | 16 bytes (`{ fn_ptr, env_ptr }`) |
| Captures locals | No | Yes |
| Allocation | Zero allocation | Stack sentinel (`rc = 0`) when non-escaping; heap env with atomic `rc` when escaping |
| C FFI (`@extern("c")`) | Allowed (for FFI-safe signatures) | Rejected (`E0225`) |
| Equality (`f == g`) | Supported | Not applicable |

### 2.2 Mutable Capture Boxing

When an escaping closure mutates a captured local variable, the compiler boxes that variable into a shared heap cell `{ int rc, T value }` so the enclosing function and every copy of the closure observe the same state:

```zynx
import "std/io/console";

fn makeCounter(int start) => Fn() => int {
    int count = start;
    return () => int {
        count += 1;
        return count;
    };
}

fn main() => int {
    Fn() => int next = makeCounter(10);
    Fn() => int same = next;
    printf("{} {} {}\n", next(), same(), next());
    return 0;
}
```

Output:

```text
11 12 13
```

### 2.3 `std/core/scope`: `let`, `also`, and `run`

`std/core/scope` ships Kotlin-inspired scope helpers as pure-Zynx generic functions with zero extra keywords:

```zynx
import "std/io/console";
import "std/core/scope";

fn main() => int {
    int doubled = run<int>(() => int { return 6 * 7; });
    int finalVal = also<int>(doubled, (int v) => void {
        printf("side-effect: {}\n", v);
    });
    int label = let<int, int>(finalVal, (int v) => int {
        return v + 8;
    });
    printf("result: {}\n", label);
    return 0;
}
```

Output:

```text
side-effect: 42
result: 50
```

### 2.4 Escaping `this` Capture Error (`E0254`)

Inside a class method, `this` is a raw borrowed pointer. Capturing `this` in a closure that escapes the method (returned, stored in a field/global/outer variable, or forwarded via a local closure variable) fails by default with **`E0254`** (previously warning `W0202`) — invoking it after the stack receiver is destroyed causes a dangling dereference:

```zynx
// expect-error: E0254
import "std/io/console";

class Counter {
    int base;
    pub Counter(int b) { this.base = b; }
    pub fn leakGetter() => Fn() => int {
        return () => int { return this.base; }; // emits error E0254
    }
}

fn main() => int {
    Counter c = Counter(7);
    Fn() => int g = c.leakGetter();
    printf("{}\n", g());
    return 0;
}
```

When a closure must outlive the method, copy out the scalar fields you need (`int b = this.base;`) or share ownership with `Rc<T>` / `Arc<T>`.

## 3. Common Compiler Errors

### 3.1 Capturing Closure Passed as Bare `fn` (`E0217`)

```zynx
// expect-error: E0217
fn main() => int {
    int k = 10;
    fn(int) => int fp = (int x) => int { return x + k; };
    return fp(1);
}
```

**Fix**: change the variable type to `Fn(int) => int`, or stop capturing `k`.

### 3.2 Capturing a Class with a Destructor (`E0248`)

Types defining `~Class()` are **Move-Only** by default; capturing one by value risks double destruction and raises `E0248`:

```zynx
// expect-error: E0248
class Handle {
    int id;
    pub Handle(int i) { this.id = i; }
    ~Handle() {}
}

fn main() => int {
    Handle h = Handle(1);
    Fn() => int f = () => int { return h.id; };
    return f();
}
```

**Fix**: capture a scalar field (`int id = h.id;`), or pass a pointer / `Rc<T>` / `Arc<T>` instead (add `@allow("copy")` only when an explicit value copy is proven safe).

## 4. Going Deeper

<details>
<summary>Under the hood: Heap env header, atomic RC, and per-lambda <code>drop_fn</code></summary>

Escaping closures allocate a reference-counted environment block with atomic RC (`v0.6.0`):

```text
offset  0 : int   rc          // atomic refcount; stack non-escaping envs use sentinel 0 (never freed)
offset  8 : *void drop_fn     // per-lambda destructor freeing captured fields & boxed cells
offset 16 : <captured fields> // aligned captured payload
```

- Copying a `Fn` handle atomically increments `rc`; exiting scope atomically decrements `rc`.
- When `rc` transitions from `1` to `0`, the runtime calls `drop_fn(env_ptr)` and then frees the env block.
- **Comparison with C++ / Go / Rust**:
  - Unlike C++ `std::function`, Zynx separates zero-cost `fn` (8 B) from refcounted `Fn` (16 B) with deterministic `drop_fn` cleanup.
  - Unlike Go closures (GC-managed), Zynx reclaims environments deterministically via atomic RC (watch out for cycles — see [17 Rc / Arc & Weak](17-rc-arc-and-weak.md)).
  - Unlike Rust's `Fn`/`FnMut`/`FnOnce` trio, Zynx exposes one unified `Fn(...) => R` type paired with mutable boxing and the `E0248` move-only check.

</details>

## 5. Exercises

1. **Basic**: chain `std/core/scope::also` and `std/core/scope::let` to print an integer before multiplying it by 3 and printing the final result.
   <details><summary>Hint</summary>Call `also<int>(n, ...)` for the side effect, then feed its return value into `let<int, int>(..., ...)`.</details>
2. **Intermediate**: write `makeAccumulator(int init) => Fn(int) => int` that adds each `delta` to a private running total and returns the updated sum.
   <details><summary>Hint</summary>Declare `int total = init;` in `makeAccumulator` and mutate `total += delta;` inside the returned lambda.</details>
3. **Challenge**: rewrite `Counter::leakGetter` from §2.4 so it compiles without `E0254` and safely returns the initial `base`.
   <details><summary>Hint</summary>Copy `int snapshot = this.base;` into a local variable and capture `snapshot` instead of `this`.</details>

## 6. Cheat Sheet & Next Step

| Syntax | Meaning |
| --- | --- |
| `fn(A) => B` | 8 B bare function pointer (zero alloc, C ABI safe) |
| `Fn(A) => B` | 16 B RC closure (atomic `rc` + per-lambda `drop_fn`) |
| `let<T, R>(v, f)` / `also<T>(v, f)` / `run<R>(f)` | `std/core/scope` generic scope helpers |
| `E0217` / `E0254` / `E0248` | Capturing closure → `fn` / escaping `this` error / capturing dtor type |

- **Next**: [12 `defer`, RAII & Located `panic`](12-defer-and-raii.md)
