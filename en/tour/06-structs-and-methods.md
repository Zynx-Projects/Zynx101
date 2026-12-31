# 06 Structs & `this` Extension Functions

> **In one sentence**: Learn value-typed `struct`s, field literals, nested structs, and zero-vtable `this` extension functions. · **Time**: 7 min · **Prereq**: [05 Functions, Overloads, Variadics, Defaults & Destructuring](05-functions-and-ergonomics.md)

## 1. Run It First

```zynx
import "std/io/console";

struct Vec2 {
    float x;
    float y;
}

fn normSq(this Vec2 v) => float => v.x * v.x + v.y * v.y;

fn translate(this Vec2 v, float dx, float dy) => Vec2 {
    return Vec2 { x: v.x + dx, y: v.y + dy };
}

fn main() => int {
    val p = Vec2 { x: 3.0, y: 4.0 };
    val q = p.translate(1.0, -2.0);
    printf("normSq={%.1} q=({%.1}, {%.1})\n", p.normSq(), q.x, q.y);
    return 0;
}
```

Expected output:

```text
normSq=25.0 q=(4.0, 2.0)
```

**Try it**: add `fn manhattan(this Vec2 v) => float` and call it both as `p.manhattan()` and `manhattan(p)`.

## 2. Struct Composition & Extension Functions

### 2.1 Field Literals, Nesting & Value Copies

Every struct requires at least one field. Literals use `Name { field: value }` (list all fields by convention; unknown fields fail with `E0210`). Structs are value-copied on assignment and argument passing (raw pointers and `@repr(C)` layout are covered in [15 Raw Pointers & `@repr(C)`](15-pointers-and-layout.md)).

```zynx
import "std/io/console";

struct Point {
    int x;
    int y;
}

struct Rect {
    Point origin;
    int w;
    int h;
}

fn area(this Rect r) => int => r.w * r.h;

fn main() => int {
    Rect r = Rect {
        origin: Point { x: 2, y: 5 },
        w: 6,
        h: 4,
    };
    Rect copy = r;
    copy.origin.x = 9;
    printf("r.x={} copy.x={} area={}\n", r.origin.x, copy.origin.x, r.area());
    return 0;
}
```

Expected output:

```text
r.x=2 copy.x=9 area=24
```

### 2.2 `this` Extension Functions: Zero-Vtable Static Rewrite

Prefixing a top-level function's first parameter with `this` enables method syntax `v.method(a, b)`. Sema statically rewrites it to `method(v, a, b)` with zero vtable overhead and without coupling methods inside the `struct` block.

```zynx
import "std/io/console";

struct Counter {
    int value;
}

fn next(this Counter c, int step = 1) => Counter {
    return Counter { value: c.value + step };
}

fn main() => int {
    val c0 = Counter { value: 10 };
    val c1 = c0.next(1);
    val c2 = c1.next(step: 5);
    val c3 = next(c2);
    printf("c0={} c1={} c2={} c3={}\n", c0.value, c1.value, c2.value, c3.value);
    return 0;
}
```

Expected output:

```text
c0=10 c1=11 c2=16 c3=17
```

> Note: when omitting a trailing default argument, call the free-function form `next(c2)`. Method syntax supports explicit or named arguments such as `c1.next(step: 5)`.

## 3. Common Compiler Errors

### 3.1 Unknown Field in Struct Literal (`E0210`)

```zynx
// expect-error: E0210
struct Pair {
    int left;
    int right;
}

fn main() => int {
    val p = Pair { left: 1, bad: 0 };
    return p.left;
}
```

**Fix**: use declared field names (`Pair { left: 1, right: 0 }`). Unknown struct names and generic structs missing `<T...>` also report `E0210`.

### 3.2 Empty Struct or Infinite Value Recursion (`E0212`)

```zynx
// expect-error: E0212
struct Empty {
}

fn main() => int {
    return 0;
}
```

**Fix**: declare at least one field. Direct by-value self-recursion also reports `E0212` (break cycles with slices or pointers; see [15 Raw Pointers & `@repr(C)`](15-pointers-and-layout.md)).

## 4. Deeper: Static Rewrite & Memory Layout

<details>
<summary>Deeper: Struct alignment layout and C / Rust / Go comparison</summary>

```text
struct Rect { Point origin; int w; int h; }   (sizeof = 32B, align = 8B)
┌────────────┬────────────┬────────────┬────────────┐
│ origin.x   │ origin.y   │ w          │ h          │
│ offset 0   │ offset 8   │ offset 16  │ offset 24  │
└────────────┴────────────┴────────────┴────────────┘

Rewrite: r.area()  ──(compile-time static call)──▶  area(r)   (0 vtable, 0 dispatch)
```

| Feature | Zynx (`struct`) | C (`struct`) | Rust (`struct`) | Go (`struct`) |
| --- | --- | --- | --- | --- |
| Method syntax | Top-level `fn f(this T v)` | None | `impl T { fn f(&self) }` | `func (v T) f()` |
| Runtime vtable | None (use `class`/`interface` for dispatch) | None | None (use `dyn Trait`) | Interface boxes only |
| Literal check | Rejects unknown fields & missing `<T...>` (`E0210`) | Partial allowed (zeroed) | All fields required | Partial allowed (zeroed) |

</details>

## 5. Exercises

1. **Basic**: Define `struct Temp { float c; }` with `fn toF(this Temp t) => float` and print `25.0` as `77.0`.
   <details><summary>Hint</summary>`t.c * 1.8 + 32.0`.</details>
2. **Intermediate**: Define `struct Range { int lo; int hi; }` with `contains(this Range r, int x) => bool` and `len(this Range r) => int`.
   <details><summary>Hint</summary>`x >= r.lo && x < r.hi`; `if r.hi > r.lo { r.hi - r.lo } else { 0 }`.</details>
3. **Debug**: Remove parentheses from `if (Pair { left: 1, right: 2 }.left == 1)` and observe the parsing ambiguity.
   <details><summary>Hint</summary>Bare `Pair {` in a condition starts the `if` body block; wrap struct literals in `(...)`.</details>

## 6. Cheat Sheet & Next Step

| Form | Purpose |
| --- | --- |
| `struct S { int a; float b; }` | Declare value struct (at least 1 field) |
| `val s = S { a: 1, b: 2.0 };` | Construct literal (provide all fields) |
| `fn foo(this S s) => int => s.a;` | `this` extension function (`s.foo()` static call) |
| `sizeof(S)` | Aligned byte size of `S` |

- Next step → [07 Slices, UTF-8 Strings & Ownership](07-slices-and-strings.md)
