# 02 Hello World & Execution Model

> **In one sentence**: Compile and run your first native binary in 3 minutes, and learn what `.zx`, `.zm`, `.zp`, and exit codes mean. · **Time**: 5 min · **Prereq**: [01 Install](01-install.md)

## 1. Your First Program (Run It Right Now)

Create a UTF-8 file named `hello.zx`:

```zynx
// Import console I/O from the external pure-Zynx stdlib (no built-in I/O keywords)
import "std/io/console";

fn main() => int {
    println("Hello, Zynx!");
    return 0; // Returned directly as the process exit code
}
```

> **Tip (Run in browser)**: Every browser-runnable code block in this book shows compact icon buttons beside the top-right copy button: `▶` compiles and runs it inline with output in a separate card below (`■` stops, `×` hides output), and `↗` opens the snippet in the [Online Playground](../../playground/index.html). `zynxc.wasm` is loaded lazily and cached on first click (download time does not count toward the 10-second compile/run timeout).

Run it from the same directory:

```text
zynxc run hello.zx
```

Expected output:

```text
Hello, Zynx!
```

**Try it**: replace `"Hello, Zynx!"` with your own name and re-run `zynxc run hello.zx`. Then delete line 2 (`import "std/io/console";`) and watch `zynxc` report `error[E0200]`.

## 2. Building, Cross-Compiling, and `main` Signatures

### 2.1 `run` vs `build`

```text
# Compile and run on the host only (does not forward program argv)
zynxc run hello.zx

# Build a standalone binary (supports argv and zero-SDK cross-compilation)
zynxc build hello.zx -o hello
zynxc build --target linux-x64 hello.zx -o hello_linux
zynxc build --target macos-arm64 hello.zx -o hello_macos
zynxc build --target windows-x64 hello.zx -o hello_win.exe
```

> Source arguments **must** carry `.zx` or `.zm`. Passing `zynxc run hello` fails with `error: unknown command 'hello'` (exit code `2`).

### 2.2 Three Valid `main` Return Types

1. `fn main() => int` — returns the process exit code directly.
2. `fn main() => void` — exits with `0` automatically.
3. `fn main() => Result<int, E>` — `Ok(code)` exits with `code`; `Err(e)` prints an error summary to `stderr` and exits with `1` (see [09 `Option`/`Result` & `try`](../tour/09-option-result-and-try.md)).

```zynx
import "std/io/console";

fn main() => void {
    println("void main exits with 0 automatically");
}
```

Expected output:

```text
void main exits with 0 automatically
```

## 3. What the Compiler Catches

```zynx
// expect-error: E0200
fn main() => int {
    println("forgot import");
    return 0;
}
```

Typical output:

```text
error[E0200]: undefined function 'println'
```

**Fix**: add `import "std/io/console";` at the top.

```zynx
// expect-error: E0220
import "std/io/console";

fn hello() => void {
    println("no main!");
}
```

Executable builds without `fn main` fail with `E0220` (library modes `--lib=static`, `--lib=dynamic`, and `--emit=obj` do not require `main`).

## 4. File Extensions & Exit Codes

| Extension | Role | Examples |
| --- | --- | --- |
| `.zx` | Zynx source code | `hello.zx`, `src/lib.zx` |
| `.zm` | Module or project manifest (directive or TOML syntax) | `zynx.zm`, `manifest.zm`, `mod.zm`, `std.zm` |
| `.zp` | Offline deterministic library package (`ZPX1` + `ZXA1`) | `zx-example-0.1.0.zp` |

| Exit Code | Meaning |
| --- | --- |
| `0` | Success |
| `1` | Compiler diagnostic error, or program `panic` |
| `2` | CLI usage error or unsupported host/target pair |
| `3` | Input read or output write failure (`error: failed to write <kind> '<path>'`) |
| `101` | Runtime safety trap (bounds, div-by-zero, `INT_MIN / -1`, null `!!`) |

<details>
<summary>Deeper: How Zynx emits native binaries with zero <code>cc</code> / <code>as</code> / <code>ld</code></summary>

```mermaid
flowchart LR
    Src["hello.zx (UTF-8)"] --> Lex["Lexer & Parser"]
    Std["std/ (38 .zx modules)"] --> Sema["Sema & Monomorphization"]
    Lex --> Sema
    Sema --> Gen["Native Codegen (x86-64 / ARM64)"]
    Gen --> Bin["PE32+ / Static ELF64 / Signed Mach-O"]
```

- **Windows x64**: PE32+ `.exe` statically importing only `kernel32.dll`, with `DYNAMIC_BASE | HIGH_ENTROPY_VA` ASLR (`.reloc`).
- **Linux x64**: static ELF64 invoking kernel `syscall` directly with non-executable `PT_GNU_STACK` and no `glibc`.
- **macOS ARM64**: 16 KiB page-aligned Mach-O with deterministic SHA-256 ad-hoc signature, linked only to `libSystem.B.dylib`.
- **UTF-8 BOM**: the CLI strips BOM on entry files automatically; prefer BOM-free UTF-8.

</details>

## Next Step

- Build a multi-file project and consume an offline `.zp` package → [03 First Multi-File Module](03-first-module.md)
