# `zx-example` (`0.1.0`): Build, Pack, Verify, and Consume Your First `.zp` Package

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.6.0` (stable)** · Layout: single-file `.zp` · Implicit `std/` deps: `std/console` · **Prereqs**: `zynxc`, `zxpkg`, `zxtest`, and `std/`

`zx-example` is the minimal official template in [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages). This five-step walkthrough covers the full lifecycle with both import paths: **`zxpkg import`** (verifies SHA-256, unpacks to `deps/`, updates lockfiles) and **`zynxc -L`** (loads `<spec>.zp` directly in memory).

## Step 1: Consume `zx-example` Directly

| Function | Returns | Ownership & Behavior |
| --- | --- | --- |
| `greeting()` | `str` | Returns the borrowed static literal `"Hello, Zynx!"` (**never call `str_free`**) |
| `hello()` | `void` | Prints `"Hello, Zynx!"` followed by a newline |
| `helloTo(str name)` | `void` | Prints `"Hello, <name>!"`; falls back to `greeting()` when `name.len == 0` |

> **Ownership warning**: `greeting()` returns a compile-time static string literal, not a heap buffer. Calling `str_free(greeting())` frees read-only static memory and triggers undefined behavior or a crash.

```zynx
// requires-pkg: zx-example
import "std/console";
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

import "std/console";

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

`helloTo` streams three `print`/`println` calls with zero heap allocation (no `str_free` needed); `std/console` is an implicit toolchain dependency and is never bundled inside `.zp`.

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

## Step 5: Write an Out-of-Package Regression Test (`tests/zx-example/`)

Keep regression tests at repo root under `tests/zx-example/` (`expected.out` uses LF; verification scripts also normalize `\r\n` to `\n`):

```zynx
// requires-pkg: zx-example
import "std/console";
import "zx-example" as zx_example;

fn main() => int {
    println(greeting());
    hello();
    helloTo("World");
    return 0;
}
```

```text
# tests/zx-example/expected.out
Hello, Zynx!
Hello, Zynx!
Hello, World!
```

## 6. Common Errors & Pitfalls

Unqualified `greeting()` compiles without an alias when unambiguous, but qualifying `zx-example::greeting()` parses `-` as subtraction and triggers `E0200` / `E0211` (fix: `import "zx-example" as zx_example;` and call `zx_example::greeting()`):

```zynx
// requires-pkg: zx-example
// expect-error: E0200
import "std/console";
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

## 7. Deep Dive

<details>
<summary>Inspect the exact <code>ZPX1</code> + <code>ZXA1</code> header of <code>zx-example.zp</code> (2,064 B)</summary>

Layout emitted by `zynxc 0.6.0` (little-endian `u32` integers): `ZPX1` (`abi = 1`, `target_id = 0`, `name = zx-example`, `comp_ver = zynxc-0.6.0`), `interface_sha256 = d862bb447d6abb69ce81c97a8ea47ccf7b8bf879c5b72d70c5b026e9624c5b30`, `src_len = 807` B (LF); inner `ZXA1` v1 (`obj_len = 1144` B, `count = 3`, ASCII-sorted): `CHECKSUMS` (`0o644`, `mtime = 0`, 155 B), `manifest.zm` (92 B), `src/lib.zx` (807 B); trailing `payload_sha256 = 1f1c6db04e58422fc5d7b8d89180b224caee9e5446d82096ae0b4b88b8c9bf8d`.

</details>

## 8. Graded Exercises

1. **Easy**: Append `helloTo("")` to Step 5's test and update `expected.out` to confirm the extra `Hello, Zynx!` line.
2. **Medium**: Copy to `packages/zx-demo/` (set `name = "zx-demo"`), add `pub fn greetLine(str name) => str` returning a heap-owned string documented for `str_free`, pre-check, double-pack, and run `zxtest --verify-binfmt`.
3. **Hard**: Split into `src/core.zx` + `src/lib.zx` as a multi-module `ZXA1` package (`import "./core" as core;`), passing an out-of-package test via both `zxpkg import` and `zynxc -L`.

<details>
<summary>Show hints</summary>

- Exercise 1: `helloTo("")` hits `name.len == 0` and prints `greeting()`.
- Exercise 2: `name` must match the folder name; avoid mixing static and heap returns so callers can safely `str_free`.
- Exercise 3: Keep `exports = ["src/lib.zx"]`; see Section 2 of the [Offline `.zp` Packaging & Usage Guide](guide.md).

</details>

## API Cheat Sheet & Next Step

| Function | Signature | Memory Contract |
| --- | --- | --- |
| `greeting` / `hello` / `helloTo` | `greeting() => str` · `hello() => void` · `helloTo(str name) => void` | Zero allocation; `greeting()` is borrowed static — do not `str_free` |

- **Next package**: [`zx-crypto` (`0.1.0`)](zx-crypto.md) · **Multi-module guide**: [Offline `.zp` Packaging & Usage Guide](guide.md)
