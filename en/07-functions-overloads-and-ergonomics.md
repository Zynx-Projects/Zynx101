# Chapter 7: Functions, Overloads, Variadics, Default/Named Args and Destructuring

[← Previous](06-option-result-and-try.md) | [Home](../README.en.md) | [Next →](08-generics-and-monomorphization.md)

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 6](06-option-result-and-try.md).
- **Goals**:
  1. Write functions using block bodies, single-expression `=> expr;`, and return-type inference.
  2. Use static overloading, trailing variadics `...T name`, and heterogeneous `...any`.
  3. Apply default arguments, **colon `:`** named call arguments, and tuple destructuring `val (a, b) = f();`.
  4. Pass and invoke bare function pointers `fn(T1, T2) => R`.

> **New terms in this chapter**: [Overload](glossary.md#overload)

---

## 2. Core Model: Zero-Cost Compile-Time Rewriting `Core` { #core-model }

```text
Source:
  scaleAdd(bonus: 1, base: 4)
        │  Sema reorders by parameter name + fills defaults
        ▼
Lowered AST (plain fixed-arity call):
  scaleAdd(4, 2, 1)
```

Defaults, named arguments, overload resolution, and destructuring all vanish during `sema`.

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: Single-Expression Functions, Inference, and Overloading

```zynx
import "std/console";

fn double(int x) => int => x * 2;
fn square(int x) => x * x;

fn add(int a, int b) => int => a + b;
fn add(int a, int b, int c) => int => a + b + c;
fn add(float a, float b) => float => a + b;

fn main() => int {
    printf("double={} square={}\n", double(5), square(5));
    printf("add2={} add3={} addf={}\n", add(1, 2), add(1, 2, 3), add(1.5, 2.5));
    return 0;
}
```

Expected output:

```text
double=10 square=25
add2=3 add3=6 addf=4
```

### Example 2: Default Parameters and Named Arguments (Colon `:`)

> Important: named arguments at call sites use a **colon `:`** (`scaleAdd(bonus: 1, base: 4)`), matching struct literals—not `=`.

```zynx
import "std/console";

fn scaleAdd(int base, int factor = 2, int bonus = 0) => int {
    return base * factor + bonus;
}

fn main() => int {
    printf("{}\n", scaleAdd(4));                      // 8
    printf("{}\n", scaleAdd(4, 3));                   // 12
    printf("{}\n", scaleAdd(bonus: 1, base: 4));      // 9
    printf("{}\n", scaleAdd(5, bonus: 3, factor: 4)); // 23
    return 0;
}
```

Expected output:

```text
8
12
9
23
```

### Example 3: Variadics `...T` and Tuple Destructuring

```zynx
import "std/console";

fn sumAll(int seed, ...int nums) => int {
    int total = seed;
    for (val x : nums) {
        total += x;
    }
    return total;
}

fn divMod(int a, int b) => (int, int) => (a / b, a % b);

fn main() => int {
    printf("sum0={} sum3={}\n", sumAll(10), sumAll(10, 1, 2, 3));

    val (q, r) = divMod(17, 5);
    printf("q={} r={}\n", q, r);

    int q2 = 0;
    int r2 = 0;
    q2, r2 = divMod(23, 4);
    printf("q2={} r2={}\n", q2, r2);
    return 0;
}
```

Expected output:

```text
sum0=10 sum3=16
q=3 r=2
q2=5 r2=3
```

### Example 4: Bare Function Pointers `fn(T) => R`

```zynx
import "std/console";

fn inc(int x) => int => x + 1;
fn triple(int x) => int => x * 3;

fn applyTwice(int x, fn(int) => int f) => int {
    return f(f(x));
}

fn main() => int {
    printf("inc2={} triple2={}\n", applyTwice(5, inc), applyTwice(2, triple));
    return 0;
}
```

Expected output:

```text
inc2=7 triple2=18
```

---

## 4. Under the Hood & Disambiguation `Deep Dive` { #under-the-hood }

- **Double arrow `=>`**: `fn pair() => (int, bool) => (1, true);` returns a tuple; `fn identity() => (int) => int { ... }` returns a function type. Prefer block bodies for complex signatures.
- **Recursive functions** must specify an explicit return type (`E0222` otherwise).
- **Variadics** cannot be combined with `@extern("c")` / `@export("c")` (`E0216` / `E0225`).
- **Destructuring** supports flat identifier lists only (no `_` placeholder or nesting).
- Capturing lambdas require `Fn(...) => R` (Chapter 11).
- **Overload × generic × variadic × default/named-arg resolution**:
  1. Named/default reordering runs first against **non-variadic, non-generic** candidates in registration order (first match wins; generic and variadic functions do not participate).
  2. Remaining candidates require exact types apart from `any` boxing (no implicit `int -> float`). See [Appendix D](appendix-d-internals-and-perf.md) for the scoring formula.
- **Evaluation & lifetime details**:
  - Avoid side-effect order assumptions across reordered named arguments; keep default expressions simple without referencing earlier parameters.
  - Variadic `...T xs` packs trailing args into a call-scoped slice `[]T` (no slice-splat syntax).
  - Tuples `(A, B)` work as return types, locals, and destructuring targets; prefer named `struct`s for long-lived aggregates.

---

## 5. Common Errors & Debugging `Core` { #common-errors }

```text
error[E0222]: recursive call to function while inferring its return type
```
- Add an explicit `=> int` (or appropriate return type) on recursive functions.

```text
error[E0206]: invalid call / argument count mismatch
```
- Check for using `=` instead of `:`, or placing positional arguments after named arguments.

---

## 6. Comparison & Exercises `Optional` { #comparison-and-exercises }

| Feature | Zynx `0.2.3` | Kotlin | C |
| --- | --- | --- | --- |
| Named args | `f(name: val)` | `f(name = val)` | None |
| Defaults | Yes (compile-time) | Yes | None |
| Overloading | Static | Static | Limited `_Generic` |
| Single-expr fn | `fn f(int x) => int => x;` | `fun f(x: Int) = x` | None |
| Variadics | `...T name` (slice) | `vararg x: T` | `<stdarg.h>` |

### Exercises
1. **Starter**: Write `formatTag(str name, str prefix = "[", str suffix = "]") => void` and call it overriding only `prefix`, then only `suffix`.
2. **Intermediate**: Overload `clamp` for both `int` and `float`.
3. **Challenge**: Write `minMax(...int xs) => (bool, int, int)` and destructure the result with `val (ok, lo, hi)`.

<details>
<summary>Hints (click to expand)</summary>

- Return `(false, 0, 0)` when `xs.len == 0`.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Action | Syntax |
| --- | --- |
| Single-expr fn | `fn sq(int x) => int => x * x;` |
| Default param | `fn f(int a, int b = 10) => int` |
| Named call | `f(b: 20, a: 1)` (colon `:`) |
| Variadic | `fn f(...int xs) => int` |
| Destructuring | `val (a, b) = makePair();` |
| Bare fn ptr | `fn(int) => int` (8B) |
| Next | [Chapter 8: Generics and Compile-Time Monomorphization](08-generics-and-monomorphization.md) |

---

[← Previous](06-option-result-and-try.md) | [Home](../README.en.md) | [Next: Generics and Compile-Time Monomorphization →](08-generics-and-monomorphization.md)
