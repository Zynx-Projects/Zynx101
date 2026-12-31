# 17 Reference Counting `Rc` / `Arc` & `Weak`

> **In one sentence**: Share ownership explicitly with `Rc<T>`/`Arc<T>`, recursive `dropInPlace<T>` teardown, and lock-free `Weak<T>`/`ArcWeak<T>` upgrades to break reference cycles. · **Time**: 10 min · **Prereq**: [16 Layered Memory Control & `Arena::registerDrop`](16-allocators-and-arena.md)

## 1. Your First `Rc<T>` and `Weak<T>`

`std/core/rc` provides single-threaded `Rc<T>`/`Weak<T>` and thread-safe atomic `Arc<T>`/`ArcWeak<T>`. Cloning a strong handle is always explicit via `Rc<T>(r.share())` or `Arc<T>(a.share())`:

```zynx
import "std/io/console";
import "std/core/rc";
import "std/core/option";

class Resource {
    pub int id;
    pub Resource(int id) { this.id = id; }
    ~Resource() { printf("drop Resource({})\n", this.id); }
}

fn main() => int {
    Rc<Resource> r1 = Rc<Resource>(rcNewBox<Resource>(Resource(42)));
    Weak<Resource> w = Weak<Resource>(r1.downgrade());
    {
        Rc<Resource> r2 = Rc<Resource>(r1.share());
        printf("strong={} weak={}\n", r1.strongCount(), r1.weakCount());
        match r2.tryGet() {
            Some(p) => printf("val={}\n", p.id),
            None => println("empty"),
        }
    }
    printf("after inner: strong={} alive={}\n", r1.strongCount(), w.isAlive());
    return 0;
}
```

Output:

```text
strong=2 weak=2
val=42
after inner: strong=1 alive=true
drop Resource(42)
```

**Try it**: put `r1` inside an inner block so it drops first, then check `w.isAlive()` and `*RcBox<Resource> up = w.upgradeBox();` outside the block to confirm `upgradeBox()` returns `null`.

## 2. Core APIs

### 2.1 `Arc<T>` and `ArcWeak<T>` (Lock-Free Upgrade)

Use `Arc<T>` and `ArcWeak<T>` across OS threads: refcounts use `atomic_add`, and `ArcWeak::upgradeBox()` runs a lock-free `atomic_cas` loop so a value whose strong count hit `0` can never be resurrected:

```zynx
import "std/io/console";
import "std/core/rc";
import "std/core/option";

fn main() => int {
    Arc<int> a = Arc<int>(arcNewBox<int>(100));
    ArcWeak<int> aw = ArcWeak<int>(a.downgrade());

    *ArcBox<int> up = aw.upgradeBox();
    if up != null {
        Arc<int> a2 = Arc<int>(up);
        match a2.tryGet() {
            Some(p) => printf("strong={} val={}\n", a.strongCount(), *p),
            None => println("empty"),
        }
    }
    printf("after upgrade scope: strong={} weak={}\n", a.strongCount(), a.weakCount());
    return 0;
}
```

Output:

```text
strong=2 val=100
after upgrade scope: strong=1 weak=2
```

Note: `weakCount` includes **1 implicit weak slot** representing all strong references, so one explicit `ArcWeak` alongside live strong handles reports `weakCount() == 2`.

### 2.2 Wrapping `upgradeBox()` Immediately

- `share()`, `downgrade()`, and `upgradeBox()` return an owning raw control-block pointer (`null` if `upgradeBox()` fails).
- Always wrap non-null results immediately in `Rc<T>(ptr)` / `Arc<T>(ptr)` / `Weak<T>(ptr)` / `ArcWeak<T>(ptr)` to avoid leaking the incremented refcount.
- Prefer `tryGet() => Option<*T>` over raw `get()` to handle detached handles safely.

### 2.3 Cycle Limitation

`std/core/rc` has **no cycle collector**. Two objects holding strong `Rc<T>` / `Arc<T>` references to each other never reach `strongCount == 0` and will leak. Break cycles by making back-edges/caches `Weak<T>` or `ArcWeak<T>`.

## 3. Common Compiler Errors

### 3.1 Using `Rc<T>` / `Arc<T>` After Move (`E0252`)

Because `Rc<T>` defines `~Rc()`, passing it by value moves ownership and reusing the original binding fails with `E0252`:

```zynx
// expect-error: E0252
import "std/core/rc";

fn takeRc(Rc<int> r) => int => r.strongCount();

fn main() => int {
    Rc<int> r = Rc<int>(rcNewBox<int>(1));
    int n = takeRc(r);
    return n + r.strongCount(); // E0252: use of moved value 'r'
}
```

**Fix**: borrow via `*Rc<int>`, or explicitly share via `Rc<int>(r.share())`.

### 3.2 Reusing Original `Rc<T>` After Assignment Move (`E0252`)

```zynx
// expect-error: E0252
import "std/core/rc";

class Res {
    pub int v;
    pub Res(int v) { this.v = v; }
    ~Res() {}
}

fn main() => int {
    Rc<Res> r = Rc<Res>(rcNewBox<Res>(Res(1)));
    Rc<Res> r2 = r;
    return r.strongCount() + r2.strongCount();
}
```

**Fix**: replace `Rc<Res> r2 = r;` with `Rc<Res> r2 = Rc<Res>(r.share());`.

## 4. Going Deeper

<details>
<summary>Under the hood: Two-count control block and <code>dropInPlace&lt;T&gt;</code></summary>

```text
RcBox<T> / ArcBox<T>:
  offset  0 : int count       // strong count (runs dropInPlace<T>(&b.value) at 0)
  offset  8 : int weakCount   // weak count (starts at 1 for the implicit strong group slot)
  offset 16 : T   value       // inline stored payload
```

Teardown happens in two steps:
1. When the last strong handle drops (`count == 0`), `dropInPlace<T>(&b.value)` recursively destroys `T`, then decrements `weakCount`.
2. When the last weak handle drops (`weakCount == 0`), `free(b as *u8)` releases the control block.

- `Arc<T>` synchronizes only the refcounts; **mutating `T` concurrently still requires a `Mutex` or `AtomicInt`** (see [20 Concurrency & async/await](20-concurrency-and-async.md)).

</details>

## 5. Exercises

1. **Basic**: create an `Rc<int>`, clone two handles inside an inner block, and print `strongCount()` inside and after the block.
   <details><summary>Hint</summary>Use `Rc<int>(r.share())` for each extra strong handle.</details>
2. **Intermediate**: let the last `Rc<Resource>` drop inside a block while keeping a `Weak<Resource>` outside, confirming the destructor fires immediately and `upgradeBox()` returns `null`.
   <details><summary>Hint</summary>Construct `Weak` outside the block and `Rc` inside.</details>
3. **Challenge**: combine `Arc<int>` and `ArcWeak<int>` with a `match` over `tryGet()` after verifying `upgradeBox() != null`.
   <details><summary>Hint</summary>Wrap `up` in `Arc<int>(up)` only when `up != null`.</details>

## 6. Cheat Sheet & Next Step

| API | Purpose |
| --- | --- |
| `Rc<T>(rcNewBox<T>(v))` / `Rc<T>(r.share())` | Single-threaded strong handle & explicit clone |
| `Arc<T>(arcNewBox<T>(v))` / `Arc<T>(a.share())` | Atomic thread-safe strong handle & clone |
| `Weak<T>(r.downgrade())` / `ArcWeak<T>(a.downgrade())` | Non-owning weak handle (breaks cycles) |
| `w.upgradeBox()` / `r.tryGet()` | Upgrade (`ArcWeak` lock-free CAS) / safe `Option<*T>` borrow |

- **Next**: [18 Modules, TOML `.zm`, `alias::Type` & `ZXA1` `.zp`](18-modules-and-packages.md)
