# 01 Console I/O & Unified printf

> **In one sentence**: Master `std/io/console` stdout/stderr output, unified `printf` formatting, and EOF-aware line input. · **Time**: 8 min · **Prereq**: [02 Hello World & Execution Model](../get-started/02-hello-world.md)

## 1. Run It First

```zynx
import "std/io/console";

fn main() => int {
    val name = "Zynx";
    val ver = 6;
    val pi = 3.14159;

    println("hello from console");
    printf("lang = {name}, minor = {ver}, pi = {pi%.2}\n");
    printf("hex = %#x, pad = %04d, literal = {{ok}} 100%%\n", 255, 7);
    eprintln("warn: sample message on stderr");
    return 0;
}
```

Expected output (`stdout`):

```text
hello from console
lang = Zynx, minor = 6, pi = 3.14
hex = 0xff, pad = 0007, literal = {ok} 100%
```

Expected output (`stderr`):

```text
warn: sample message on stderr
```

**Try it**: change `{pi%.2}` to `{pi%.4}` and `%#x` to `%X`, then re-run to observe precision and hexadecimal case changes.

## 2. Core APIs & Unified `printf` Rules

### 2.1 `print` / `println` / `eprint` / `eprintln`

Zynx has no built-in I/O keywords; import `std/io/console` when needed. Native backends write directly to OS streams without buffering (`flush_stdout()` / `flush_stderr()` are compatibility no-ops).

```zynx
import "std/io/console";

fn main() => int {
    print("A");
    print("B");
    println("C");
    eprint("err:");
    eprintln("done");
    return 0;
}
```

Expected output (`stdout`):

```text
ABC
```

### 2.2 Six `printf` Placeholders & Escapes

`std/io/console` exposes `printf(any v)` (prints a single value or raw runtime `str`) and `printf(str fmt, ...any args)`. Whenever the format string contains `{`, `}`, or `%`, sema validates it uniformly:

| Syntax | Meaning | Example Output |
| --- | --- | --- |
| `{name}` | Named variable interpolation (resolved at compile time) | `x = 42` |
| `{}` | Positional placeholder consuming trailing args in order | `sum = 7` |
| `{%spec}` / `{name%spec}` | Placeholder with C specifier; omitted verb like `{%.2}` means `%.2f` | `3.14` |
| `%spec` | Bare C specifier (`d`/`i`/`u`/`x`/`X`/`o`/`f`/`F`/`g`/`G`/`s`/`c`/`p`/`b`) | `0xff` |
| `{{` / `}}` | Escaped literal `{` / `}` | `{ok}` |
| `%%` | Escaped literal `%` | `100%` |

```zynx
import "std/io/console";

fn main() => int {
    val count = 12;
    val ratio = 0.875;
    printf("count = {count}, ratio = {%.2}\n", ratio);
    printf("bool = %b, char = %c, oct = %#o\n", true, 65, 16);
    printf(count);
    println("");
    return 0;
}
```

Expected output:

```text
count = 12, ratio = 0.88
bool = true, char = A, oct = 020
12
```

> Tip: mixing `{name}` and `{}` **without** `%` emits warning `W0201` (prefer `{name}`); mixing them alongside `%` specifiers does not trigger the warning.

### 2.3 Line Input `read_line_checked` & Ownership

`read_line_checked() => (bool, str)` distinguishes **immediate EOF** `(false, "")` from a **blank line** `(true, "")`. On success (`ok == true`), the returned `str` is heap-owned and must be freed with `str_free(line)` (same for `read_line()` and `input()`). Do not call `str_free` when `ok == false`.

```zynx
import "std/io/console";
import "std/core/mem";

fn main() => int {
    val (ok, line) = read_line_checked();
    if !ok {
        eprintln("EOF");
        return 0;
    }
    println(line);
    str_free(line);
    return 0;
}
```

> Piping `hi\n` prints `hi`; closing `stdin` immediately prints `EOF` to `stderr`.

## 3. Common Compiler Errors & Warnings

### 3.1 Non-Constant Format String in Multi-Arg `printf` (`E0202`)

```zynx
// expect-error: E0202
import "std/io/console";

fn main() => int {
    str fmt = "v = {}\n";
    printf(fmt, 42);
    return 0;
}
```

**Fix**: multi-arg `printf(fmt, ...)` requires a string literal or `val str` constant. To print a runtime string verbatim, call single-arg `printf(s)` or `println(s)`.

### 3.2 Placeholder / Argument Count Mismatch (`E0206`)

```zynx
// expect-error: E0206
import "std/io/console";

fn main() => int {
    printf("a = {}, b = {}\n", 1);
    return 0;
}
```

**Fix**: supply all positional arguments (`printf("a = {}, b = {}\n", 1, 2);`), or switch to `{a}` / `{b}` interpolation.

### 3.3 Mixing `{name}` and `{}` Emits `W0201` (Exit Code Remains `0`)

```zynx
import "std/io/console";

fn main() => int {
    val user = "alice";
    printf("user={user}, score={}\n", 95);
    return 0;
}
```

The compiler emits `warning[W0201]: mixing {name} and {} without % format specifiers is discouraged; prefer {name}`, yet compiles and prints `user=alice, score=95`.

## 4. Deeper Dive & Language Comparison

<details>
<summary>Deeper: Compile-time <code>printf</code> lowering and C / Rust / Go comparison</summary>

```text
Source: printf("lang={name}, v={}\n", 6)
   │
   ▼  Sema (PrintfPlan)
Validates placeholders & arg count (E0202 / E0206 / W0201)
   │
   ▼  Codegen
Expands {name}, boxes values into 24B `any`, calls std/io/console::printf(str, ...any)
```

| Feature | Zynx (`std/io/console`) | C (`stdio.h`) | Rust (`std`) | Go (`fmt`) |
| --- | --- | --- | --- | --- |
| Mechanism | Library fn + sema check | Library fn (optional checks) | Macro (`println!`) | Runtime reflection |
| Named interpolation | `{name}` built in | No | `{name}` supported | No |
| C specifiers | `%d`/`%.2f`, `{%.2}` | `%d`/`%.2f` | Uses `{:.2}` | `%d`/`%.2f` |
| Arity mismatch | Compile error `E0206` | Runtime UB | Compile error | Runtime `%!d(MISSING)` |

</details>

## 5. Exercises

1. **Basic**: Print an item name, unit price (2 decimals), quantity, and total using `{name}` and `{%.2}`.
   <details><summary>Hint</summary>Define `val price = 19.5;` and `val qty = 3;`, compute `val total = price * (qty as float);`, then format with `{total%.2}`.</details>
2. **Intermediate**: Loop with `read_line_checked()` until EOF, prefixing each line with its line number (remember `str_free(line)`).
   <details><summary>Hint</summary>`loop { val (ok, line) = read_line_checked(); if !ok { break; } ... str_free(line); }`.</details>
3. **Debug**: Try `printf("x = {x\n");` and `printf("val = %d\n", 1, 2);` and verify which emits `E0202` vs `E0206`.
   <details><summary>Hint</summary>Unclosed `{` emits `E0202`; extra positional argument emits `E0206`.</details>

## 6. Cheat Sheet & Next Step

| Form | Purpose |
| --- | --- |
| `println(s)` / `eprintln(s)` | Print line to `stdout` / `stderr` |
| `printf("{name}, {x%.2}\n")` | Named interpolation + precision |
| `printf("%#x %04d {{}} %%\n", n, m)` | C-style specifiers and escapes |
| `val (ok, line) = read_line_checked();` | EOF-safe line read; call `str_free(line)` when `ok` |

- Next step → [02 Variables, Primitives & Literals](02-variables-and-primitives.md)
