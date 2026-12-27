# `zx-example` (`0.1.0`)

> **Package metadata**: Version `0.1.0` · Requires **`Zynx >= 0.6.0` (stable)** · Layout: single-file `.zp` · Implicit `std/` deps: `std/console`

`zx-example` is the minimal official template for verifying `zxpkg pack` / `import` / `verify` / `list` and scaffolding your own `zx-*` library package.

## 1. Public API

| Function | Returns | Behavior |
| --- | --- | --- |
| `greeting()` | `str` | Returns the borrowed static literal `"Hello, Zynx!"` (do not call `str_free`) |
| `hello()` | `void` | Prints `"Hello, Zynx!"` followed by a newline |
| `helloTo(str name)` | `void` | Prints `"Hello, <name>!"`; falls back to `greeting()` if `name` is empty |

## 2. Manifest and Usage

```toml
# packages/zx-example/manifest.zm
name = "zx-example"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

```text
zxpkg import zx-example-0.1.0.zp --dir my_app --sha256 <64-hex-sha256>
zxpkg verify --dir my_app
zxpkg list --dir my_app
```

Or rename the archive to `zx-example.zp` inside `libs/` and compile with `zynxc build -L libs`:

```zynx
// no-compile: requires official package zx-example (0.1.0)
import "std/console";
import "zx-example" as zx_example;

fn main() => int {
    println(greeting());
    hello();
    helloTo("World");
    return 0;
}
```

Output:

```text
Hello, Zynx!
Hello, Zynx!
Hello, World!
```

## Next Step

- Pack your own single- or multi-file `.zp` → [Offline `.zp` Packaging & Usage Guide](guide.md)
