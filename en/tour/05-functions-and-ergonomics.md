# 05 Functions, Overloads, Variadics, Defaults & Destructuring

> **In one sentence**: Master `fn` expression bodies, return inference, overload scoring, variadics, default/named args, and tuple destructuring. · **Time**: 10 min · **Prereq**: [04 Control Flow, Expression Blocks & goto](04-control-flow.md)

## 1. Run It First

```zynx
import "std/io/console";

fn double(int x) => x * 2;
fn add(int a, int b) => int => a + b;
fn add(float a, float b) => float => a + b;

fn greet(str name, str prefix = "Hi", str mark = "!") => void {
    printf("{prefix}, {name}{mark}\n");
}

fn divmod(int a, int b) => (int, int) => (a / b, a % b);

fn main() => int {
    val (q, r) = divmod(17, 5);
    greet("Zynx", mark: "?");
    printf("double={} add_i={} add_f={%.1} q={q} r={r}\n", double(4), add(2, 3), add(1.5, 2.0));
    return 0;
}
```

Expected output:

```text
Hi, Zynx?
double=8 add_i=5 add_f=3.5 q=3 r=2
```

**Try it**: pass `prefix: "Yo"` alongside `mark: "?"`, and receive another `divmod(20, 6)` call with mutable multi-assign `q2, r2 = divmod(20, 6);`.

## 2. Ergonomic Functions

### 2.1 `=>` Expression Bodies & Return Inference

Functions support block bodies `{ ... }` or single-expression bodies `=> expr;` (implicit return). Omitting the return type infers it from the body (`void` when nothing is returned).

```zynx
import "std/io/console";

fn square(int x) => x * x;
fn clamp_zero(int x) {
    if x < 0 { return 0; }
    return x;
}

fn main() => int {
    printf("sq={} clamp={}\n", square(5), clamp_zero(-3));
    return 0;
}
```

Expected output:

```text
sq=25 clamp=0
```

> When returning a function type, prefer a block body `{ return ...; }` to avoid ambiguous double arrows.

### 2.2 Same-Module Overloading, Scoring Formula & Variadics

Overload sets live within a single module. Candidates are ranked by **lowest score wins**:

```text
score = (has_variadic * 2 + any_box) * 10 + (if tp_len > 0 { 1 } else { 0 })
```

Order: exact non-generic (`0`) > exact generic (`1`) > `any`-boxed (`10`/`11`) > variadic (`20`/`21`/`30`/`31`).

```zynx
import "std/io/console";

fn sum_all(int base, ...int rest) => int {
    int acc = base;
    for val x : rest { acc += x; }
    return acc;
}

fn describe(int x) => str => "exact int";
fn describe(any x) => str => "boxed any";

fn main() => int {
    printf("sum={} | {} | {}\n", sum_all(10, 1, 2, 3), describe(7), describe("hi"));
    return 0;
}
```

Expected output:

```text
sum=16 | exact int | boxed any
```

### 2.3 Default / Named Args & Tuple Destructuring

Trailing parameters may declare defaults `= expr`. Call sites allow positional arguments followed by named arguments (`name: expr`). Generic and variadic functions do not participate in default/named reordering. Use `val (a, b) = expr;` for immutable destructuring or `a, b = expr;` for multi-assignment (no `_` wildcard).

```zynx
import "std/io/console";

fn box_vol(int w, int h = 2, int d = 3) => int => w * h * d;
fn pair(int x) => (int, int) => (x, x + 1);

fn main() => int {
    val v1 = box_vol(4);
    val v2 = box_vol(4, d: 10);
    val (lo, hi) = pair(9);
    printf("v1={v1} v2={v2} lo={lo} hi={hi}\n");
    return 0;
}
```

Expected output:

```text
v1=24 v2=80 lo=9 hi=10
```

## 3. Common Compiler Errors

### 3.1 Positional Argument After Named Argument (`E0206`)

```zynx
// expect-error: E0206
fn add3(int a, int b = 2, int c = 3) => int => a + b + c;

fn main() => int {
    return add3(a: 1, 4);
}
```

**Fix**: place all positional arguments before named arguments, e.g. `add3(1, c: 4)`.

### 3.2 No Matching Overload / Arity Mismatch (`E0206`)

```zynx
// expect-error: E0206
fn only_int(int x) => int => x;

fn main() => int {
    return only_int(1, 2);
}
```

**Fix**: match the parameter count and types. Ambiguous cross-module calls also report `E0206` (disambiguate with `alias::fn(...)`).

## 4. Deeper: Resolution Order & Comparison

<details>
<summary>Deeper: 3-step call resolution pipeline and C / Rust / Go comparison</summary>

```text
Call f(args...)
  ├─ 1. Named or defaulted call: scan non-generic, non-variadic candidates & reorder
  ├─ 2. Filter explicit <T...> arity and variadic minimum (args >= params - 1)
  └─ 3. Score with (has_variadic*2 + any_box)*10 + is_generic
        ├─ Unique minimum → select (then monomorphize if generic)
        └─ 0 matches or tie → emit E0206
```

| Feature | Zynx | C | Rust | Go |
| --- | --- | --- | --- | --- |
| Overloading | Within a module | `_Generic` only | Via traits | No |
| Default / named args | Yes | No | No | No |
| Variadics | Typed `...T` slice | `va_list` | Macros | `...T` slice |
| Multi-return | Tuple + `val (a, b) =` | Struct | Tuple + `let (a, b) =` | Native multi-return |

</details>

## 5. Exercises

1. **Basic**: Write `scale(int x, int factor = 10) => int` as a single-expression function and call it with 1 and 2 arguments.
   <details><summary>Hint</summary>`fn scale(int x, int factor = 10) => int => x * factor;`.</details>
2. **Intermediate**: Implement variadic `max_all(int first, ...int rest) => int`.
   <details><summary>Hint</summary>Initialize `int m = first;` and update while looping `for val x : rest`.</details>
3. **Debug**: Overload `fn f(int x)` and `fn f(int x, int y = 0)` and test calling `f(1)`.
   <details><summary>Hint</summary>The exact 1-arg overload wins without needing default insertion.</details>

## 6. Cheat Sheet & Next Step

| Form | Meaning |
| --- | --- |
| `fn f(int x) => x * 2;` | Inferred return + expression body |
| `fn f(int head, ...int rest) => int` | Typed trailing variadic (`[]int` inside) |
| `fn g(int a, int b = 2)` + `g(1, b: 5)` | Default + named arguments |
| `val (a, b) = pair();` | Immutable tuple destructuring |

- Next step → [06 Structs & `this` Extension Functions](06-structs-and-methods.md)
