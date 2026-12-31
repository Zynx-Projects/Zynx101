# `zx-example` (`0.1.0`): Basics Tutorial

> **Prerequisites**: Read [`zx-example` Overview & API Reference](index.md), with `zynxc`, `zxpkg`, `zxtest`, and `std/` installed.

Steps 1–4 below cover consuming `zx-example`, authoring it from scratch, deterministic packing and verification, and consuming it via both import paths.

## Step 1: Consume `zx-example` Directly

| Function | Returns | Ownership & Behavior |
| --- | --- | --- |
| `greeting()` | `str` | Returns the borrowed static literal `"Hello, Zynx!"` (**never call `str_free`**) |
| `hello()` | `void` | Prints `"Hello, Zynx!"` followed by a newline |
| `helloTo(str name)` | `void` | Prints `"Hello, <name>!"`; falls back to `greeting()` when `name.len == 0` |

> **Ownership warning**: `greeting()` returns a compile-time static string literal, not a heap buffer. Calling `str_free(greeting())` frees read-only static memory and triggers undefined behavior or a crash.

```zynx
// requires-pkg: zx-example
import "std/io/console";
import "zx-example" as zx_example;

fn main() => int {
    println(greeting());
    hello();
    helloTo("World");
    helloTo("");
    println(zx_example::greeting());
    return 0;
}
```

Run `zynxc build -L libs demo/main.zx -o demo/app && ./demo/app`. Expected output:

```text
Hello, Zynx!
Hello, Zynx!
Hello, World!
Hello, Zynx!
Hello, Zynx!
```

**Try it**: Change `helloTo("World")` to `zx_example::helloTo("Alice")` and confirm unqualified `greeting()` and alias-qualified `zx_example::greeting()` resolve identically.

## Step 2: Author `manifest.zm` and `src/lib.zx` from Scratch

Create the package layout (**keep tests outside this folder**): `packages/zx-example/{manifest.zm, src/lib.zx}`.

```toml
# packages/zx-example/manifest.zm
name = "zx-example"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

The following `packages/zx-example/src/lib.zx` matches `Zynx-Packages/packages/zx-example/src/lib.zx` verbatim:

```zynx
//! Example official Zynx library package (`zx-example`).
//! Provides minimal greeting helpers for verifying `.zp` packaging and import.

import "std/io/console";

/// Returns the default greeting message.
///
/// # Returns
/// - A borrowed static string literal (`"Hello, Zynx!"`); callers must not free it.
pub fn greeting() => str {
    return "Hello, Zynx!";
}

/// Prints `"Hello, Zynx!"` followed by a newline to stdout.
pub fn hello() => void {
    println(greeting());
}

/// Prints a greeting addressed to `name` followed by a newline to stdout.
///
/// # Parameters
/// - `name`: recipient name; falls back to `"Zynx"` when empty.
pub fn helloTo(str name) => void {
    if name.len == 0 {
        println(greeting());
        return;
    }
    print("Hello, ");
    print(name);
    println("!");
}
```

`helloTo` streams three `print`/`println` calls with zero heap allocation (no `str_free` needed); `std/io/console` is an implicit toolchain dependency and is never bundled inside `.zp`.

## Step 3: Compile-Check, Pack, Verify, and Prove Determinism

`zxpkg pack --dir` does not invoke the compiler, so pre-check with `zynxc build --lib=zp`, then double-pack to confirm identical SHA-256 hashes and run `zxtest --verify-binfmt`:

```powershell
# PowerShell (on Bash use `rm -f` and `sha256sum`)
zynxc build --lib=zp --std-dir <std> packages/zx-example/src/lib.zx -o check.zp; Remove-Item check.zp
zxpkg pack --dir packages/zx-example -o dist/zx-example-0.1.0.zp --zynxc zynxc --std-dir <std>
zxpkg pack --dir packages/zx-example -o dist/zx-example-repro.zp --zynxc zynxc --std-dir <std>
zxtest --verify-binfmt dist/zx-example-0.1.0.zp
(Get-FileHash dist/zx-example-0.1.0.zp -Algorithm SHA256).Hash.ToLowerInvariant()
(Get-FileHash dist/zx-example-repro.zp -Algorithm SHA256).Hash.ToLowerInvariant()
```

Verified output with `zynxc 0.6.0` (both SHA-256 hashes are byte-identical):

```text
zxpkg: packed dist/zx-example-0.1.0.zp (checksum eb27020812a823e9cca58deddf58816ae7bca1b7464806f1664b103acd851f9e)
zxpkg: packed dist/zx-example-repro.zp (checksum eb27020812a823e9cca58deddf58816ae7bca1b7464806f1664b103acd851f9e)
PASS zp 2064 B  dist/zx-example-0.1.0.zp
```

## Step 4: Consume via Both Import Paths

**Option A: `zxpkg import --sha256` (Locked Dependencies)**

```text
zxpkg import dist/zx-example-0.1.0.zp --dir my_app --sha256 eb27020812a823e9cca58deddf58816ae7bca1b7464806f1664b103acd851f9e
zxpkg verify --dir my_app
zxpkg list --dir my_app
```

Output (also creates `deps/zx-example/{CHECKSUMS,manifest.zm,src/lib.zx}`, `zynx.zm`, and TOML `zynx.lock` `lock_version = 2`):

```text
zxpkg: imported zx-example 0.1.0 -> deps/zx-example (sha256 eb27020812a823e9cca58deddf58816ae7bca1b7464806f1664b103acd851f9e)
zxpkg: verified 1 package(s) in my_app/zynx.lock
zx-example 0.1.0 local deps/zx-example ok
```

A mismatched `--sha256` fails immediately: `zxpkg: import rejected: SHA-256 mismatch against --sha256`.

**Option B: `zynxc -L` Direct In-Memory Loading** (drop the version suffix as `libs/zx-example.zp`):

```text
cp dist/zx-example-0.1.0.zp libs/zx-example.zp
zynxc build --std-dir <std> -L libs my_app/src/main.zx -o my_app/app
```

## Common Errors & Pitfalls

Unqualified `greeting()` compiles without an alias when unambiguous, but qualifying `zx-example::greeting()` parses `-` as subtraction and triggers `E0200` / `E0211` (fix: `import "zx-example" as zx_example;` and call `zx_example::greeting()`):

```zynx
// requires-pkg: zx-example
// expect-error: E0200
import "std/io/console";
import "zx-example";

fn main() => int {
    println(zx-example::greeting());
    return 0;
}
```

| Pitfall | Effect | Fix |
| --- | --- | --- |
| Test `.zx` inside `packages/zx-example/` sorting before `src/` | Fallback entry resolution picks the test file and packs it into `.zp` | Keep tests under repo-root `tests/zx-example/main.zx` |
| Calling `str_free(greeting())` | Frees a static literal, causing UB or crash | Only free heap-owned strings; never free borrowed literals |
| Wrong `exports` path or `kind != "lib"` in `manifest.zm` | `scripts/build.*` rejects the package | Keep `kind = "lib"` and ensure `exports = ["src/lib.zx"]` exists |
| Keeping `-0.1.0` in `libs/` with `zynxc -L` | Compiler cannot find `libs/zx-example.zp` | Rename to `libs/<spec>.zp` (or use `zxpkg import`) |

## Beginner Exercise

1. **Easy**: Append `helloTo("")` to Step 5's `tests/zx-example/main.zx` test in [Advanced Practice](advanced.md) and update `expected.out` to confirm the extra `Hello, Zynx!` line.

<details>
<summary>Show hint</summary>

- `helloTo("")` hits `name.len == 0` and prints `greeting()`.

</details>

## Next Step

- **Continue**: Out-of-package regression test, `ZPX1` + `ZXA1` header breakdown, and multi-module upgrade → [Advanced Practice](advanced.md)
- **Back to overview**: [`zx-example` Overview & API Reference](index.md)
