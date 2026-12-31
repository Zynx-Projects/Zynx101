# `zx-example` (`0.1.0`): Overview & API Reference

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.6.0`** (verified on `v0.8.0-alpha.1`) · Layout: single-file `.zp` · Implicit `std/` deps: `std/io/console` · **Prereqs**: `zynxc`, `zxpkg`, `zxtest`, and `std/`

`zx-example` is the minimal official library package template in [`Zynx-Projects/Zynx-Packages`](https://github.com/Zynx-Projects/Zynx-Packages). It walks through the full lifecycle of a source-only `.zp` library package: authoring, deterministic packing, SHA-256 verification, and consumption.

## Two Import Paths

| Path | Core Command | Use Case & Behavior |
| --- | --- | --- |
| **`zxpkg import`** | `zxpkg import <file.zp> --dir <app> --sha256 <hex>` | **Recommended for projects**: verifies SHA-256, atomically unpacks to `deps/zx-example/`, and writes `zynx.zm` plus TOML `zynx.lock` (`lock_version = 2`) |
| **`zynxc -L`** | `zynxc build -L libs <main.zx> -o <app>` | **Fast local checks**: loads `<spec>.zp` (drop the `-0.1.0` suffix) directly in memory with no unpacking |

## `manifest.zm` Skeleton

```toml
# packages/zx-example/manifest.zm
name = "zx-example"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

- `name` must match the package directory name; `kind` must be `"lib"`; `exports` declares the entry file `src/lib.zx`.
- `std/io/console` is an implicit toolchain dependency, so it does not appear in `[dependencies]` and is never bundled inside `.zp`.

## Public API Reference

| Function | Signature | Returns & Ownership Contract |
| --- | --- | --- |
| `greeting` | `greeting() => str` | Returns borrowed static literal `"Hello, Zynx!"` (zero allocation; **never call `str_free`**) |
| `hello` | `hello() => void` | Prints `"Hello, Zynx!"` followed by a newline (zero allocation) |
| `helloTo` | `helloTo(str name) => void` | Prints `"Hello, <name>!"`; falls back to `greeting()` when `name.len == 0` (zero allocation) |

## Reading Roadmap

| Page | Topics | What You Will Do |
| --- | --- | --- |
| **[Basics Tutorial](basics.md)** | Steps 1–4 & pitfalls | Consume `zx-example`, author `manifest.zm` and `src/lib.zx`, double-pack for determinism and run `zxtest --verify-binfmt`, consume via `zxpkg import` and `zynxc -L`, and troubleshoot `E0200` and common pitfalls |
| **[Advanced Practice](advanced.md)** | Regression tests, format layout & multi-module upgrade | Write the out-of-package `tests/zx-example/` regression test, inspect real `ZPX1` + `ZXA1` headers, upgrade from single-file to multi-module `ZXA1`, complete the remaining exercises, and keep the API cheat sheet handy |

- **Start hands-on**: [Basics Tutorial](basics.md) · **Back to overview**: [Official Packages Overview](../index.md)
