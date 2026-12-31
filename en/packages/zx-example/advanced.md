# `zx-example` (`0.1.0`): Advanced Practice

> **Prerequisite**: Complete the [`zx-example` Basics Tutorial](basics.md) (Steps 1–4).

This page adds an out-of-package regression test, inspects the real `ZPX1` + `ZXA1` header layout, and shows how to evolve the single-file `zx-example` template into a multi-module `ZXA1` package.

## Step 5: Write an Out-of-Package Regression Test (`tests/zx-example/`)

Keep regression tests at repo root under `tests/zx-example/` (`expected.out` uses LF; verification scripts also normalize `\r\n` to `\n`):

```zynx
// requires-pkg: zx-example
import "std/io/console";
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

## Deep Dive: Real `ZPX1` + `ZXA1` Header Layout

<details>
<summary>Inspect the exact <code>ZPX1</code> + <code>ZXA1</code> header of <code>zx-example.zp</code> (2,064 B)</summary>

Layout emitted by `zynxc 0.6.0` (little-endian `u32` integers): `ZPX1` (`abi = 1`, `target_id = 0`, `name = zx-example`, `comp_ver = zynxc-0.6.0`), `interface_sha256 = d862bb447d6abb69ce81c97a8ea47ccf7b8bf879c5b72d70c5b026e9624c5b30`, `src_len = 807` B (LF); inner `ZXA1` v1 (`obj_len = 1144` B, `count = 3`, ASCII-sorted): `CHECKSUMS` (`0o644`, `mtime = 0`, 155 B), `manifest.zm` (92 B), `src/lib.zx` (807 B); trailing `payload_sha256 = 1f1c6db04e58422fc5d7b8d89180b224caee9e5446d82096ae0b4b88b8c9bf8d`.

</details>

## Upgrading from Single-File `zx-example` to a Multi-Module `ZXA1` Package

Single-file and multi-module packages share the exact same `manifest.zm` schema and packing pipeline. To split `zx-example` into an internal helper module plus a public entry module:

```text
packages/zx-demo/
├── manifest.zm       # Keep kind = "lib" and exports = ["src/lib.zx"]
└── src/
    ├── core.zx       # Internal helpers (explicit borrowed-static vs heap-owned str rules)
    └── lib.zx        # Public entry importing `./core` via `import "./core" as core;`
tests/zx-demo/
├── main.zx           # Out-of-package regression test (never inside packages/zx-demo/)
└── expected.out
```

1. **Keep the manifest contract unchanged**: `name` matches the directory name, `kind = "lib"`, and `exports = ["src/lib.zx"]`.
2. **Use relative imports for internal modules**: Import sibling or nested modules from `src/lib.zx` with `import "./core" as core;`; `std/*` remains an implicit dependency and is never bundled inside `.zp`.
3. **Keep tests outside the package directory**: Entry resolution falls back in order `exports[0]` → `src/lib.zx` → first lexicographic `.zx`, so keeping tests under `tests/` prevents accidentally packing test files.
4. **Reuse the exact same verification and consumption pipeline**: Run `zynxc build --lib=zp`, double-pack with `zxpkg pack --dir`, and run `zxtest --verify-binfmt`. `ZXA1` deterministically archives all pure-source files in ASCII-sorted order, and both `zxpkg import` and `zynxc -L` consume multi-module archives just like single-file `.zp` packages.

See Section 2 of the [Offline `.zp` Packaging & Usage Guide](../guide.md) for the complete verified two-module `ZXA1` walkthrough (`zx-hello-multi`).

## Medium & Hard Exercises

1. **Medium**: Copy to `packages/zx-demo/` (set `name = "zx-demo"`), add `pub fn greetLine(str name) => str` returning a heap-owned string documented for `str_free`, pre-check, double-pack, and run `zxtest --verify-binfmt`.
2. **Hard**: Split into `src/core.zx` + `src/lib.zx` as a multi-module `ZXA1` package (`import "./core" as core;`), passing an out-of-package test via both `zxpkg import` and `zynxc -L`.

<details>
<summary>Show hints</summary>

- Exercise 1: `name` must match the folder name; avoid mixing static and heap returns so callers can safely `str_free`.
- Exercise 2: Keep `exports = ["src/lib.zx"]`; see Section 2 of the [Offline `.zp` Packaging & Usage Guide](../guide.md).

</details>

## API Cheat Sheet & Next Step

| Function | Signature | Memory Contract |
| --- | --- | --- |
| `greeting` / `hello` / `helloTo` | `greeting() => str` · `hello() => void` · `helloTo(str name) => void` | Zero allocation; `greeting()` is borrowed static — do not `str_free` |

- **Next package**: [`zx-crypto` (`0.1.1`)](../zx-crypto/index.md) · **Multi-module guide**: [Offline `.zp` Packaging & Usage Guide](../guide.md) · **Back to overview**: [Official Packages Overview](../index.md)
