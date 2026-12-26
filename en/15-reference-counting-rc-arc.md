# Chapter 15: Reference Counting with `Rc<T>` and `Arc<T>`

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 14](14-memory-alloc-and-arena.md).
- **Goals**:
  1. Choose between single-threaded `Rc<T>` and atomic cross-thread `Arc<T>` in `std/rc`.
  2. Master `rcNewBox`/`arcNewBox` and the `Rc<T>(r.share())` clone idiom (and why `E0212` requires it).
  3. Understand that `Arc<T>` synchronizes the **refcount only**—mutating `T` concurrently still requires `Mutex`/`AtomicInt`.
  4. Avoid reference cycles (weak refs and cycle collection are intentionally omitted).

> **New terms in this chapter**: [`Rc<T>` / `Arc<T>`](glossary.md#rc-arc) · [Destructor](glossary.md#destructor)

---

## 2. Core Model: Heap Control Block + Deterministic Drop `Deep Dive` { #core-model }

```text
RcBox<T> / ArcBox<T>:
+---------------+-----------+
| count: int    | value: T  |
+---------------+-----------+
       ▲               ▲
   Rc r1 (count=2)   Rc r2 = Rc<T>(r1.share())
```

Each wrapper owns one strong reference. When `~Rc()` / `~Arc()` brings the count to `0`, the control block is freed immediately—zero GC pauses.

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: Single-Threaded `Rc<T>`

```zynx
import "std/console";
import "std/rc";

struct Config {
    int port;
    bool debug;
}

fn main() => int {
    Rc<Config> c1 = Rc<Config>(rcNewBox<Config>(Config { port: 8080, debug: true }));
    printf("start count={} port={}\n", c1.strongCount(), c1.get().port);
    {
        Rc<Config> c2 = Rc<Config>(c1.share());
        printf("inner count={}\n", c1.strongCount());
        c2.get().port = 9090;
    } // ~c2 drops count back to 1
    printf("after inner count={} port={}\n", c1.strongCount(), c1.get().port);
    return 0;
} // ~c1 drops count to 0 and frees the box
```

Expected output:

```text
start count=1 port=8080
inner count=2
after inner count=1 port=9090
```

### Example 2: Thread-Safe Atomic `Arc<T>`

```zynx
import "std/console";
import "std/rc";

fn main() => int {
    Arc<int> shared = Arc<int>(arcNewBox<int>(100));
    printf("arc start count={} val={}\n", shared.strongCount(), *shared.get());
    {
        Arc<int> clone1 = Arc<int>(shared.share());
        Arc<int> clone2 = Arc<int>(shared.share());
        printf("arc peak count={}\n", shared.strongCount()); // 3
    }
    printf("arc end count={}\n", shared.strongCount()); // 1
    return 0;
}
```

Expected output:

```text
arc start count=1 val=100
arc peak count=3
arc end count=1
```

> **Why not `r.clone()`?**
>
> Generic classes in Zynx `0.5.0` still cannot recursively mention their own type in method signatures (`E0212`). `share()` increments the count and returns `*RcBox<T>` for `Rc<T>(r.share())`.

### Example 3: Safe `Rc::tryGet()` and `Arc::tryGet()` (`0.5.0`)

Raw `get()` remains for compatibility; prefer `tryGet()` returning `Option<*T>` in new code:

```zynx
import "std/console";
import "std/option";
import "std/rc";

fn main() => int {
    Rc<int> r = Rc<int>(rcNewBox<int>(99));
    Arc<int> a = Arc<int>(arcNewBox<int>(7));
    match r.tryGet() {
        Some(p) => printf("rc={}\n", *p),
        None => printf("rc=none\n"),
    }
    match a.tryGet() {
        Some(p) => printf("arc={}\n", *p),
        None => printf("arc=none\n"),
    }
    return 0;
}
```

Expected output:

```text
rc=99
arc=7
```

---

## 4. Under the Hood & Boundaries `Deep Dive` { #under-the-hood }

1. **Wrap immediately**: Never drop the pointer returned by `rcNewBox`, `arcNewBox`, or `.share()` without wrapping it in `Rc<T>(...)` / `Arc<T>(...)`.
2. **No `Weak<T>` or cycle collector**: Avoid cyclic graphs of `Rc`/`Arc`; prefer `Arena` or integer indices.
3. **Concurrent mutation**: Guard mutable fields inside `Arc<T>` with `std/sync::Mutex` or `AtomicInt` (Chapter 21).
4. **Destructor scope**: `~Rc()` / `~Arc()` calls `free()` on the control block directly; it does not run nested class destructors inside `value`.

---

## 5. Common Errors & Debugging `Core` { #common-errors }

- Never share `Rc<T>` across OS threads (non-atomic decrement causes races). Use `Arc<T>`.
- Never cache the raw `*T` returned by `.get()` past the lifetime of all owning handles.

---

## 6. Comparison & Exercises `Optional` { #comparison-and-exercises }

| Feature | Zynx `std/rc` | Rust | C++ `shared_ptr` |
| --- | --- | --- | --- |
| Clone | `Rc<T>(a.share())` | `Rc::clone(&a)` | Copy ctor |
| Thread-safe | `Arc<T>` | `Arc<T>` | `shared_ptr` |
| Weak refs | None | `Weak<T>` | `weak_ptr` |
| Data-race guard | Convention (`Mutex`) | `Send` / `Sync` | Convention |

### Exercises
1. **Starter**: Wrap `rcNewBox<int>(7)` in `Rc<int>` and clone across 3 nested blocks, printing `strongCount()` at each level.
2. **Intermediate**: Write `inspectShared(*ArcBox<int> box)` wrapping `box` in `Arc<int>` and verify the caller's count restores after return.
3. **Challenge**: Store `{ Mutex lock; int count; }` inside `Arc<SharedCounter>`.

<details>
<summary>Hints (click to expand)</summary>

- Pass `shared.share()` at the call site to `inspectShared`.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Action | Syntax |
| --- | --- |
| Create `Rc` | `Rc<T> r = Rc<T>(rcNewBox<T>(val));` |
| Clone `Rc` | `Rc<T> r2 = Rc<T>(r.share());` |
| Create / clone `Arc` | `Arc<T>(arcNewBox<T>(val))` / `Arc<T>(a.share())` |
| Access / count | `r.get()` (`*T`) / `r.strongCount()` |
| Next | [Chapter 16: Generic Collections and JSON](16-collections-and-json.md) |

---

## Supplement: Cloning, Concurrency & Nested-Drop Traps `Deep Dive` { #supplement-notes }

- **Cloning rule**: Plain `Rc<T> b = a;` is a shallow copy that causes double-decrement! Always write `Rc<T>(a.share())` / `Arc<T>(a.share())`, and pass `*Rc<T>`/`*Arc<T>` by pointer.
- **Nested destructors leak**: Dropping an `Rc<T>`/`Arc<T>` frees `T`'s storage without invoking destructors of fields inside `T` (e.g., `Vec`/`String`).
- **`Arc<T>` concurrency**: Uses seq-cst atomics; `strongCount()` is only a snapshot estimate under contention. When passing across `spawn_thread`, hand the `*ArcBox<T>` inside your context struct and wrap it in `Arc<T>(box)` on the worker thread.
- **Cascading drops & panic window**: Deep chains can pause during cascading frees; returning/panicking between `rcNewBox` and wrapping it in `Rc<T>(...)` leaks the box.
---

## `v0.6` Preview Update: Recursive Drops & `Weak<T>` / `ArcWeak<T>` `Core` { #v06-preview-weak }

- `Rc<T>` and `Arc<T>` now run **`dropInPlace<T>` recursively** when the strong count reaches zero (supporting nested RAII fields).
- Added **`Weak<T>` / `ArcWeak<T>`** (`downgrade()`, lock-free CAS `upgradeBox()`) to break reference cycles; automatic cycle detection is still not included.
