# Chapter 1: First Program and Execution Model

[← Ch 0: Quick Start](00-quick-start.md) | [Home](../README.en.md) | [Next →](02-values-types-and-expressions.md)

> **Reading guide**: Sections are tagged `Core` (must read first), `Deep Dive` (compiler internals & boundaries), or `Optional` (comparisons & extra exercises). Need a shorter start? Try the [8-lesson Fast Track](../README.en.md#fast-track).

## 1. Learning Objectives and Prerequisites `Core` { #goals }

- **Prerequisites**: Ability to open a terminal and edit UTF-8 text files; no prior C, assembly, or compiler background required.
- **Goals**:
  1. Understand `.zx`, `.zm`, and `.zp` file roles and Zynx's zero-external-toolchain compilation model.
  2. Write and run a minimal program and learn all three valid `main` signatures.
  3. Master the four output helpers (`println`, `print`, `eprintln`, `eprint`) and the three forms of `printf`.
  4. Read your first compiler diagnostic and distinguish exit codes `0`, `1`, `2`, `3`, and `101`.

> **New terms in this chapter**: [Compiler](glossary.md#compiler) · [Native binary](glossary.md#native-binary) · [`std/`](glossary.md#std-dir) · [Exit code](glossary.md#exit-code) · [UTF-8 BOM](glossary.md#bom)

---

## 2. Core Model: From Source Directly to Native Machine Code `Deep Dive` { #core-model }

Many languages hide a multi-tool pipeline underneath (`cc → as → ld` in C, or a VM in Java/Python). Zynx `0.2.3` translates `.zx` source directly into native machine code and emits the executable headers itself:

```mermaid
flowchart LR
    Src["hello.zx (UTF-8)"] --> Lex["Lex & Parse"]
    Std["std/ pure-Zynx stdlib"] --> Sema["Sema & Monomorphization"]
    Lex --> Sema
    Sema --> Gen["Native Code (x86-64 / ARM64)"]
    Gen --> Bin["PE32+ (.exe) / Static ELF64 / Mach-O"]
```

- **Windows x64**: Emits PE32+ `.exe` importing only `kernel32.dll`.
- **Linux x64**: Emits a static ELF64 binary invoking kernel syscalls directly (no `glibc`, no dynamic linker).
- **macOS ARM64**: Emits 16 KiB page-aligned Mach-O with deterministic SHA-256 ad-hoc signing linked only to `/usr/lib/libSystem.B.dylib`.

| Extension | Role | Typical Names |
| --- | --- | --- |
| `.zx` | Zynx source code | `hello.zx`, `main.zx` |
| `.zm` | Module or project manifest | `zynx.zm`, `mod.zm`, `std.zm` |
| `.zp` | Native package (`ZPX1` format) | `utils.zp` |

> The CLI requires source arguments to end explicitly with `.zx` or `.zm`; anything else is parsed as a subcommand and exits with code `2` if unknown.

---

## 3. Progressive Hands-On `Core` { #hands-on }

### Step 1: Minimal Hello World

Create `hello.zx`:

```zynx
import "std/console";

fn main() => int {
    println("Hello, Zynx!");
    return 0;
}
```

Run and build:

```text
zynxc run hello.zx
zynxc build hello.zx -o hello
```

`zynxc run` writes a temporary executable in the current directory, runs it, and deletes it (**host target only, and it does not forward program arguments**; build first whenever you need `argv`).

### Step 2: Unified `printf` Formatting Rules

`std/console` provides pure-Zynx `printf`: every format string (literal or constant `val str`) goes through **one compile-time parser and validator**, supporting `{name}` interpolation, `{}` positional placeholders, C `%` format specifiers (`%d`, `%08x`, `%.2f`, `%s`, `%p`, etc.), and `{{`/`}}`/`%%` escapes.

```zynx
import "std/console";

fn main() => int {
    str name = "Ada";
    int score = 95;
    float ratio = 3.14159;

    // Form 1: print a single value directly (non-const runtime `str` prints literally)
    printf(score);
    println("");

    // Form 2: named interpolation (works for literals and constant `val str`)
    val str tmpl = "Hello, {name}! score = {score}\n";
    printf(tmpl);

    // Form 3: positional placeholders + C `%` specs + combined template
    // (explicit argument count must equal the total positional slots, or E0206 fires)
    printf("{name}{{key}}: {} -> {%.2} (%.2f%%)\n", score, ratio, 98.5);

    eprintln("diagnostic message goes to stderr");
    return 0;
}
```

Expected output (stdout + stderr):

```text
95
Hello, Ada! score = 95
Ada{key}: 95 -> 3.14 (98.50%)
[stderr] diagnostic message goes to stderr
```

> Key details:
> - Multi-argument `printf(fmt, ...)` requires a **compile-time constant** format string (literal or constant `val str`; otherwise `E0202`). Print dynamic strings with `print(s)`, `println(s)`, or `printf("{}", s)`.
> - `{name}`, `{{}}`, `{}`, `{%.2}`, and bare `%spec` may appear together, provided explicit arguments **exactly match** positional slots (fewer or extra args trigger `E0206`, e.g., `printf("hi {name}", x)` fails). Mixing `{name}` and `{}` **without** `%` specifiers emits warning `W0201` (prefer `{name}`).
> - Inside braces, `{%.2}` / `{ratio%.2}` without a conversion letter defaults to `%.2f` (rounded fixed precision).

### Step 3: Three Valid `main` Signatures

An executable must define a unique `main` returning one of:
1. `fn main() => int`: exit code returned directly (`0` means success).
2. `fn main() => void`: exits with `0` automatically.
3. `fn main() => Result<int, E>`: `Ok(code)` exits with `code`; `Err(e)` prints the error summary to `stderr` and exits with `1` (Chapter 6).

> **Tip**: Haven't installed `zynxc` yet? Start with [Chapter 0 (3-Minute Quick Start)](00-quick-start.md) or [Installing Zynx](../README.en.md#install). `zynxc run` writes `_zynxc_run_tmp[.exe]` in the current directory; in read-only or concurrent directories, use `build -o <path>`.

```zynx
import "std/console";

fn main() => void {
    println("void main exits with 0 automatically");
}
```

Expected output:

```text
void main exits with 0 automatically
```

---

## 4. Under the Hood `Deep Dive` { #under-the-hood }

1. **Why must you `import "std/console";` for `println`?**  
   The compiler core has **no built-in I/O keywords**. Console output ultimately calls `print`/`eprint`/`read_byte` among roughly 40 `@extern("native")` primitives; `println`, `printf`, and `input` live in pure-Zynx `std/console.zx`.
2. **UTF-8 BOM**: The CLI strips UTF-8 BOM (`EF BB BF`) when reading the entry file, though the library-level lexer does not; prefer BOM-less UTF-8.
3. **Exit codes**:

    - `0`: success.
    - `1`: compiler diagnostic error or explicit failure (`std/os::panic`).
    - `2`: CLI usage error or unsupported host/target pair.
    - `3`: input read or output write failure.
    - `101`: runtime safety trap (bounds error, divide-by-zero, `INT_MIN / -1`, failed `!!`).

---

## 5. Common Errors & Debugging `Core` { #common-errors }

```text
error[E0200]: undeclared identifier 'println'
  --> hello.zx:2:5
```
- **Cause**: Missing `import "std/console";` (also required for `printf`).

```text
error[E0220]: missing entry function 'main'
```
- **Cause**: Executable builds require `fn main` (library builds using `--lib=*` or `--emit=obj` do not).

```text
error: unknown command 'hello'
```
- **Cause**: Omitted the `.zx` suffix in `zynxc run hello`.

```text
'zynxc' is not recognized as an internal or external command  (Windows)
bash: zynxc: command not found                                (Linux / macOS)
```
- **Cause**: The directory containing `zynxc` is not in `PATH` (or the terminal was not reopened after editing `PATH`).
- **Fix**: Add it to `PATH` and reopen your terminal, or invoke it with its full path (e.g. `./zynxc run hello.zx`).

```text
error[E0107]: module 'std/console' not found
```
- **Cause**: `zynxc` was moved without keeping `std/` beside it.
- **Fix**: Keep `std/` next to `zynxc`, or pass `--std-dir <path>` / set `ZYNX_STD_DIR`.

---

## 6. Comparison & Design Trade-offs `Optional` { #comparison }

| Aspect | Zynx | C | Python |
| --- | --- | --- | --- |
| Default artifact | Single native binary (no external linker) | Requires `cc`/`ld` + libc | Interpreter runtime |
| Console I/O | External pure-source `std/console` | `libc` `<stdio.h>` | Built-in `print` |
| Entry return | `int` / `void` / `Result<int, E>` | `int` | Top-level script |
| Strings | UTF-8 `{ptr, len}` | NUL-terminated `char*` | Immutable objects |

---

## 7. Best Practices & Pitfalls `Optional` { #best-practices }

- Write normal output with `printf` / `println` and errors with `eprintln` (stderr).
- Do not pass program arguments to `zynxc run`; build first and execute the binary directly.
- When multiple compiler errors appear, fix the **first** one and rebuild.

---

## 8. Tiered Exercises `Optional` { #exercises }

1. **Starter**: Create `intro.zx` using `println` and all three `printf` forms, printing literal `{demo}`.
2. **Intermediate**: Return `42` from `main` and inspect the exit code (`$LASTEXITCODE` on Windows, `echo $?` on POSIX).
3. **Challenge**: Delete a semicolon or `import "std/console";`, record the first error code and `line:col`, then fix it.

<details>
<summary>Hints (click to expand)</summary>

- Print literal `{demo}` as `{{demo}}` so interpolation does not look up a variable named `demo` (`E0200`).
- `zynxc run intro.zx` forwards exit code `42`.

</details>

---

## 9. Cheat Sheet `Core` { #cheat-sheet }

| Item | Usage |
| --- | --- |
| Run | `zynxc run app.zx` (host only, no user `argv`) |
| Build | `zynxc build app.zx -o app` (`--target windows-x64\|linux-x64\|macos-arm64`) |
| Console import | `import "std/console";` |
| Output APIs | `print` / `println` / `eprint` / `eprintln` / `printf` |
| Next | [Appendix A: Grammar & CLI](appendix-a-grammar-and-cli.md) · [Chapter 2](02-values-types-and-expressions.md) |

---

[Home](../README.en.md) | [Next: Values, Primitive Types, Literals and Expressions →](02-values-types-and-expressions.md)
