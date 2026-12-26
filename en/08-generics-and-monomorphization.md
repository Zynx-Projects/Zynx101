# Chapter 8: Generics and Compile-Time Monomorphization

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 7](07-functions-overloads-and-ergonomics.md).
- **Goals**:
  1. Write generic `fn<T>`, `struct<T>`, `enum<T>`, and `class<T>`.
  2. Understand compile-time monomorphization, type inference, and nested `>>` splitting.
  3. Express generic behavior without trait bounds by passing function pointers (like `HashMap<K, V>`).
  4. Avoid recursive self-references (`E0212`) and C ABI export restrictions (`E0216`/`E0225`).

> **New terms in this chapter**: [Generics](glossary.md#generics) · [Monomorphization](glossary.md#monomorphization)

---

## 2. Core Model: Zero Type Erasure, Zero Runtime Dictionaries `Deep Dive` { #core-model }

```mermaid
flowchart LR
    G["fn pickFirst#lt;T#gt;(T a, T b) =#gt; T"] --> I1["pickFirst#lt;int#gt; (8B)"]
    G --> I2["pickFirst#lt;str#gt; (16B)"]
    G --> I3["pickFirst#lt;float#gt; (8B XMM)"]
```

Each unique concrete type argument tuple generates a specialized definition during `sema`—no boxing and no vtable indirection, at the cost of extra code size per instantiation.

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: Generic Functions, Inference, and Nested `>>`

```zynx
import "std/console";
import "std/option";

fn pickFirst<T>(T a, T b) => T => a;
fn swapPair<A, B>(A a, B b) => (B, A) {
    return (b, a);
}

fn main() => int {
    printf("int={} str={}\n", pickFirst(10, 20), pickFirst("hi", "bye"));
    printf("explicit={}\n", pickFirst<float>(1.5, 2.5));

    val (right, left) = swapPair(42, "answer");
    printf("right={} left={}\n", right, left);

    // Nested generics: `>>` splits automatically into two `>` tokens
    Option<Option<int>> nested = Option::Some(Option::Some(99));
    match nested {
        Some(inner) => {
            match inner {
                Some(v) => printf("nested={}\n", v),
                None => printf("inner none\n"),
            }
        },
        None => printf("outer none\n"),
    }
    return 0;
}
```

Expected output:

```text
int=10 str=hi
explicit=1.5
right=answer left=42
nested=99
```

### Example 2: Generic `struct<T>`, `enum<T>`, and Function-Pointer Callbacks

```zynx
import "std/console";

struct Pair<A, B> {
    A first;
    B second;
}

enum Either<L, R> {
    Left(L),
    Right(R),
}

fn findMaxIndex<T>([]T items, fn(T, T) => bool lessThan) => int {
    if items.len == 0 {
        return -1;
    }
    int best = 0;
    int i = 1;
    while i < items.len {
        if lessThan(items[best], items[i]) {
            best = i;
        }
        i += 1;
    }
    return best;
}

fn ltInt(int a, int b) => bool => a < b;

fn main() => int {
    Pair<str, int> p = Pair<str, int> { first: "score", second: 95 };
    printf("{}={}\n", p.first, p.second);

    Either<int, str> e = Either::Right("ok");
    match e {
        Left(n) => printf("left={}\n", n),
        Right(s) => printf("right={}\n", s),
    }

    []int arr = [3, 19, 7, 12];
    int idx = findMaxIndex<int>(arr, ltInt);
    printf("max_idx={} val={}\n", idx, arr[idx]);
    return 0;
}
```

Expected output:

```text
score=95
right=ok
max_idx=1 val=19
```

---

## 4. Under the Hood & Limits `Deep Dive` { #under-the-hood }

- Supported on top-level `fn`, `struct`, `enum`, and `class`.
- **Generic methods cannot be `virtual` or `override`** (`E0231`).
- **Generic functions cannot use `@extern` / `@export("c")`** (`E0216` / `E0225`).
- **Generic classes cannot mention their own generic type recursively in method signatures** (`E0212`)—which is why `std/rc::Rc<T>` exposes `share() => *RcBox<T>` (Chapter 15).

---

## 5. Common Errors & Debugging `Core` { #common-errors }

```text
error[E0212]: invalid recursive type or generic self-reference
```
- Break self-references using a helper pointer like `*BoxData<T>` or `*Node<T>`.

```text
error[E0231]: generic method cannot be virtual or override
```
- Hoist the type parameter to the `class`, or use a concrete/interface signature.

---

## 6. Comparison & Exercises `Optional` { #comparison-and-exercises }

| Language | Strategy | Bounds | Nested `>>` |
| --- | --- | --- | --- |
| **Zynx** | Monomorphization | Function pointers (no trait bounds) | Auto-split |
| **Rust** | Monomorphization | Trait bounds (`T: Ord`) | Auto-split |
| **Java / Kotlin** | Type erasure (boxing) | Upper bounds | Auto-split |
| **C** | Macros / `void*` | Function pointers | N/A |

### Exercises
1. **Starter**: Define `struct StackSlot<T> { bool occupied; T value; }` and write `emptySlot<T>(T fallback)`.
2. **Intermediate**: Write `countWhere<T>([]T items, fn(T) => bool pred) => int` and test with `[]int` and `[]str`.
3. **Challenge**: Write `isLeft<L, R>` and `unwrapRightOr<L, R>` for `Either<L, R>`.

<details>
<summary>Hints (click to expand)</summary>

- Pass either a named function or a non-capturing lambda such as `(int x) => bool => x > 10`.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Action | Syntax |
| --- | --- |
| Generic fn | `fn f<T>(T x) => T => x;` |
| Explicit call | `f<int>(42)` |
| Generic data | `struct S<T> { T v; }` / `enum E<T> { A(T), B }` |
| Nested | `Option<Option<int>>` (`>>` splits automatically) |
| Key limits | `E0212`, `E0231`, `E0216`/`E0225` |
| Next | [Chapter 9: Structs, Raw Pointers, Alignment and @repr(C)](09-structs-pointers-and-layout.md) |

---

## Supplement: Generic `class Box<T>`, Inference & Recursion Limit `Deep Dive` { #supplement-notes }

- **Measured `Option<u8>` size**: `8` bytes (4B tag + 1B payload + 3B padding; **no niche optimization**). `Option<int>` is `16` bytes.
- **Generic `class Box<T>`**: generic classes (`class Box<T> { pub T value; ... }`) monomorphize identically to `Vec<T>`/`Rc<T>`, emitting distinct `VTable`/`TypeInfo` per concrete instantiation.
- **Inference & recursion**: `Either::Right("ok")` relies on the expected target type annotation. Unbounded recursive generic instantiations fail with `E0212`.
---

## `v0.6` Preview Addition: Contextual `where T: Bound` Constraints `Deep Dive` { #v06-preview-where }

> **Preview feature**: `where` is contextual (**still 43 reserved keywords**).

- Supports `Eq`, `Ord`, `Copy`, and declared `interface` bounds checked at monomorphization time; violations emit **`E0249`**.
- Zero runtime overhead and full backwards compatibility with unconstrained generic code.
