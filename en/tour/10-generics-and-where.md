# 10 Generics, Monomorphization & where Bounds

> **In one sentence**: Master generic `fn`/`struct`/`enum`/`class` monomorphization, contextual `where T: Bound` (`Eq`/`Ord`/`Copy`/interfaces), and `E0249`/`E0231`. · **Time**: 9 min · **Prereq**: [09 Option<T>, Result<T, E>, try & !!](09-option-result-and-try.md)

## 1. Run It First

```zynx
import "std/io/console";

struct Pair<A, B> {
    A first;
    B second;
}

fn maxVal<T>(T a, T b) => T where T: Ord {
    return if a > b { a } else { b };
}

fn isSame<T>(T a, T b) => bool where T: Eq + Copy {
    return a == b;
}

fn main() => int {
    val p = Pair<int, str> { first: maxVal(3, 9), second: "hi" };
    printf("max={} eq={} tag={}\n", p.first, isSame(4, 4), p.second);
    return 0;
}
```

Expected output:

```text
max=9 eq=true tag=hi
```

**Try it**: change `maxVal(3, 9)` to `maxVal("alpha", "beta")` to see a second `str` monomorphization print `beta`.

## 2. Generic Declarations & `where` Bounds

### 2.1 Generic `enum`, `struct`, and `class` (Auto-Split `>>`)

Generic templates emit no code on their own; each concrete instantiation generates a deterministic monomorphized item with zero boxing overhead. Nested `>>` tokens (as in `Option<Option<int>>`) are split automatically.

```zynx
import "std/io/console";
import "std/core/option";

class Box<T> where T: Copy {
    pub T value;
    pub Box(T v) { this.value = v; }
    pub fn get() => T => this.value;
}

fn main() => int {
    Box<int> b = Box<int>(21);
    Option<Option<int>> nested = Option<Option<int>>::Some(Option<int>::Some(b.get()));
    val out = match nested {
        Some(inner) => unwrapOr(inner, 0),
        None => 0,
    };
    printf("out={out}\n");
    return 0;
}
```

Expected output:

```text
out=21
```

### 2.2 Contextual `where T: Bound` (Preserves 43 Keywords)

`where` is parsed contextually after generic declaration headers without reserving a new keyword. Combine bounds with `+` and separate clauses with `,`:

| Bound | Satisfied By |
| --- | --- |
| `Eq` | Integer types, `float`, `f32`, `bool`, `str`, raw pointers `*T` |
| `Ord` | Integer types, `float`, `f32`, `str` |
| `Copy` | Any type without a destructor (`!ty_has_dtor(T)`) |
| User `interface` | Any `class` implementing that interface |

```zynx
import "std/io/console";

interface Labelable {
    fn label() => str;
}

class Tag : Labelable {
    private str name;
    pub Tag(str n) { this.name = n; }
    pub fn label() => str => this.name;
}

fn printLabel<T>(*T item) => void where T: Labelable {
    println(item.label());
}

fn main() => int {
    Tag t = Tag("release");
    printLabel(&t);
    return 0;
}
```

Expected output:

```text
release
```

## 3. Common Compiler Errors

### 3.1 Unsatisfied `where` Bound (`E0249`)

```zynx
// expect-error: E0249
import "std/text/string";

fn cloneCopy<T>(T x) => T where T: Copy => x;

fn main() => int {
    String s = String("hi");
    val _ = cloneCopy(s);
    return 0;
}
```

`String` carries `~String()`, so it fails `Copy` and emits `E0249` at monomorphization time (unknown type parameters or bound names also trigger `E0249`). **Fix**: pass `*String` or borrow via `s.view()` (`str` satisfies `Copy`).

### 3.2 Generic Methods Cannot Be `virtual` / `override` (`E0231`)

```zynx
// expect-error: E0231
class Base {
    pub Base() {}
    pub virtual fn id<T>(T x) => T => x;
}

fn main() => int {
    return 0;
}
```

Vtable slots are fixed at class definition time, so generic methods cannot be `virtual` or `override`. **Fix**: remove `virtual` / `override`, or move the type parameter to `class Base<T>`.

## 4. Deeper: Monomorphization & Comparison

<details>
<summary>Deeper: Compile-time monomorphization pipeline and C++ / Rust / Go comparison</summary>

```text
fn maxVal<T>(T a, T b) => T where T: Ord
   ├─ maxVal(3, 9)         ──▶ check Ord(int) ✓ ──▶ maxVal__int
   ├─ maxVal("a", "b")     ──▶ check Ord(str) ✓ ──▶ maxVal__str
   └─ maxVal(true, false)  ──▶ check Ord(bool) ✗ ──▶ error[E0249]
```

- Concrete instances use deterministic mangling (e.g. `Option__int`, `Pair__int__str`) with zero type erasure or boxing.
- Exceeding the recursive instantiation limit emits `E0212`.

| Feature | Zynx | C++ | Rust | Go |
| --- | --- | --- | --- | --- |
| Strategy | Monomorphization | Monomorphization | Monomorphization | Hybrid GC stencils |
| Bounds syntax | Contextual `where T: A + B` | `requires` / Concepts | `where T: A + B` | `[T cmp.Ordered]` |
| Check time | Instantiation (`E0249`) | Instantiation | Definition | Definition |
| Virtual generic | Disallowed (`E0231`) | Disallowed | Not object-safe | No virtual methods |

</details>

## 5. Exercises

1. **Basic**: Define `struct Wrap<T> { T inner; }` and instantiate both `Wrap<int>` and `Wrap<str>`.
   <details><summary>Hint</summary>`Wrap<int> { inner: 7 }` and `Wrap<str> { inner: "ok" }`.</details>
2. **Intermediate**: Write `fn minOf<T>(T a, T b) => T where T: Ord` and test it with `int`, `float`, and `str`.
   <details><summary>Hint</summary>`if a < b { a } else { b }`.</details>
3. **Debug**: Try `maxVal(true, false)` and confirm `bool` violates `Ord` with `E0249`.
   <details><summary>Hint</summary>`bool` satisfies `Eq` and `Copy`, not `Ord`.</details>

## 6. Cheat Sheet & Next Step

| Form | Meaning |
| --- | --- |
| `fn f<T>(T x) => T where T: Ord` | Generic function with built-in bound |
| `struct S<A, B>` / `enum E<T>` / `class C<T>` | Monomorphized generic types |
| `where T: Eq + Copy` / `where T: MyIface` | Combined bounds (failure → `E0249`) |
| `virtual fn m<T>(...)` | Disallowed (`E0231`) |

- Next step → [11 Closures Fn (RC/drop_fn) & std/core/scope](11-closures-and-scope.md)
