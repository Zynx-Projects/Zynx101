# Chapter 4: Control Flow, Expression Blocks and `goto` Rules

[← Previous](03-fixed-width-and-casts.md) | [Home](../README.en.md) | [Next →](05-enums-match-and-any.md)

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: [Chapter 2](02-values-types-and-expressions.md), [Chapter 3](03-fixed-width-and-casts.md).
- **Goals**:
  1. Write expression-oriented `if`/`else` and `{ ... tail }` blocks without unnecessary temporaries.
  2. Master all four loops: `loop`, `while`, C-style `for`, and range `for`.
  3. Understand `break`, `continue`, and valid intra-function `goto`/label rules (`E0214`, `E0218`).
  4. Know which `while` loops trigger `0.2.3` x86-64 register promotion automatically.

---

## 2. Core Model: Statements vs Expressions `Core` { #core-model }

Zynx has **no ternary operator `?:`**. Instead, `if`, `match`, and `{ ... }` blocks are themselves expressions:

```mermaid
flowchart TD
    Block["{ stmt1; stmt2; tail_expr }"] --> Tail{"Omits trailing semicolon?"}
    Tail -- "Yes" --> Val["Block type = type of tail_expr"]
    Tail -- "No" --> Void["Block type = void"]
```

- An `if` without `else` has type `void` (statement position only).
- When `else` is present, both branches must produce compatible types (`E0202`).
- Standalone `if`/`match` statements may omit the trailing `;`; inside `val x = if ...;`, the outer `;` is still required.

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Example 1: Expression Blocks and `if`/`else if`/`else`

```zynx
import "std/console";

fn gradeOf(int score) => str {
    return if score >= 90 {
        "A"
    } else if score >= 80 {
        "B"
    } else if score >= 60 {
        "C"
    } else {
        "F"
    };
}

fn main() => int {
    int base = 40;
    val adjusted = {
        int bonus = base / 4;
        base + bonus   // no semicolon -> block value
    };
    printf("adjusted={} grade={}\n", adjusted, gradeOf(adjusted + 35));
    return 0;
}
```

Expected output:

```text
adjusted=50 grade=B
```

### Example 2: All Four Loop Forms

```zynx
import "std/console";

fn main() => int {
    // 1. while loop (simple scalar loops hit x64 register promotion automatically)
    int sum = 0;
    int i = 1;
    while i <= 10 {
        sum += i;
        i += 1;
    }

    // 2. C-style for + continue / break
    int oddSum = 0;
    for int k = 0; k < 20; k += 1 {
        if (k & 1) == 0 {
            continue;
        }
        if k > 11 {
            break;
        }
        oddSum += k;
    }

    // 3. infinite loop
    int n = 1;
    loop {
        n *= 2;
        if n >= 16 {
            break;
        }
    }

    // 4. range-for over UTF-8 bytes of str (also works over []T slices)
    str word = "ABC";
    int byteTotal = 0;
    for val u8 ch : word {
        byteTotal += ch as int;
    }

    printf("sum={} oddSum={} n={} byteTotal={}\n", sum, oddSum, n, byteTotal);
    return 0;
}
```

Expected output:

```text
sum=55 oddSum=36 n=16 byteTotal=198
```

### Example 3: Intra-Function `goto` and Labels

```zynx
import "std/console";

fn findFirstProduct(int target) => int {
    int found = -1;
    int r = 1;
    while r <= 10 {
        int c = 1;
        while c <= 10 {
            if r * c == target {
                found = r * 100 + c;
                goto done;
            }
            c += 1;
        }
        r += 1;
    }
    done:
    return found;
}

fn main() => int {
    printf("found={}\n", findFirstProduct(42));
    return 0;
}
```

Expected output:

```text
found=607
```

---

## 4. Under the Hood `Deep Dive` { #under-the-hood }

- **Valid `goto` rules**:
  - Forward or backward jumps **within the same function** only.
  - Jumping into a nested block/loop or to an undefined label triggers **`E0214`**.
  - Crossing a `defer` registration point triggers **`E0218`**.
  - Jumping **out** of a block containing `defer` runs the exited block's `defer`s in LIFO order.
- **Loop performance (`0.2.3` x86-64)**: Call-free, branch-free innermost scalar `while` loops (when not compiling with `-g`) automatically trigger mini-LSRA register promotion, cutting an `N=512` x64 empty counter loop from `3,900 ms` to `16 ms` (~`29 ns/it` to `0.12 ns/it`, x64-only without `-g`; see [Appendix D](appendix-d-internals-and-perf.md) for measurement conditions).
- **Range `for` `continue`**: Jumps cleanly to the step clause or iterator increment.

---

## 5. Common Errors & Debugging `Core` { #common-errors }

```text
error[E0214]: 'break' outside of loop
```
- `break` and `continue` are valid only inside `loop` / `while` / `for`.

```text
error[E0202]: incompatible branch types in if expression
```
- Usually caused by accidentally leaving a trailing semicolon in one branch (making it `void`).

```text
error[E0218]: goto crosses defer registration
```
- Move `defer` past the target or replace with `Result` + `try`.

---

## 6. Tiered Exercises `Optional` { #exercises }

1. **Starter**: Write `sign(int x) => int` using an expression `if`/`else if`/`else` with no `return`.
2. **Intermediate**: Print row 7 of a multiplication table with C-style `for`, then rewrite with `loop` + `break`.
3. **Challenge**: Use 3 nested `while` loops to find the first Pythagorean triple `a^2 + b^2 == c^2` and exit via `goto`.

<details>
<summary>Hints (click to expand)</summary>

- `fn sign(int x) => int => if x < 0 { -1 } else if x > 0 { 1 } else { 0 };`.
- Place `found:` after the outermost `while` loop so no `defer` is crossed.

</details>

---

## 7. Cheat Sheet `Core` { #cheat-sheet }

| Syntax | Behavior |
| --- | --- |
| `{ ... expr }` | Expression block; trailing expr without `;` is the value |
| `if cond { a } else { b }` | Replaces ternary `?:` |
| `loop` / `while` / `for` | Parentheses optional; `for` supports C-style and range |
| `label:` / `goto label;` | Same function; no jumping into blocks (`E0214`) or across `defer` (`E0218`) |
| Next | [Chapter 5: Enums, Exhaustive match and Boxed any](05-enums-match-and-any.md) |

---

[← Previous](03-fixed-width-and-casts.md) | [Home](../README.en.md) | [Next: Enums, Exhaustive match and Boxed any →](05-enums-match-and-any.md)

## Additional Boundaries `Deep Dive` { #supplement-notes }

- **`loop`/`while` are statements** (not expressions); `break;` does **not** carry a value.
- **Range-`for` element semantics**: `for x : slice` copies each element by value; use `for *T p : slice` or indexing `slice[i]` to mutate elements in place.
- **`E0214` covers two cases**: `break`/`continue` outside loops and invalid `goto` targets (undefined or jumping into a nested block).
