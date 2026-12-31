# 13 Classes, Interfaces, Polymorphism & `E0248` Move-Only

> **In one sentence**: Master Zynx's hybrid object model (C++ deterministic value/destructor semantics plus Java single-inheritance and multi-interface dispatch) and the default `E0248` move-only safeguard. · **Time**: 12 min · **Prereq**: [12 `defer`, RAII & Located `panic`](12-defer-and-raii.md)

## 1. Your First Class Hierarchy and Interface

Classes are non-virtual with zero `__vptr` overhead by default; an 8-byte `__vptr` is added only when a class declares a `virtual` method, inherits a polymorphic base, or implements an `interface`:

```zynx
import "std/io/console";

interface Speak {
    fn speak() => str;
}

class Animal : Speak {
    protected str name;

    pub Animal(str name) {
        this.name = name;
    }

    pub virtual fn speak() => str {
        return "...";
    }
}

class Dog : Animal {
    pub Dog(str name) : super(name) {}

    pub override fn speak() => str {
        return this.name + ": woof";
    }
}

fn main() => int {
    Dog d = Dog("Buddy");
    *Animal a = &d;
    println(a.speak());
    printf("is Dog: {}\n", a is Dog);
    return 0;
}
```

Output:

```text
Buddy: woof
is Dog: true
```

**Try it**: call through an interface fat pointer (`Speak s = &d; println(s.speak());`), then add `pub static int count = 0;` to `Animal` and access it via `Animal::count`.

## 2. Visibility, Statics, and Move-Only

### 2.1 Visibility Modifiers and `static` Members

- `pub`: accessible everywhere.
- `protected`: accessible in the declaring class and subclasses.
- `private` (default inside `class`): accessible only inside the declaring class.
- `static` fields live in `.data`; `static` methods take no `this` and are called via `ClassName::member`.

```zynx
import "std/io/console";

class Config {
    pub static int maxRetries = 3;
    private int current;

    pub Config(int cur) { this.current = cur; }
    pub static fn defaultRetries() => int => Config::maxRetries;
    pub fn get() => int => this.current;
}

fn main() => int {
    Config cfg = Config(1);
    printf("max={} cur={}\n", Config::defaultRetries(), cfg.get());
    return 0;
}
```

Output:

```text
max=3 cur=1
```

### 2.2 Default Move-Only (`E0252` / `E0248`) and `@allow("copy")`

Any class defining `~Class()` allows a single move guarded by a runtime `drop_flag`; reusing the moved binding raises **`E0252`**, and capturing or copying a non-movable destructor value by value raises **`E0248`**:

```zynx
// expect-error: E0252
class Buffer {
    pub int id;
    pub Buffer(int id) { this.id = id; }
    ~Buffer() {}
}

fn consume(Buffer b) => int {
    return b.id;
}

fn main() => int {
    Buffer buf = Buffer(42);
    int n = consume(buf);
    return n + buf.id; // E0252: use of moved value 'buf'
}
```

Prefer borrowing via pointer (`*Buffer`) or sharing via `Rc<T>` / `Arc<T>`. Only annotate `@allow("copy")` on functions or methods that implement intentional transfer/container semantics:

```zynx
import "std/io/console";

class Token {
    pub int id;
    pub Token(int id) { this.id = id; }
    ~Token() {}
}

fn readByPtr(*Token t) => int => t.id;

fn main() => int {
    Token tok = Token(9);
    printf("id={}\n", readByPtr(&tok));
    return 0;
}
```

Output:

```text
id=9
```

## 3. Common Compiler Errors (`E0230`–`E0234`)

| Code | Meaning | Fix |
| --- | --- | --- |
| `E0230` | Object slicing: assigning a derived **value** to a base **value** | Use `*Base b = &d;` or interface `I x = &d;` |
| `E0231` | Generic method cannot be `virtual` / `override` | Remove type parameters or drop `virtual` |
| `E0232` | Accessing invisible `private` / `protected` member | Widen visibility or add a `pub` getter |
| `E0233` | `override` on non-virtual method or signature mismatch | Mark base method `virtual` and match signature |
| `E0234` | Class does not implement all interface methods | Implement the missing method(s) |

### 3.1 Object Slicing (`E0230`)

```zynx
// expect-error: E0230
class Base {
    pub Base() {}
    pub virtual fn id() => int => 1;
}

class Child : Base {
    int extra;
    pub Child() : super() { this.extra = 2; }
    pub override fn id() => int => 2;
}

fn main() => int {
    Child c = Child();
    Base b = c;
    return b.id();
}
```

**Fix**: change `Base b = c;` to `*Base b = &c;`.

### 3.2 Overriding a Non-Virtual Method (`E0233`)

```zynx
// expect-error: E0233
class Base {
    pub Base() {}
    pub fn id() => int => 1;
}

class Child : Base {
    pub Child() : super() {}
    pub override fn id() => int => 2;
}

fn main() => int {
    Child c = Child();
    return c.id();
}
```

**Fix**: add `virtual` to `Base::id`.

## 4. Going Deeper

<details>
<summary>Under the hood: Object layout, <code>__vptr</code>, and interface fat pointers</summary>

```text
Non-polymorphic class (zero overhead, matches struct):
  [ base fields ... | derived fields ... ]

Polymorphic class (virtual method or interface implementation):
  offset 0 : *VTable __vptr  -->  [ *TypeInfo, *dtor_fn, *vmethod_0, ... ]
  offset 8 : [ base fields ... | derived fields ... ]

Interface fat pointer (16 B):
  offset 0 : *void data_ptr
  offset 8 : *void itable_ptr
```

- **Devirtualization**: calling a `virtual` method on a concrete stack value (`Dog d = Dog("Buddy"); d.speak();`) resolves directly to `Dog::speak(&d)` without touching the vtable.
- **Cross-module RTTI**: `is` and `as` compare `TypeInfo` pointers first, falling back to `(type_id, name)` so duplicate metadata across `.zp` or dynamic-library boundaries never misfires.
- **Construction order**: `super(...)` runs with `__vptr` pointing to `Base`; `__vptr` switches to `Derived` upon entering the derived constructor body.

</details>

## 5. Exercises

1. **Basic**: define `interface Shape { fn area() => int; }` with `Rect` and `Square` classes and invoke `area()` through a `Shape` fat pointer.
   <details><summary>Hint</summary>`Rect r = Rect(3, 4); Shape s = &r;`.</details>
2. **Intermediate**: add `~Animal()` to `Animal`, verify passing it by value fails with `E0248`, then switch the callee to take `*Animal`.
   <details><summary>Hint</summary>Mirror `readByPtr` in §2.2.</details>
3. **Challenge**: trigger both `E0234` (missing interface method) and `E0231` (`virtual fn f<T>`), read the exact diagnostics, and fix them.
   <details><summary>Hint</summary>Every method declared in the interface needs a matching `pub` implementation on the class.</details>

## 6. Cheat Sheet & Next Step

| Construct / Diagnostic | Meaning |
| --- | --- |
| `class D : B, I1, I2` | Single base class + multiple interfaces |
| `pub` / `protected` / `private` | Default `private`; statics use `Class::member` |
| `virtual` / `override` | Explicit virtual dispatch; stack values devirtualize |
| `E0230`–`E0234` | Slicing / generic virtual / visibility / bad override / missing iface method |
| `E0248` / `@allow("copy")` | `~Class()` types are Move-Only unless explicitly opted in |

- **Next**: [14 Generic Collections, JSON & Scalar Math](14-collections-json-and-math.md)
