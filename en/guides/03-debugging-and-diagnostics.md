# 03 Debugging, Diagnostics & Backtraces

> **In one sentence**: Read `error[E0xxx]`, `--strict` diagnostics, all five exit codes, unified exit-3 write errors, located `panic` + `ZYNX_BACKTRACE`, and five concrete triage recipes with verified failing snippets. · **Time**: 10 min · **Prereq**: [02 Workflow for All 7 Pure-Zynx Tools](02-toolchain-workflow.md)

## 1. Exit Code Reference

| Exit Code | Meaning | Typical Cause |
| :---: | --- | --- |
| `0` | Success | Build, check, or program completed normally |
| `1` | Compile error or user `panic` | Any `error[E0xxx]`; runtime call to `std/sys/os::panic(msg)` or `panicCode(code, msg)` |
| `2` | CLI usage error | Missing argument for `-o`/`--std-dir`/`--target`/`-L`/`-l`, or unknown subcommand |
| `3` | Output write failure | Read-only or missing directory, disk full, or Windows low-integrity executable writing into a medium-integrity folder |
| `101` | Compiler-inserted runtime trap | Out-of-bounds index, divide by zero, integer overflow, or postfix `!!` on `null`/`None` |

## 2. Unified Exit-3 Write Error Format

In `v0.8.0-alpha.1`, every error and warning prints source snippets (`| line` + `^`), related `note:` spans (up to 10 code lines), and a default one-line `help:` fix. Pass `--diag=short` for single-line output, run `zynxc explain <code>` to inspect any `E0xxx`/`W0xxx`/`EUxxx` code, and expect unified `<tool>: error: <msg>` prefixes across all 7 tools.

File-write failures use the same format:

```text
error: failed to write <kind> '<path>'
```

`<kind>` names the failing artifact: `native executable`, `object file`, `static library`, `shared library`, `package`, `ZIR dump`, `header`, `profile trace`, or `temporary native executable` (`zynxc run`). When you hit exit code `3`, check target permissions, free space, and (on Windows) whether `icacls` shows a `Low Mandatory Level` label on the compiler binary.

## 3. `--strict` Mode: `E0243` and `W0204`

Enabling `--strict` tightens two common bug magnets:

- **`E0243`**: forbids implicit variable declarations (so a typo like `cout = 1;` cannot silently create a new local). Declare an explicit type or `val`.
- **`W0204`**: warns on postfix `!!` (panicking unwrap). Prefer `match` / `try`, or annotate the function with `@allow("unwrap")` when non-null is guaranteed.

```zynx
// expect-error: E0243
// flags: --strict
fn main() => int {
    x = 42;
    return x;
}
```

## 4. Located `panic` and `ZYNX_BACKTRACE`

Compiler-inserted safety traps (exit code `101`) report a deterministic relative file path and line:

```text
panic: index out of bounds at src/main.zx:14
```

To print frame-pointer addresses on trap, set `ZYNX_BACKTRACE`:

```text
# Linux / macOS
ZYNX_BACKTRACE=1 ./app
ZYNX_BACKTRACE=full ./app

# Windows PowerShell
$env:ZYNX_BACKTRACE = "1"
.\app.exe
```

Resolve any printed hex frame address against a `-g` build using `zxdb`:

```text
zxdb addr2line ./app 0x1000012a0
```

> **Note**: `std/sys/os::panic(msg)` and `panicCode(code, msg)` exit with code **`1`**, whereas compiler safety traps exit with code **`101`**. Neither path executes `defer` blocks or destructors.

## 5. Five High-Frequency Triage Recipes

### Recipe A: `E0252` / `E0248` (Use After Move & Destructor Copy/Capture)

Types with `~Class()` allow a single ownership move (guarded by a runtime `drop_flag` against double-free); reusing the moved binding fails with **`E0252`**, while copying or capturing a destructor type by value in a closure fails with **`E0248`**:

```zynx
// expect-error: E0252
import "std/text/string";

fn main() => int {
    String a = String("hi");
    String b = a;
    return a.len() + b.len();
}
```

**Fix**:
1. Borrow by pointer (`*String`) when reading or mutating without transferring ownership;
2. Share ownership with `Rc<T>` / `Arc<T>` via explicit `Rc<T>(r.share())` / `Arc<T>(a.share())`;
3. Only if shallow copying is genuinely safe, opt out explicitly with `@allow("copy")` (you own preventing double-free).

### Recipe B: `E0249` (Invalid or Unsatisfied `where` Bound)

```zynx
// expect-error: E0249
fn id<T>(T x) => T where T: UnknownBound {
    return x;
}

fn main() => int => id<int>(1);
```

**Fix**: Verify the bound name in `where T: Bound` matches a built-in constraint (`Eq`, `Ord`, `Copy`) or a declared `interface`.

### Recipe C: `E0250` (`async fn` / `.await` Restrictions)

```zynx
// expect-error: E0250
async fn main() => int {
    return 0;
}
```

**Fix**:
- `main` cannot be `async`: poll the future from synchronous `main` (or use `std/sync/async::Reactor`);
- generic `async fn` is not yet supported;
- locals inside `async fn` require explicit type annotations;
- `.await` is only valid as a direct statement, typed local initializer, local/param assignment RHS, or `return` expression targeting a direct `async fn` call or `yieldOnce(...)`;
- `defer` inside conditional or loop branches of an `async fn` is rejected.

### Recipe D: `E0251` and `E0411` (`@asm` Architecture and Encoding)

- **`E0251`**: architecture mismatch — `@asm` accepts only `"x64"` or `"arm64"`, and cross-arch blocks are **hard errors** (never silently skipped).
- **`E0411`**: target architecture matches, but an instruction, register, operand encoding, label, or symbol reference failed assembler validation. Check dialect (`x64` uses Intel syntax; `arm64` uses A64 syntax), operand widths, and symbol visibility.

### Recipe E: `E0244` (Double `delete`) and `E0245` (Use After `delete`)

```zynx
// expect-error: E0244
class Node {
    pub int v;
    pub Node(int v) { this.v = v; }
}

fn main() => int {
    *Node p = new Node(7);
    delete p;
    delete p;
    return 0;
}
```

```zynx
// expect-error: E0245
class Node {
    pub int v;
    pub Node(int v) { this.v = v; }
}

fn main() => int {
    *Node p = new Node(7);
    delete p;
    return p.v;
}
```

**Fix**: `new`/`delete` apply strictly to `*Class` pointers. Prefer stack RAII values, `Arena`, or `Rc<T>`/`Arc<T>` — or set `p = null` immediately after freeing.

## Next Step

- Full error code and stdlib matrix → [Error Codes (`E0001`–`E0416`) & 38-Module Stdlib Matrix](../reference/errors-and-stdlib.md)
- WASM and 32-bit diagnostics (`E0412`–`E0416`) → [05 WASM & 32-Bit Targets](05-wasm-and-32bit.md)
- Randomness and cryptography recipes → [04 Randomness & Cryptography Recipes](04-crypto-and-random-recipes.md)
