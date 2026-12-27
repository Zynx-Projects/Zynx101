# `zx-example`（`0.1.0`）

> **包元数据**：版本 `0.1.0` · 适用 **`Zynx >= 0.6.0`（正式版）** · 形态：单文件 `.zp` · 隐式 `std/` 依赖：`std/console`

`zx-example` 是最小化的官方库包模板，用于验证 `zxpkg pack` / `import` / `verify` / `list` 流程以及编写你自己的第一个 `zx-*` 包。

## 1. 公开 API

| 函数 | 返回值 | 说明 |
| --- | --- | --- |
| `greeting()` | `str` | 返回静态借用字面量 `"Hello, Zynx!"`（不要调用 `str_free`） |
| `hello()` | `void` | 向标准输出打印 `"Hello, Zynx!"` 并换行 |
| `helloTo(str name)` | `void` | 打印 `"Hello, <name>!"`；若 `name` 为空则回退到 `greeting()` |

## 2. 清单与导入示例

```toml
# packages/zx-example/manifest.zm
name = "zx-example"
version = "0.1.0"
kind = "lib"
exports = ["src/lib.zx"]

[dependencies]
```

```text
zxpkg import zx-example-0.1.0.zp --dir my_app --sha256 <64位十六进制SHA-256>
zxpkg verify --dir my_app
zxpkg list --dir my_app
```

也可以将文件命名为 `zx-example.zp` 放入 `libs/` 后用 `zynxc build -L libs` 直接加载：

```zynx
// no-compile: 需要官方包 zx-example (0.1.0)
import "std/console";
import "zx-example" as zx_example;

fn main() => int {
    println(greeting());
    hello();
    helloTo("World");
    return 0;
}
```

输出：

```text
Hello, Zynx!
Hello, Zynx!
Hello, World!
```

## 下一站

- 自己动手打包并导入单文件或多模块 `.zp` → [离线 `.zp` 打包与使用指南](guide.md)
