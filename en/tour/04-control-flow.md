# 04 Control Flow, Expression Blocks & goto

> **In one sentence**: Master `if`/`else` expressions, all four loop forms, expression blocks, and checked `goto` (`E0214`/`E0218`). · **Time**: 8 min · **Prereq**: [03 Fixed-Width Types, Casts & Precedence](03-fixed-width-and-casts.md)

## 1. Run It First

```zynx
import "std/io/console";

fn main() => int {
    val score = 88;
    str grade = if score >= 90 { "A" } else if score >= 80 { "B" } else { "C" };

    int sum = 0;
    for int i = 1; i <= 5; i += 1 {
        if i == 3 {
            continue;
        }
        sum += i;
    }

    val bonus = {
        val base = sum * 2;
        base + 1
    };
    printf("grade={grade} sum={sum} bonus={bonus}\n");
    return 0;
}
```

Expected output:

```text
grade=B sum=12 bonus=25
```

**Try it**: change `continue;` at `i == 3` to `break;` and re-run to compare `sum` and `bonus`.

## 2. Branches, Loops & `goto`

### 2.1 `if` / `else` Expressions & Block Values

Conditions need no parentheses. When `else` is present and branches share a type, `if` evaluates to a value. A block's trailing expression **without** a semicolon becomes the block's value (with a semicolon, it yields `void`).

```zynx
import "std/io/console";

fn main() => int {
    val n = -7;
    val abs_n = if n < 0 { -n } else { n };
    val tag = {
        val doubled = abs_n * 2;
        if doubled > 10 { "big" } else { "small" }
    };
    printf("abs={abs_n} tag={tag}\n");
    return 0;
}
```

Expected output:

```text
abs=7 tag=big
```

### 2.2 `loop`, `while`, C-Style `for` & Range `for`

Zynx's range `for` (`for x : expr`) iterates over slices `[]T` or `str` (yielding `u8` bytes). For integer ranges, use C-style `for` or `while`.

```zynx
import "std/io/console";

fn main() => int {
    int k = 0;
    loop {
        k += 1;
        if k == 3 { break; }
    }

    int total = 0;
    []int nums = [10, 20, 30];
    for val x : nums {
        total += x;
    }

    int ascii_sum = 0;
    for u8 ch : "AB" {
        ascii_sum += ch as int;
    }

    int w = 0;
    while w < 2 { w += 1; }
    printf("k={k} total={total} ascii_sum={ascii_sum} w={w}\n");
    return 0;
}
```

Expected output:

```text
k=3 total=60 ascii_sum=131 w=2
```

### 2.3 Checked `goto` (Runs Exiting `defer`s in LIFO Order)

`goto` works well for breaking out of nested loops or centralized cleanup, while forbidding jumps into nested scopes or across `defer` registrations.

```zynx
import "std/io/console";

fn main() => int {
    int found = -1;
    for int r = 0; r < 3; r += 1 {
        for int c = 0; c < 3; c += 1 {
            if r * 3 + c == 5 {
                found = r * 10 + c;
                goto done;
            }
        }
    }
done:
    printf("found={found}\n");
    return 0;
}
```

Expected output:

```text
found=12
```

## 3. Common Compiler Errors

### 3.1 `break` / `continue` Outside Loops or Invalid `goto` (`E0214`)

```zynx
// expect-error: E0214
fn main() => int {
    break;
    return 0;
}
```

Undeclared labels or jumping into a nested block also trigger `E0214`. **Fix**: only use `break` / `continue` inside `loop` / `while` / `for`, and target a label in the same or an enclosing scope.

### 3.2 `goto` Crossing a `defer` Registration (`E0218`)

```zynx
// expect-error: E0218
import "std/io/console";

fn main() => int {
    goto skip;
    defer println("cleanup");
skip:
    println("end");
    return 0;
}
```

**Fix**: register `defer` before the `goto`, or replace the jump with `if` / early `return`.

## 4. Deeper: Ambiguity & Language Comparison

<details>
<summary>Deeper: Condition block ambiguity and C / Rust / Go comparison</summary>

- In `if`, `while`, `for`, and `match` headers, bare `Name {` starts the body block. Wrap struct literals in parentheses: `if (Node { value: 1, next: null }.value == 1) { ... }`.
- Assignment (`=`, `+=`, etc.) is a statement, not an expression, so `a = b = c;` is invalid.

| Feature | Zynx | C | Rust | Go |
| --- | --- | --- | --- | --- |
| `if` expression | Yes (with `else`) | Ternary `?:` | Yes | No |
| Infinite loop | `loop { ... }` | `for(;;)` / `while(1)` | `loop { ... }` | `for { ... }` |
| Range loop | `for x : slice` / `str` | None | `for x in iter` | `for _, x := range s` |
| `goto` | Yes; no crossing `defer` (`E0218`) | Yes | None | Yes; no skipping decls |

</details>

## 5. Exercises

1. **Basic**: Sum all even numbers from `1` to `10` using C-style `for` (expect `30`).
   <details><summary>Hint</summary>Use `if i % 2 != 0 { continue; }` or step `i += 2`.</details>
2. **Intermediate**: Implement `sign(x)` returning `-1`, `0`, or `1` as an `if` expression inside a block expression.
   <details><summary>Hint</summary>`if x < 0 { -1 } else if x > 0 { 1 } else { 0 }`.</details>
3. **Debug**: Move a `goto` label inside an inner block and verify `E0214`.
   <details><summary>Hint</summary>The compiler reports `cannot goto into nested scope`.</details>

## 6. Cheat Sheet & Next Step

| Form | Meaning |
| --- | --- |
| `val x = if cond { a } else { b };` | Conditional expression |
| `loop { ... break; }` | Infinite loop |
| `for int i = 0; i < n; i += 1 { ... }` | C-style counted loop |
| `for val x : slice { ... }` / `for u8 b : s { ... }` | Iterate slice or `str` bytes |
| `goto label;` | Checks scope (`E0214`) and `defer` crossings (`E0218`) |

- Next step → [05 Functions, Overloads, Variadics, Defaults & Destructuring](05-functions-and-ergonomics.md)
