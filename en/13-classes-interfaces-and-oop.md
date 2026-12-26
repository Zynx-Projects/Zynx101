# Chapter 13: Classes, Interfaces, Polymorphism and `new`/`delete`

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 12](12-defer-and-raii-lifetime.md).
- **Goals**:
  1. Use `class` fields, visibility (`pub`/`private`/`protected`), `static` members, constructors, and `~Class()` destructors.
  2. Apply single inheritance (`: super(...)`), `virtual`/`override`, multiple `interface` implementations, and `is` checks.
  3. Distinguish stack RAII instances from heap-allocated `new T(...)` / `delete ptr;` and understand `E0244`/`E0245`.
  4. Prevent object slicing (`E0230`) and visibility/override errors (`E0232`–`E0234`).

> **New terms in this chapter**: [Destructor](glossary.md#destructor) · [vtable](glossary.md#vtable) · [Fat pointer](glossary.md#fat-pointer) · [Move-Only](glossary.md#move-only)

---

## 2. Core Model: `struct` vs `class` `Deep Dive` { #core-model }

- **`struct`**: Passive value aggregate (no ctors, dtors, or vtable).
- **`class`**: Supports encapsulation, RAII `~Class()`, single inheritance, interfaces, and virtual dispatch. Stack instances run `~Class()` automatically on scope exit; heap instances (`new T(...)`) require `delete p;`.

```text
Polymorphic class instance layout:
[ vtable_ptr (8B) | Base fields... | Derived fields... ]
```

Assigning a derived **value** to a base **value** is forbidden (`E0230` object slicing); polymorphism operates through `*Base` pointers.

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: Encapsulation, `static` Fields, and Stack RAII

```zynx
import "std/console";

class Counter {
    private int value;
    pub static int created = 0;

    pub Counter(int initial) {
        this.value = initial;
        Counter::created += 1;
    }

    ~Counter() {
        printf("~Counter({})\n", this.value);
    }

    pub fn inc(int d) => void {
        this.value += d;
    }

    pub fn get() => int => this.value;
}

fn main() => int {
    Counter c = Counter(10);
    c.inc(1);
    c.inc(4);
    printf("value={} created={}\n", c.get(), Counter::created);
    return 0;
} // ~Counter(15) runs automatically
```

Expected output:

```text
value=15 created=1
~Counter(15)
```

### Example 2: Inheritance, `virtual`/`override`, `interface`, `is`, and `new`/`delete`

```zynx
import "std/console";

interface Describable {
    fn tag() => str;
}

class Animal {
    protected str name;

    pub Animal(str name) {
        this.name = name;
    }

    pub virtual fn speak() => str => "...";
}

class Dog : Animal, Describable {
    pub Dog(str name) : super(name) {}

    pub override fn speak() => str => "woof";

    pub fn tag() => str => this.name;
}

fn main() => int {
    *Dog d = new Dog("Rex");
    *Animal base = d;
    printf("speak={} tag={} isDog={}\n", base.speak(), d.tag(), base is Dog);
    delete d;
    return 0;
}
```

Expected output:

```text
speak=woof tag=Rex isDog=true
```

---

## 4. Under the Hood: Conservative `delete` Diagnostics `Deep Dive` { #under-the-hood }

Starting in `0.2.0` (and expanded across branches in `0.2.3`), `sema` runs conservative `may-be-freed` tracking for class pointers:
- **`E0244`**: Double `delete` of the same pointer variable on a straight-line path or after merging reachable `if`/`else`/`match` branches.
- **`E0245`**: Dereferencing, member access, or indexing a possibly freed pointer after `delete`.
- Early-exiting branches (e.g., `if c { delete p; return; }`) and reassignments (`p = new T();`) do not trigger false positives.

> Honest scope: these checks do not track pointer aliases or cross-function lifetimes and are not a full borrow checker. Prefer stack RAII objects, `std/arena`, or `std/rc`. Escaping `this` captures emit `warning[W0202]`.

---

## 5. Common Errors & Debugging `Core` { #common-errors }

| Code | Meaning | Fix |
| --- | --- | --- |
| `E0230` | Object slicing | Use `*Animal` instead of value `Animal` |
| `E0231` | Generic method cannot be `virtual`/`override` | Move type parameter to the `class` |
| `E0232` | Member visibility violation | Respect `private`/`protected` |
| `E0233` | Bad `override` | Mark base `virtual` and match signatures |
| `E0234` | Missing interface method | Implement all methods declared in the interface |
| `E0244` | Double `delete` | Delete once or set `p = null;` |
| `E0245` | Use after `delete` | Complete reads before `delete` |

---

## 6. Comparison & Exercises `Optional` { #comparison-and-exercises }

| Feature | Zynx `0.5.0` | C++ | Kotlin |
| --- | --- | --- | --- |
| Stack RAII | Default (`~Class()`) | Default | None (GC / `use`) |
| Heap object | `new T(...)` / `delete p;` | `new` / `delete` | GC-managed |
| Slicing guard | Compile-time `E0230` | Unchecked by default | No value slicing |
| Inheritance | Single class + multi interface | Multiple classes | Single class + multi interface |

### Exercises
1. **Starter**: Build a `TimerGuard` class printing `"start"` on construction and `"end"` on destruction inside nested blocks.
2. **Intermediate**: Define `interface Shape { fn area() => float; }` and implement it on `Circle` and `Rect`.
3. **Challenge**: Trigger `E0245` intentionally with a tiny snippet, verify the diagnostic, then fix it.

<details>
<summary>Hints (click to expand)</summary>

- Both `Circle` and `Rect` must declare `pub fn area() => float` or `E0234` triggers.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Action | Syntax |
| --- | --- |
| Stack RAII | `Counter c = Counter(0);` |
| Heap object | `*Dog d = new Dog("Rex"); delete d;` |
| Super ctor | `pub Dog(str n) : super(n) {}` |
| Virtual / override | `pub virtual fn f()` / `pub override fn f()` |
| Runtime type test | `base is Dog` |
| Error codes | `E0230`–`E0234`, `E0244`, `E0245` |
| Next | [Chapter 14: Layered Memory Control, Alignment and Arena](14-memory-alloc-and-arena.md) |

---

## Supplement: Virtual Destructors, Interface Fat Pointers & Move-Only Rules `Deep Dive` { #supplement-notes }

- **Virtual destructor on `delete`**: Deleting a polymorphic `*Base` dispatches through `__vptr[1]` (`dtor_fn`) to invoke the derived destructor before `free`. Non-polymorphic classes invoke `~Class()` statically.
- **Zero `__vptr` for non-polymorphic classes**: `class Plain { pub int x; }` is `8` bytes (no `__vptr`); only polymorphic classes carry an 8B `__vptr` at offset `0`.
- **Interface fat pointer**: `16B { *void data_ptr, *void itable_ptr }`.
- **`delete null`**: Guaranteed safe no-op.
- **Move-Only rule**: Explicit copy constructors are not implemented yet; treat classes with `~Class()` as Move-Only (pass by `*T` or share via `Rc<T>`/`Arc<T>`).
- **`as` downcast & `static` init**: Use `is` to check and `as` to cast across polymorphic hierarchies; `static` fields initialize single-threaded before `main` in module order.
---

## `v0.6` Preview Update: Destructor Classes Are Move-Only by Default (`E0248`) `Core` { #v06-preview-e0248 }

- Classes defining `~Class()` now fail value-copying or capture by default with **`E0248`** unless explicitly opted in via `@allow("copy")`.
- Prefer passing/borrowing via `*ClassName` pointers to prevent double-free bugs.
