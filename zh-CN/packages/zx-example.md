# `zx-example`（0.1.0）：官方最小示例包

[总览](index.md) | [English](../../en/packages/zx-example.md)

`zx-example` 是用来验证 `zxpkg pack` / `import` / `verify` / `list` 与 `zynxc -L` 全链路的最小单文件库包模板。

## 隐式 `std/` 依赖

- `std/console`

## 公开 API

| 函数 | 返回与所有权说明 |
| --- | --- |
| `greeting() => str` | 返回借用静态字面量 `"Hello, Zynx!"`，**禁止 `str_free`** |
| `hello() => void` | 向 stdout 输出 `"Hello, Zynx!\n"` |
| `helloTo(str name) => void` | 输出 `"Hello, <name>!\n"`；`name` 为空时回退为 `"Hello, Zynx!\n"` |

## 清单骨架（`manifest.zm`）

```toml
name = "zx-example"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

## 消费者调用示例

```zynx
// no-compile
import "zx-example" as zx_example;

fn main() => int {
    zx_example::hello();
    zx_example::helloTo("World");
    return 0;
}
```

打包与验证细节见[离线 `.zp` 使用指南](guide.md)。
