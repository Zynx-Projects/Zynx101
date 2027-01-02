# 02 Value Semantics, Ownership, and the Move-Only Guide

Spend enough time in C or Zynx and you run into the same question: who frees this memory? This borrowed-vs-owned `str` table, `E0248` Move-Only decision tree, and allocation/sharing chart help avoid most double-frees and dangling pointers (without a borrow checker, raw pointers are still yours to watch).

**Time**: 12 min · **Prereq**: [07 Slices & Strings](../tour/07-slices-and-strings.md), [16 Layered Memory & `Arena`](../tour/16-allocators-and-arena.md), [17 `Rc`/`Arc` & `Weak`](../tour/17-rc-arc-and-weak.md)

## 1. Borrowed vs Heap-Owned `str` Table

`str` is a 16-byte fat pointer `{ptr, len}` with **no destructor**. Whether you must call `str_free(s)` depends purely on where it came from:

| Source | Ownership | Call `str_free`? |
| --- | --- | :---: |
| String literal `"hello"` | Static read-only segment | **No** (would crash) |
| `arg_get(i)` | Borrowed process argv view | **No** |
| `env_get(name)` | Borrowed/cached process env view | **No** |
| `String.view()` / `StringBuilder.view()` | Borrowed from container buffer | **No** (invalidated on mutation/drop) |
| `read_file` / `try_read_file` | **Heap-owned** | **Yes** (if non-empty) |
| `str + str` concatenation | **Heap-owned** | **Yes** (if non-empty) |
| `json_get_str` | **Heap-owned** | **Yes** (if non-empty) |
| `env_get_owned` / `strDup` | **Heap-owned** | **Yes** (if non-empty) |
| `openLibResult` / `loadSymResult` `Err(msg)` | **Heap-owned** | **Yes** (if non-empty) |

> Habit: wrap heap-owned strings in RAII `String` (or register cleanup via `Arena::registerDrop`) as soon as possible.

---

## 2. `E0248` Move-Only Decision Tree

Since `v0.6.0` (still enforced by default in `v0.7.x`), copying or capturing by value any class with `~Class()` fails by default with **`E0248`**:

```mermaid
flowchart TD
    A["Need to pass or store a type with ~Class()?"] --> B{"Temporary non-escaping borrow?"}
    B -->|Yes| C["Pass *T pointer (outlives borrow)"]
    B -->|No| D{"Shared ownership needed?"}
    D -->|Single-threaded| E["Wrap in Rc<T>, clone with Rc<T>(r.share()); break cycles with Weak<T>"]
    D -->|Multi-threaded| F["Wrap in Arc<T>, clone with Arc<T>(a.share()); break cycles with ArcWeak<T>"]
    D -->|Unique owner| G{"Implementing a low-level ownership-transfer primitive?"}
    G -->|Yes| H["Use @allow('copy') with // SAFETY: logical move invariant"]
    G -->|No| I["Construct in place or initialize via *T out-parameter"]
```

### When Is `@allow("copy")` Valid?

Only inside **low-level library primitives performing a logical move** where the previous slot is either never dropped or immediately overwritten/nulled (for instance `rcNewBox<T>` / `arcNewBox<T>` in `std/core/rc.zx`, or `Channel<T>::send`/`recv` in `std/sync/async.zx`).

Never slap `@allow("copy")` onto application code just to silence `E0248` on `String`, `Vec<T>`, or `TcpStream`—that turns a compile-time safety error back into a runtime double-free.

```zynx
// expect-error: E0252
import "std/text/string";

fn main() => int {
    String a = String("hello");
    String b = a; // valid move (drop_flag prevents double-free)
    return a.len() + b.len(); // E0252: use of moved value 'a'
}
```

Idiomatic fix (borrow `*String` or share via `Rc<String>`):

```zynx
import "std/io/console";
import "std/text/string";

fn printLen(*String s) => void {
    printf("len={}\n", s.len());
}

fn main() => int {
    String a = String("hello");
    printLen(&a);
    return 0;
}
```

Expected output:

```text
len=5
```

---

## 3. `*T` vs `Arena` vs `Rc<T>`/`Weak<T>` vs `Arc<T>`/`ArcWeak<T>`

```mermaid
flowchart LR
    Q["Lifetime & Sharing Pattern"] --> P1["Local non-escaping borrow"] --> R1["*T (zero overhead)"]
    Q --> P2["Batch / request / parse scratch"] --> R2["Arena + registerDrop (bulk free)"]
    Q --> P3["Single-thread shared graph"] --> R3["Rc<T> + Weak<T> (non-atomic)"]
    Q --> P4["Cross-thread shared state"] --> R4["Arc<T> + ArcWeak<T> (atomic RC)"]
```

| Choice | Thread-Safe | Destruction | Overhead | Pitfall |
| --- | :---: | --- | --- | --- |
| `*T` | Caller's job | None | Zero | Dangling / null dereference |
| `Arena` | No (single-thread) | LIFO `registerDrop` callbacks, then frees all chunks | Very low (bump) | All pointers dangle after `reset()` or drop |
| `Rc<T>` / `Weak<T>` | **No** | `dropInPlace<T>` at strong count 0; block freed at weak count 0 | Low | Reference cycles (break with `Weak<T>`) |
| `Arc<T>` / `ArcWeak<T>` | **Yes** | Atomic `dropInPlace<T>` at strong count 0 | Medium (atomic ops) | Reference cycles (break with `ArcWeak<T>`) |

### `Arena` Batch Allocation + `registerDrop`

```zynx
import "std/core/arena";
import "std/io/console";

int gDrops = 0;

fn countDrop(*u8 p) => void {
    gDrops += 1;
}

fn main() => int {
    {
        Arena a = Arena(1024);
        *int xs = arenaAllocZeroed<int>(&a, 8);
        xs[0] = 7;
        a.registerDrop(xs as *u8, countDrop);
        printf("xs[0]={}\n", xs[0]);
    } // Runs countDrop (LIFO) and releases all Arena chunks together
    printf("drops={}\n", gDrops);
    return 0;
}
```

Expected output:

```text
xs[0]=7
drops=1
```

## Next Step

- Standardize error handling and `--strict` builds → [03 Error Handling Strategy & `--strict`](03-error-handling.md)
