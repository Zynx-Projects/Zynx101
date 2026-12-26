# `zx-example` (0.1.0): Minimal Starter Package

[Overview](index.md) | [中文](../../zh-CN/packages/zx-example.md)

`zx-example` is the minimal single-file library package used to verify `zxpkg pack` / `import` / `verify` / `list` and `zynxc -L` end to end.

## Implicit `std/` Dependencies

- `std/console`

## Public API

| Function | Return & Ownership |
| --- | --- |
| `greeting() => str` | Returns a borrowed static literal `"Hello, Zynx!"` — **never call `str_free`** |
| `hello() => void` | Prints `"Hello, Zynx!\n"` to stdout |
| `helloTo(str name) => void` | Prints `"Hello, <name>!\n"` (falls back to `"Hello, Zynx!\n"` when empty) |

## Manifest Skeleton (`manifest.zm`)

```toml
name = "zx-example"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

## Consumer Example

```zynx
// no-compile
import "zx-example" as zx_example;

fn main() => int {
    zx_example::hello();
    zx_example::helloTo("World");
    return 0;
}
```

See the [Offline `.zp` Guide](guide.md) for packing and verification steps.
